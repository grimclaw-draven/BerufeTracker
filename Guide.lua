-- BerufeTracker: eigener Guide "Günstigster Weg".
-- Bausteine sind alle Schritte aller Guides eines Berufs. Gewählt wird die billigste Kette bis zum Ende,
-- mit Materialkosten (AH oder Händler mit unbegrenztem Vorrat), Lehrer- und Rezeptkosten.
-- Vorhandene Materialien (alle Charaktere der eigenen Fraktion) zählen gratis, bis sie aufgebraucht sind.
-- Händlerware mit begrenztem Vorrat (Rezepte wie Materialien) zählt nur, wenn sie im AH zu haben ist.
local _, BT = ...
local L = BT.L
local COSTS = BT.COSTS or { train = {}, recipe = {}, vendor = {}, sell = {} }

local UNAVAILABLE = 10000000 -- 1000g: Rezept nicht zu bekommen (nur Drop, nicht im AH) -> nur ohne Alternative
local UNKNOWN_PRICE = 1000   -- 10s je Stück, wenn es gar keinen Anhaltspunkt gibt
local ESTIMATE_FACTOR = 4    -- ohne AH-Preis: Verkaufspreis beim Händler × 4 als grobe Schätzung
local BELOW = 0.001          -- Schritte unter dem aktuellen Skill zählen kaum (nur damit die Route vollständig bleibt)
local TIME_WEIGHT = 1000000  -- schnellster Weg: 100g je Sekunde, damit Zeit immer vor Gold geht
local TIE_WEIGHT = 0.01      -- günstigster Weg: Zeit nur als winziger Ausgleich bei Gleichstand im Gold

local dirty = { cost = true, time = true, cheapest = true }
BT.planVersion = 0

-- Mit den aktuellen Daten neu rechnen: beim Öffnen des Fensters, über den Knopf "Wege neu berechnen" und
-- automatisch kurz nach geändertem Bestand (BT.SchedulePlanRefresh). Geänderte Einstellungen (Filter, Charakter,
-- Fraktion, abgewählte Berufe) rechnen ohnehin sofort neu.
function BT.MarkPlansDirty()
    dirty.cost, dirty.time, dirty.cheapest = true, true, true
    BT.openStamp = (BT.openStamp or 0) + 1
end

-- Muss neu gerechnet werden? (Tests rechnen immer mit den aktuellen Daten)
local function Stale(cache, kind)
    if cache.sig == nil then return true end
    if cache.sig == BT.inputSig then
        dirty[kind] = false -- schon aktuell: der Wunsch "neu rechnen" ist erfüllt (sonst rechnete die nächste Änderung sofort)
        return false
    end
    return BT.syncCompute or cache.ctx ~= BT.inputCtx or dirty[kind]
end



local StepCrafts -- Herstellungen je Skillpunkt für jeden Schritt (unten gesetzt, sobald die Rezeptvorlagen da sind)

local function Prices(key) return (BT.db and BT.db.prices and BT.db.prices[key]) or {} end

-- Marktpreis je Stück ohne Bestand: AH oder Händler mit unbegrenztem Vorrat. Gibt Preis und Quelle.
local function Market(key)
    local entry, data = Prices(key), COSTS.vendor[key]
    local best, how
    if entry.ah then best, how = entry.ah, "ah" end
    local vendor
    if entry.vendor and not entry.vendorLim then vendor = entry.vendor
    elseif data and not data.lim and not entry.vendorLim then vendor = data.p end
    if vendor and (not best or vendor < best) then best, how = vendor, "vendor" end
    return best, how
end
BT.MarketPrice = Market

-- Kosten, ein Rezept zu lernen: 0, wenn bekannt oder das Rezept-Item schon da ist.
local currentProf -- Beruf, der gerade gerechnet wird (für "gelernt" beim richtigen Charakter)
local function LearnCost(step, profKey)
    if step.src == "A" then return 0, "auto" end
    if BT.RecipeStatus(step, profKey or currentProf) ~= "missing" then return 0, "known" end
    if step.src == "R" then
        local slug = step.rc and step.rc.slug
        if not slug then return UNAVAILABLE, "unavailable" end
        local entry, data = Prices(slug), (step.rc.id and step.rc) or COSTS.recipe[slug]
        local best, how
        if entry.ah then best, how = entry.ah, "ah" end
        local vendor
        if entry.vendor and not entry.vendorLim then vendor = entry.vendor
        elseif data and data.p and not data.lim and not entry.vendorLim then vendor = data.p end
        if vendor and (not best or vendor < best) then best, how = vendor, "vendor" end
        if not best then return UNAVAILABLE, (data and data.lim) and "limited" or "unavailable" end
        return best, how
    end
    local cost = step.tc or COSTS.train[step.en]
    return cost or 0, cost and "trainer" or "trainer?"
end
BT.LearnCost = LearnCost

-- Marktpreis mit Schätzung, wenn es keinen gibt (ohne Bestand, ohne Herstellen).
local function BaseMarket(key)
    local price, how = Market(key)
    if price then return price, how end
    local sell = COSTS.sell[key]
    if sell then return sell * ESTIMATE_FACTOR, "est" end
    return UNKNOWN_PRICE, "none"
end

-- Zeit je Stück, ein Zwischenprodukt selbst herzustellen: Zauberzeit plus Abklingzeit als Wartezeit (Sekunden).
-- Mondstoff, Arkanitbarren, Transmutationen: Stunden bis Tage je Herstellung. Gekauftes kostet keine Zeit.
local function MakeTime(key)
    local entry = BT.CRAFT_TIME and BT.CRAFT_TIME[key]
    if not entry then return 0 end
    return (entry[1] + entry[2]) / math.max(1, entry[3] or 1)
end
BT.MakeTime = MakeTime

local function TimeWeight(mode) return mode == "time" and TIME_WEIGHT or TIE_WEIGHT end

-- Spielt den Materialverbrauch nach: zuerst aus dem Bestand, was fehlt, wird gekauft oder - wenn günstiger -
-- aus Rohstoffen hergestellt (auch aus eigenen, z. B. Leinenstoffballen aus vorhandenem Leinenstoff).
-- Modus "time": Herstellen kostet zusätzlich seine Zeit (inkl. Abklingzeit), Kaufen im AH keine.
-- ranOut[key] = Skill, bei dem der Bestand eines Materials aufgebraucht war; seconds = Zeit für Zwischenprodukte.
local function NewConsumer(stock, mode)
    local self = { stock = stock, bought = 0, estimated = false, ranOut = {}, at = 0, seconds = 0 }
    local weight = TimeWeight(mode)
    local function Unit(key, depth) -- Wert je Stück im Moment (Gold, im Zeitmodus plus Zeit)
        if (stock[key] or 0) > 1e-9 then return 0 end
        local price = Market(key) -- ohne echten Preis: Zwischenprodukte herstellen statt Schätzpreis
        local recipe = BT.RECIPES[key]
        if recipe and depth < 5 then
            local sum = 0
            for reagent, amount in pairs(recipe.reag) do sum = sum + Unit(reagent, depth + 1) * amount end
            sum = sum / recipe.makes + MakeTime(key) * weight
            if not price or sum < price then return sum end
        end
        if price then return price end
        return (BaseMarket(key)) + MakeTime(key) * weight -- nur selbst herstellbar: Zeit zählt mit
    end
    function self.Take(key, amount, depth)
        depth = depth or 0
        local have = stock[key] or 0
        local used = math.min(have, amount)
        if used > 0 then
            stock[key] = have - used
            if stock[key] <= 1e-9 and not self.ranOut[key] then self.ranOut[key] = self.at end
        end
        local rest = amount - used
        if rest <= 1e-9 then return end
        local price, how = Market(key)
        local recipe = BT.RECIPES[key]
        if recipe and depth < 5 then
            local sum = 0
            for reagent, n in pairs(recipe.reag) do sum = sum + Unit(reagent, depth + 1) * n end
            if not price or sum / recipe.makes + MakeTime(key) * weight < price then
                self.seconds = self.seconds + rest * MakeTime(key)
                for reagent, n in pairs(recipe.reag) do self.Take(reagent, rest * n / recipe.makes, depth + 1) end
                return
            end
        end
        if not price then
            price, how = BaseMarket(key)
            self.seconds = self.seconds + rest * MakeTime(key) -- ohne Marktpreis bleibt nur selbst herstellen
        end
        if self.log then self.log[key] = (self.log[key] or 0) + rest end
        self.bought = self.bought + rest * price
        if how == "est" or how == "none" then
            self.estimated = true
            self.estimatedCost = (self.estimatedCost or 0) + rest * price -- geschätzter Anteil (ohne echten Preis)
        end
    end
    return self
end
BT.NewConsumer = NewConsumer

-- Stückpreis je Skill: gratis, solange der Bestand laut letzter Simulation reicht (freeUntil[key] = ab diesem
-- Skill aufgebraucht), sonst Markt oder Herstellen. Zwischenergebnisse je Skill zwischengespeichert.
local function MakeTimedPricer(freeUntil, mode)
    local weight = TimeWeight(mode)
    local memoS, memo = nil, {}
    local function Price(key, s, depth)
        if memoS ~= s then memoS, memo = s, {} end
        local hit = memo[key]
        if hit then return hit[1], hit[2] end
        local price, how
        local free = freeUntil[key]
        if free and s < free then
            price, how = 0, "stock"
        else
            price, how = Market(key)
            local recipe = BT.RECIPES[key]
            if recipe and (depth or 0) < 5 then
                local sum, est = 0, false
                for reagent, amount in pairs(recipe.reag) do
                    local p, h = Price(reagent, s, (depth or 0) + 1)
                    sum = sum + p * amount
                    est = est or h == "est" or h == "none"
                end
                sum = sum / recipe.makes + MakeTime(key) * weight
                if not price or sum < price then price, how = sum, est and "est" or "craft" end
            end
            if not price then
                price, how = BaseMarket(key)
                price = price + MakeTime(key) * weight
            end
        end
        memo[key] = { price, how }
        return price, how
    end
    return Price
end

-- Verbrauch einer geplanten Route nachspielen. Abschnitte: { cand = {step}, from, to } (Rezept, Chance je Punkt)
-- oder { block = {step, perPoint}, from, to } (Guide-Abschnitt). Setzt seg.cost und seg.est.
local function Simulate(segments, skill, stock, mode)
    local consumer = NewConsumer(stock, mode)
    for _, seg in ipairs(segments) do
        local step = (seg.block or seg.cand).step
        local before, est, beforeSeconds = consumer.bought, consumer.estimated, consumer.seconds
        consumer.estimated = false
        for s = math.max(seg.from, skill), seg.to - 1 do
            consumer.at = s
            local c = StepCrafts(step, s)
            for _, reagent in ipairs(step.r) do consumer.Take(reagent[1], c * reagent[2]) end
            -- hergestellte Zwischenprodukte (z. B. Seidenstoffballen) stehen später wieder zur Verfügung
            if step.out then consumer.stock[step.out] = (consumer.stock[step.out] or 0) + c * (step.mk or 1) end
        end
        seg.cost, seg.est = consumer.bought - before, consumer.estimated
        seg.extraSeconds = consumer.seconds - beforeSeconds -- Zeit für selbst hergestellte Zwischenprodukte
        consumer.estimated = est or consumer.estimated
    end
    return consumer
end

-- Bestand, der bis zu welchem Skill gratis ist (nach einer Simulation).
local function FreeUntil(stock, consumer, maxSkill)
    local out = {}
    for key, count in pairs(stock) do
        if count > 0 then out[key] = consumer and consumer.ranOut[key] or (maxSkill + 1) end
    end
    return out
end

-- Alle Schritte aller Guides eines Berufs, doppelte zusammengefasst.
local function Candidates(prof)
    local list, seen = {}, {}
    for _, guide in ipairs(BT.GuideList(prof, true)) do
        if not guide.lump then
            for _, step in ipairs(guide.steps) do
                local id = step.en .. "|" .. step.f .. "|" .. step.t .. "|" .. step.c
                -- Abklingzeit- und Quest-Rezepte gelten für beide eigenen Guides nicht (BT.CRAFT_EXCLUDE)
                if step.t > step.f and not seen[id] and not (BT.CRAFT_EXCLUDE and BT.CRAFT_EXCLUDE[step.en]) then
                    seen[id] = true
                    list[#list + 1] = { step = step, guide = guide.title }
                end
            end
        end
    end
    return list
end

-- Gleiche Rezepte direkt hintereinander zu einem Schritt zusammenfassen; Summen neu bilden
-- (Lernkosten und nicht erhältliche Rezepte je Rezept nur einmal).
local function Finish(steps)
    local merged = {}
    for _, step in ipairs(steps) do
        local prev = merged[#merged]
        if prev and prev.en == step.en and prev.t == step.f then
            prev.t, prev.c = step.t, prev.c + step.c
            if (prev.src or "") == "" then prev.src = step.src end -- Quelle aus den Rezeptdaten statt "unbekannt"
            prev.costMat = (prev.costMat or 0) + (step.costMat or 0)
            prev.costLearn = math.max(prev.costLearn or 0, step.costLearn or 0)
            prev.unavailable = prev.unavailable or step.unavailable
            prev.estimated = prev.estimated or step.estimated
            if prev.fromGuide ~= step.fromGuide then prev.fromGuide = prev.fromGuide or step.fromGuide end
        else
            merged[#merged + 1] = step
        end
    end
    local total, missing, estimated, learned = 0, 0, false, {}
    for _, step in ipairs(merged) do
        total = total + (step.costMat or 0)
        if not learned[step.en] then
            learned[step.en] = true
            total = total + (step.costLearn or 0)
            if step.unavailable then missing = missing + 1 end
        else
            step.costLearn = 0
        end
        estimated = estimated or (step.estimated and (step.costMat or 0) > 0)
    end
    return { steps = merged, total = total, estimated = estimated, missing = missing }
end

-- Guide-Eintrag für die Auswahl; die Schritte werden erst bei Bedarf berechnet.
function BT.CheapestGuide(prof)
    if prof.gather then return nil end
    local guide = { key = "cheapest", title = L["Günstigster Guide-Weg"], cheapest = true,
        url = L["Eigener Guide aus allen Guides: billigste Rezepte nach AH-, Händler-, Lehrer- und Rezeptpreisen; vorhandene Materialien zählen gratis."] }
    return setmetatable(guide, { __index = function(_, k)
        local plan = BT.ComputeCheapest()[prof.key]
        if k == "steps" then return plan and #plan.steps > 0 and plan.steps or prof.steps end
        if k == "plan" then return plan end
    end })
end

-- ===== Guide "Günstigster berechneter Weg": unabhängig von den anderen Guides =====
-- Bausteine sind alle Rezepte des Berufs aus den Forever-Spieldaten (BT.ALLREC). Für jeden Skillpunkt zählt die
-- erwartete Zahl an Herstellungen nach Farbe: orange sicher, ab gelb Chance (grau - Skill) / (grau - gelb).
-- Lernkosten zählen, sobald ein Rezept zum ersten Mal benutzt wird.

local function NormalizeName(text) return (tostring(text):lower():gsub("[%p%s]", "")) end

-- Schritt-Vorlagen einmal beim Laden bauen (Namen, Aliasse für "schon gelernt", Rezept-Items fürs Inventar).
local TEMPLATES = {}
do
    local getSpell = C_Spell and C_Spell.GetSpellName
    for profKey, recs in pairs(BT.ALLREC or {}) do
        local list = {}
        for _, rec in ipairs(recs) do
            local step = { n = rec.de, en = rec.en, src = rec.src, spell = rec.s, r = rec.r, tc = rec.tc,
                l = rec.l, y = rec.y, g = rec.g, su = rec.su or 1, item = rec.item, ct = rec.ct }
            step.aliases = { NormalizeName(rec.de), NormalizeName(rec.en) }
            if rec.item then
                step.aliases[#step.aliases + 1] = "#" .. rec.item
                local out = BT.ITEM_BY_ID[rec.item]
                if out then step.out, step.mk = out, rec.mk or 1 end
            end
            if getSpell then
                local ok, own = pcall(getSpell, rec.s)
                if ok and type(own) == "string" and own ~= "" and not (issecretvalue and issecretvalue(own)) then
                    step.aliases[#step.aliases + 1] = NormalizeName(own)
                end
            end
            if rec.rc then
                local rc = rec.rc
                local slug = BT.ITEM_BY_ID[rc.id] or ("recipe-item-" .. rc.id)
                step.rc = { slug = slug, de = rc.de, en = rc.en, id = rc.id, p = rc.p, lim = rc.lim }
                BT.ITEM_BY_ID[rc.id] = slug
                BT.NAME[rc.de], BT.NAME[rc.en] = slug, slug
                if BT.RC_ITEM and not BT.RC_ITEM[rc.en] then BT.RC_ITEM[rc.en] = rc.id end
                for _, name in ipairs({ rc.de, rc.en }) do
                    step.aliases[#step.aliases + 1] = NormalizeName((name:gsub("^[^:]+:%s*", "")))
                end
            end
            list[#list + 1] = step
        end
        TEMPLATES[profKey] = list
    end
end
BT.RECIPE_TEMPLATES = TEMPLATES

-- Erwartete Herstellungen für einen Skillpunkt bei Skill s; nil, wenn das Rezept dort nicht (mehr) zählt.
local function CraftsPerPoint(step, s)
    if s < step.l or s >= step.g then return nil end
    local chance = 1
    if s >= step.y and step.g > step.y then chance = (step.g - s) / (step.g - step.y) end
    return 1 / (chance * step.su)
end
BT.CraftsPerPoint = CraftsPerPoint

-- Rezept-Vorlage (mit Farbgrenzen) zu einem beliebigen Schritt, auch aus den fremden Guides
local TEMPLATE_BY_EN = {}
for _, list in pairs(TEMPLATES) do
    for _, tpl in ipairs(list) do TEMPLATE_BY_EN[tpl.en] = TEMPLATE_BY_EN[tpl.en] or tpl end
end
function BT.StepTemplate(step)
    if step.l and step.y and step.g then return step end
    return TEMPLATE_BY_EN[step.en]
end

-- Herstellungen für einen Skillpunkt bei Skill s, wie gerechnet wird: eigene Rezept-Schritte nach Rezeptfarbe und
-- Chance; Schritte der fremden Guides (und von dort übernommene Abschnitte) mit der Zahl des Guides - die fremden
-- Guides bleiben so, wie sie sind, und der eigene Weg ist nie teurer als ein Guide.
StepCrafts = function(step, s)
    local c = step.l and step.y and step.g and CraftsPerPoint(step, s)
    if c then return c end
    return step.c / math.max(1, step.t - step.f)
end
BT.StepCrafts = StepCrafts


local MAX_SKILL = 300

-- Zauberzeit je Herstellung in Sekunden: aus den Rezeptdaten, für Guide-Schritte über den Rezeptnamen.
local CAST_BY_NAME = {}
for _, list in pairs(TEMPLATES) do
    for _, step in ipairs(list) do CAST_BY_NAME[step.en] = CAST_BY_NAME[step.en] or step.ct end
end
local function CastTime(step) return step.ct or CAST_BY_NAME[step.en] or 5 end
BT.CastTime = CastTime

-- Herstellzeit ab jetzt für einen Guide (nur Anzeige): eigene Wege aus ihrer Rechnung, sonst die offenen
-- Herstellungen des Guides (seine eigenen Zahlen) mal Zauberzeit des Rezepts. Einkaufslisten haben keine.
function BT.GuideSeconds(guide, prof)
    if guide.lump then return nil end
    local plan = guide.cheapest and guide.plan
    if plan and plan.seconds then return plan.seconds end
    local seconds = 0
    for _, step in ipairs(guide.steps) do
        if not step.lump then seconds = seconds + BT.StepRemaining(step, prof.key) * CastTime(step) end
    end
    return seconds
end

-- Modus "time" (schnellster Weg): eine Sekunde Herstellzeit wiegt mehr als jedes Gold, Gold entscheidet nur bei
-- Gleichstand. Nicht erhältliche Rezepte bleiben in beiden Modi das Letzte, was gewählt wird.
local function LearnValue(learn, mode)
    if mode == "time" and learn >= UNAVAILABLE then return learn * 100000 end
    return learn
end

-- Billigster (oder schnellster) Weg Punkt für Punkt. Zwei Arten von Bausteinen:
--  * Rezepte (Zustand = zuletzt benutztes Rezept, Herstellungen je Punkt nach Farbe und Chance)
--  * Abschnitte der anderen Guides (mit deren Herstellungszahlen), Start bei jedem Skill, Ende an einer Abschnittsgrenze.
-- Materialkosten werden für jeden Skillpunkt einzeln bewertet: Bestand ist nur gratis, bis er laut Simulation
-- aufgebraucht ist (auch innerhalb eines langen Guide-Abschnitts).
local function PlanAll(steps, blocks, skill, Price, withUnavailable, breaks, mode, yield)
    -- Kosten einer Herstellung bei Skill s; ändern sich nur an den Stellen, an denen ein Material aufgebraucht ist
    local segOf, seg = {}, 0
    for s = 1, MAX_SKILL do
        if breaks and breaks[s] then seg = seg + 1 end
        segOf[s] = seg
    end
    local craftCache, cacheSeg = {}, nil
    local function Craft(step, s)
        if segOf[s] ~= cacheSeg then craftCache, cacheSeg = {}, segOf[s] end
        local hit = craftCache[step]
        if hit then return hit end
        local sum = 0
        for _, reagent in ipairs(step.r) do sum = sum + Price(reagent[1], s) * reagent[2] end
        -- schnellster Weg: Zeit vor Gold; günstigster Weg: Zeit nur als winziger Ausgleich bei Gleichstand
        -- (z. B. zwei Rezepte aus gratis Bestand: das mit weniger Herstellungen gewinnt)
        sum = sum + CastTime(step) * TimeWeight(mode)
        craftCache[step] = sum
        return sum
    end
    local usable = {}
    for _, step in ipairs(steps) do
        local learn, how = LearnCost(step)
        if withUnavailable or learn < UNAVAILABLE then
            usable[#usable + 1] = { step = step, learn = learn, how = how, value = LearnValue(learn, mode) }
        end
    end
    local guideBlocks, ends = {}, {}
    for _, cand in ipairs(blocks) do
        local learn, how = LearnCost(cand.step)
        if withUnavailable or learn < UNAVAILABLE then
            local step = cand.step
            local block = { step = step, guide = cand.guide, learn = learn, how = how, value = LearnValue(learn, mode) }
            -- frühestens ab der Lernstufe des Rezepts (manche Guides beginnen ein Rezept, bevor man es lernen kann)
            local tpl = BT.StepTemplate(step)
            block.first = math.max(step.f, tpl and tpl.l or step.f)
            -- Kosten bis zu jedem Skill im Abschnitt, Punkt für Punkt: Herstellungen nach Chance, Bestand nur,
            -- solange er reicht
            local pre, acc = { [step.f] = 0 }, 0
            for q = step.f, step.t - 1 do
                acc = acc + Craft(step, q) * StepCrafts(step, q) * (q >= skill and 1 or BELOW)
                pre[q + 1] = acc
            end
            block.pre = pre
            guideBlocks[#guideBlocks + 1] = block
            ends[step.f], ends[step.t] = true, true
        end
    end
    if yield then yield() end
    local endList = {}
    for p in pairs(ends) do endList[#endList + 1] = p end
    table.sort(endList)

    local arrive = { [1] = 0 } -- billigste Kosten, Skill s zu erreichen
    local viaBlock = {}        -- [s] = {von, Baustein}, wenn s am billigsten über einen Guide-Abschnitt erreicht wird
    local pend = {}
    local cur, bestArg, switched = {}, {}, {}
    local reached = 1
    for s = 1, MAX_SKILL - 1 do
        local base = arrive[s]
        if yield and s % 10 == 0 then yield() end -- im Hintergrund in kleinen Stücken rechnen (Zeitbudget je Bild)
        if not base then
            -- nur über einen Guide-Abschnitt erreichbar (Guide-Weg ohne Einzelrezepte): hier weiter, Rezeptketten enden
            cur = {}
            local p = pend[s + 1]
            if p then arrive[s + 1], viaBlock[s + 1] = p[1], { p[2], p[3] } reached = s + 1 end
        else
        local weight = s >= skill and 1 or BELOW
        -- Guide-Abschnitte, die bei s beginnen können
        for _, block in ipairs(guideBlocks) do
            local step = block.step
            if block.first <= s and s < step.t then
                for _, e in ipairs(endList) do
                    if e > s and e <= step.t then
                        -- Lernkosten voll, sobald der Abschnitt über den aktuellen Skill hinausreicht
                        local total = base + (block.pre[e] - block.pre[s]) + block.value * (e > skill and 1 or weight)
                        if not pend[e] or total < pend[e][1] then pend[e] = { total, s, block } end
                    end
                end
            end
        end
        -- Rezepte Punkt für Punkt
        local new, best, arg, sw = {}, nil, nil, {}
        for index, cand in ipairs(usable) do
            local crafts = CraftsPerPoint(cand.step, s)
            if crafts then
                local cont = cur[index]
                -- ein unter dem aktuellen Skill begonnenes Rezept hat seine Lernkosten nur mit BELOW bezahlt; wird
                -- es ab hier weiter benutzt, zählen sie voll (sonst wirkt z. B. ein Muster ab 90 bei Skill 91 gratis)
                if cont and s == skill and cand.value > 0 then cont = cont + cand.value * (1 - BELOW) end
                local switch = base + cand.value * weight
                local start
                if cont and cont <= switch then start = cont else start, sw[index] = switch, true end
                local total = start + Craft(cand.step, s) * crafts * weight
                new[index] = total
                if not best or total < best then best, arg = total, index end
            end
        end
        cur, bestArg[s], switched[s] = new, arg, sw
        local nextS = s + 1
        local p = pend[nextS]
        if best and (not p or best <= p[1]) then
            arrive[nextS] = best
        elseif p then
            arrive[nextS], viaBlock[nextS] = p[1], { p[2], p[3] }
        end
        if arrive[nextS] then reached = nextS end
        end
    end
    -- Rückweg: Abschnitte {cand oder block, from, to}
    local segments, pos = {}, reached
    while pos > 1 do
        if viaBlock[pos] then
            local from, block = viaBlock[pos][1], viaBlock[pos][2]
            table.insert(segments, 1, { block = block, from = from, to = pos })
            pos = from
        else
            local s, index = pos - 1, bestArg[pos - 1]
            local to = pos
            while true do
                if switched[s][index] or s == 1 then break end
                s = s - 1
            end
            table.insert(segments, 1, { cand = usable[index], from = s, to = to })
            pos = s
        end
    end
    return segments, reached
end

-- Material und Herstellungen eines Abschnitts (offen = ab dem aktuellen Skill).
local function SegmentCrafts(seg, skill)
    local all, open = 0, 0
    local step = (seg.block or seg.cand).step
    for s = seg.from, seg.to - 1 do
        local c = StepCrafts(step, s)
        all = all + c
        if s >= skill then open = open + c end
    end
    return all, open
end

-- Rechnet alle Berufe nacheinander (Bestand wird über die Berufe verteilt). yield: Pause zwischen den Teilen,
-- damit die Rechnung im Hintergrund über mehrere Bildschirmbilder laufen kann.
-- mode: "cost" (günstigster berechneter Weg), "time" (schnellster), "cheapest" (günstigster Guide-Weg: nur
-- Abschnitte der Guides, keine Einzelrezepte; gleiche Rechnung wie "cost").
local EvalSteps -- unten: Kosten eines Wegs wie in den Auswahlmenüs

-- Kosten eines Wegs wie in den Menüs (alle Skills des Filters), nicht erhältliche Rezepte als Strafe.
local function MenuScore(steps, profKey, stock, skills)
    local copy = {}
    for key, count in pairs(stock) do copy[key] = count end
    local cost, missing = 0, 0
    for _, s in ipairs(skills) do
        local c, m = EvalSteps(steps, profKey, copy, s)
        cost, missing = cost + c, missing + m
    end
    return cost + missing * UNAVAILABLE, cost
end

-- Setzt ein Guide ab dem aktuellen Skill ein Rezept ein, bevor man es lernen kann? Dann ist er so nicht machbar
-- und wird nicht als eigener Weg übernommen (der Guide selbst bleibt unverändert).
local function TooEarly(steps, skill)
    for _, step in ipairs(steps) do
        local tpl = step.t > skill and BT.StepTemplate(step)
        if tpl and tpl.l and math.max(step.f, skill) < tpl.l then return true end
    end
    return false
end
BT.GuideTooEarly = TooEarly

-- Ein ganzer fremder Guide als eigener Weg (unverändert übernommen, Kosten je Schritt wie in den Menüs).
local function GuideAsPlan(guide, profKey, stock, skill)
    local copy = {}
    for key, count in pairs(stock) do copy[key] = count end
    local steps = {}
    for _, orig in ipairs(guide.steps) do
        local step = {}
        for k, v in pairs(orig) do step[k] = v end
        local c, m, est, learn = EvalSteps({ orig }, profKey, copy, skill)
        step.costMat, step.costLearn, step.estimated = c - learn, learn, est
        if m > 0 then step.unavailable = true end
        step.fromGuide = guide.title
        steps[#steps + 1] = step
    end
    return steps
end

local function ComputePlans(mode, yield)
    local priceMode = mode == "time" and "time" or "cost"
    local stock = {}
    for key, count in pairs(BT.totals or {}) do stock[key] = count end
    local out = {}
    for _, prof in ipairs(BT.PROFS) do
        local templates = mode == "cheapest" and {} or TEMPLATES[prof.key]
        currentProf = prof.key
        if templates and not prof.gather then
            local skill = BT.Skill(prof.key) or 0
            local blocks = Candidates(prof)
            -- Mehrere Runden: jede plant mit dem Verbrauch der vorigen. Gewählt wird die Runde, die laut
            -- Verbrauchssimulation wirklich am wenigsten kostet (Gold bzw. Zeit), nicht einfach die letzte.
            -- prefix: schon feststehende Abschnitte ab dem aktuellen Skill (Gratis-Material zuerst, siehe unten);
            -- geplant wird dann ab startSkill mit dem Bestand, der danach übrig ist.
            local function Rounds(prefix, startSkill, startStock, maxRounds)
                local freeUntil = FreeUntil(startStock, nil, MAX_SKILL)
                local segments, reached, consumer, bestScore
                -- eine Planung mit diesen Gratis-Grenzen, bewertet mit der echten Verbrauchssimulation
                local function Try(free)
                    local Price = MakeTimedPricer(free, priceMode)
                    local breaks = {}
                    for _, at in pairs(free) do breaks[at] = true end
                    local segs, reach = PlanAll(templates, blocks, startSkill, Price, false, breaks, priceMode, yield)
                    if reach < MAX_SKILL then segs, reach = PlanAll(templates, blocks, startSkill, Price, true, breaks, priceMode, yield) end
                    if #prefix > 0 then
                        local all = {}
                        for _, seg in ipairs(prefix) do all[#all + 1] = seg end
                        for _, seg in ipairs(segs) do
                            if seg.to > startSkill then
                                seg.from = math.max(seg.from, startSkill)
                                all[#all + 1] = seg
                            end
                        end
                        segs = all
                    end
                    local copy = {}
                    for key, count in pairs(stock) do copy[key] = count end
                    local cons = Simulate(segs, skill, copy, priceMode)
                    local score = cons.bought + cons.seconds * TimeWeight(priceMode)
                    for _, seg in ipairs(segs) do
                        local src = seg.block or seg.cand
                        local _, open = SegmentCrafts(seg, skill)
                        if seg.to > skill then score = score + LearnValue(src.learn, priceMode) end
                        score = score + open * CastTime(src.step) * TimeWeight(priceMode)
                    end
                    if not bestScore or score < bestScore then
                        bestScore, segments, reached, consumer = score, segs, reach, cons
                    end
                    if yield then yield() end
                    return cons
                end
                for _ = 1, maxRounds do
                    local cons = Try(freeUntil)
                    -- einmal als knapp erkannt, bleibt ein Material knapp (sonst pendelt die Planung zwischen zwei Wegen)
                    local nextFree, changed = FreeUntil(startStock, cons, MAX_SKILL), false
                    for key, value in pairs(nextFree) do
                        value = math.min(value, freeUntil[key] or value)
                        nextFree[key] = value
                        if freeUntil[key] ~= value then changed = true end
                    end
                    freeUntil = nextFree
                    if not changed then break end
                end
                -- Bestand, der ohnehin aufgebraucht wird, ist nicht gratis: jedes Stück, das man früh verbraucht, muss
                -- später gekauft werden. Gilt er bis dahin als gratis, wählt die Planung Rezepte, die viel davon
                -- verbrauchen (z. B. Wollhandschuhe mit 3 Ballen statt Wollcapes mit einem). Deshalb zusätzlich eine
                -- Planung, in der knapper Bestand von Anfang an zum Marktpreis zählt; die Simulation entscheidet.
                local scarce, any = {}, false
                for key, value in pairs(freeUntil) do
                    if value > MAX_SKILL then scarce[key] = value else any = true end
                end
                if any then Try(scarce) end
                return segments, reached, consumer, bestScore
            end
            local segments, reached, consumer, bestScore = Rounds({}, skill, stock, 6)
            -- Variante "Gratis-Material zuerst": Rezepte, die man schon kann und deren Material komplett im Bestand
            -- liegt, gleich ab dem aktuellen Skill herstellen, solange sie Punkte bringen (z. B. Gegengift aus
            -- vorhandenen Giftbeuteln, Matschschnapper vor dem Wels). Die Planung oben sieht das nicht, weil
            -- Bestand bis zum Aufbrauchen als gratis gilt, egal wann man ihn nutzt. Zuerst das Rezept, das am
            -- frühesten grau wird, bei Gleichstand das mit dem kleineren Vorrat. Die echte Simulation entscheidet
            -- (gilt für den günstigsten und den schnellsten berechneten Weg; beim schnellsten zählt Zeit vor Gold,
            -- die Variante gewinnt dort also nur ohne zusätzliche Herstellzeit). Der Guide-Weg hat keine Einzelrezepte.
            if mode ~= "cheapest" and skill > 0 then
                local left, s, prefix = {}, skill, {}
                for key, count in pairs(stock) do left[key] = count end
                while s < MAX_SKILL do
                    local best, bestHave
                    for _, step in ipairs(templates) do
                        local crafts = CraftsPerPoint(step, s)
                        if crafts and LearnCost(step) == 0 and not (BT.CRAFT_EXCLUDE and BT.CRAFT_EXCLUDE[step.en]) then
                            local have = math.huge
                            for _, r in ipairs(step.r) do have = math.min(have, (left[r[1]] or 0) / r[2]) end
                            if have >= crafts and (not best or step.g < best.g or (step.g == best.g and have < bestHave)) then
                                best, bestHave = step, have
                            end
                        end
                    end
                    if not best then break end
                    if yield then yield() end
                    local from = s
                    while s < MAX_SKILL do
                        local crafts = CraftsPerPoint(best, s)
                        local enough = crafts ~= nil
                        -- der letzte Punkt darf auch mit etwas weniger als den erwarteten Herstellungen klappen
                        for _, r in ipairs(best.r) do
                            if not enough or (left[r[1]] or 0) < crafts * r[2] * 0.5 then enough = false end
                        end
                        if not enough then break end
                        for _, r in ipairs(best.r) do left[r[1]] = math.max(0, left[r[1]] - crafts * r[2]) end
                        if best.out then left[best.out] = (left[best.out] or 0) + crafts * (best.mk or 1) end
                        s = s + 1
                    end
                    prefix[#prefix + 1] = { cand = { step = best, learn = 0, how = "known", value = 0 }, from = from, to = s }
                end
                if #prefix > 0 and s < MAX_SKILL then
                    local segs2, reach2, cons2, score2 = Rounds(prefix, s, left, 3)
                    -- bei (fast) Gleichstand, bis 1 Silber, gewinnt "Gratis-Material zuerst": so erwartet man es
                    if score2 and score2 <= bestScore + 100 then
                        segments, reached, consumer = segs2, reach2, cons2
                    end
                end
            end
            local steps, seconds = {}, 0
            for _, seg in ipairs(segments) do
                local src = seg.block or seg.cand
                local all, open = SegmentCrafts(seg, skill)
                local step = {}
                for k, v in pairs(src.step) do step[k] = v end
                step.f, step.t, step.c = seg.from, seg.to, math.max(1, math.ceil(all - 1e-9))
                step.costMat = seg.cost or 0
                step.costLearn = seg.to > skill and src.learn or 0
                step.learnHow, step.estimated = src.how, seg.est
                step.seconds = open * CastTime(src.step) + (seg.extraSeconds or 0)
                seconds = seconds + step.seconds
                -- beim berechneten Weg spielt die Herkunft keine Rolle, beim Guide-Weg schon
                step.fromGuide = mode == "cheapest" and src.guide or nil
                if seg.block then step.y, step.l, step.g = nil, nil, nil end
                if step.costLearn >= UNAVAILABLE then step.unavailable = true step.costLearn = 0 end
                steps[#steps + 1] = step
            end
            local plan = Finish(steps)
            plan.seconds = seconds
            -- Abgleich mit den ganzen Guides, gerechnet wie in den Menüs: ist einer günstiger (z. B. weil die
            -- Planung den Bestand anders verteilt), wird er übernommen. So ist der eigene Weg nie teurer als ein Guide.
            if priceMode == "cost" and EvalSteps then
                local skills = BT.ProfCounted(prof.key) and BT.FilteredSkills(prof.key) or { skill }
                if #skills == 0 then skills = { skill } end
                local menuBest = MenuScore(plan.steps, prof.key, stock, skills)
                local winner
                for _, guide in ipairs(BT.GuideList(prof, true)) do
                    local last = guide.steps[#guide.steps]
                    if not guide.lump and last and last.t >= reached and not TooEarly(guide.steps, skill) then
                        local score = MenuScore(guide.steps, prof.key, stock, skills)
                        if score < menuBest - 1 then menuBest, winner = score, guide end
                        if yield then yield() end
                    end
                end
                if winner then
                    plan = Finish(GuideAsPlan(winner, prof.key, stock, skill))
                    local guideSeconds = 0
                    for _, step in ipairs(winner.steps) do
                        if not step.lump then guideSeconds = guideSeconds + BT.StepRemaining(step, prof.key) * CastTime(step) end
                    end
                    plan.seconds, plan.fromGuide = guideSeconds, winner.title
                    -- Verbrauch des übernommenen Guides an den nächsten Beruf weitergeben
                    local copy = {}
                    for key, count in pairs(stock) do copy[key] = count end
                    EvalSteps(winner.steps, prof.key, copy, skill)
                    consumer = { stock = copy }
                end
            end
            if yield then yield() end
            stock = consumer.stock -- Rest geht an den nächsten Beruf
            out[prof.key] = plan
        end
    end
    return out
end

-- ===== Zwischenspeicher und Hintergrundrechnung =====
-- Ergebnis je Modus zwischenspeichern; neu gerechnet wird nur, wenn sich die Eingaben (BT.inputSig: Bestand,
-- Preise, Skills, gelernte Rezepte, Filter) geändert haben und neu gerechnet werden soll (Stale). Die Rechnung
-- läuft im Hintergrund, bis dahin gilt das alte Ergebnis.
-- Alle offenen Rechnungen (höchstens eine je Modus) teilen sich einen Takt mit festem Zeitbudget je Bild: so
-- ruckelt das Spiel nicht, und trotzdem ist alles nach rund einer Sekunde fertig (früher ein kleines Stück je
-- Bild, das dauerte je nach Bildrate viele Sekunden). Zuerst der Modus, dessen Guide gerade gewählt ist.
local FRAME_BUDGET_MS = 4   -- Rechenzeit je Bild außerhalb des Kampfes
local COMBAT_BUDGET_MS = 1  -- im Kampf deutlich weniger
local MODE_OF_GUIDE = { allrecipes = "cost", fastest = "time", cheapest = "cheapest" }
local MODES = { "cost", "cheapest", "time" }
local plans = { cost = {}, time = {}, cheapest = {} }
local jobs = {}
local ticking = false
local Clock = debugprofilestop or (os and os.clock and function() return os.clock() * 1000 end)

-- Modi, deren Guide gerade gewählt ist (für einen Beruf oder für alle)
local function ModesInUse()
    local used, opt = {}, BT.db and BT.db.opt
    if not opt then return used end
    local mode = MODE_OF_GUIDE[opt.guideAll or ""]
    if mode then used[mode] = true end
    for _, key in pairs(opt.guide or {}) do
        mode = MODE_OF_GUIDE[key]
        if mode then used[mode] = true end
    end
    return used
end

local function NextJob()
    local used = ModesInUse()
    for _, mode in ipairs(MODES) do
        if used[mode] and jobs[mode] then return mode, jobs[mode] end
    end
    for _, mode in ipairs(MODES) do
        if jobs[mode] then return mode, jobs[mode] end
    end
end

local function Tick()
    local budget = (InCombatLockdown and InCombatLockdown()) and COMBAT_BUDGET_MS or FRAME_BUDGET_MS
    local start = Clock and Clock()
    local refresh = false
    repeat
        local mode, job = NextJob()
        if not job then break end
        local ok, result = coroutine.resume(job.co)
        if not ok then
            jobs[mode] = nil
            if geterrorhandler then geterrorhandler()(result) end
        elseif coroutine.status(job.co) == "dead" then
            jobs[mode] = nil
            result.sig, result.ctx = job.sig, job.ctx
            plans[mode] = result
            BT.planVersion = BT.planVersion + 1
            -- Anzeige erneuern, sobald der gewählte Guide fertig ist, und wenn alles fertig ist
            refresh = refresh or ModesInUse()[mode] or not next(jobs)
        end
    until not (start and Clock() - start < budget)
    if next(jobs) then C_Timer.After(0, Tick) else ticking = false end
    if refresh and BT.Update then BT.Update() end
end

local function StartJob(mode, sig)
    local job = jobs[mode]
    if job and job.sig == sig then return end -- läuft schon mit diesen Eingaben
    -- eine ältere Rechnung wird einfach ersetzt (ihre Coroutine wird nicht mehr fortgesetzt)
    jobs[mode] = {
        co = coroutine.create(function() return ComputePlans(mode, coroutine.yield) end),
        sig = sig, ctx = BT.inputCtx,
    }
    if not ticking then
        ticking = true
        C_Timer.After(0, Tick)
    end
end

local function GetPlans(mode)
    local cache, sig = plans[mode], BT.inputSig
    if not Stale(cache, mode) then return cache end
    dirty[mode] = false
    if BT.syncCompute or cache.sig == nil or not (C_Timer and C_Timer.After and coroutine) then
        local out = ComputePlans(mode)
        out.sig, out.ctx = sig, BT.inputCtx
        plans[mode] = out
        jobs[mode] = nil
        BT.planVersion = BT.planVersion + 1
        return out
    end
    StartJob(mode, sig)
    return cache
end

-- Läuft gerade eine Rechnung im Hintergrund?
function BT.PlansBusy() return next(jobs) ~= nil end

-- Passt ein schon gerechnetes Ergebnis nicht mehr zu den Eingaben (und rechnet auch nichts daran)?
local function Outdated(mode)
    local cache, job = plans[mode], jobs[mode]
    if cache.sig == nil or cache.sig == BT.inputSig then return false end
    return not (job and job.sig == BT.inputSig)
end

-- relevant: nur diese Modi prüfen (Tabelle Modus -> true), sonst alle
function BT.PlansOutdated(relevant)
    for _, mode in ipairs(MODES) do
        if (not relevant or relevant[mode]) and Outdated(mode) then return true end
    end
    return false
end

-- Knopf "Wege neu berechnen" (und automatische Aktualisierung): mit den aktuellen Daten im Hintergrund neu rechnen.
function BT.RefreshPlans()
    BT.MarkPlansDirty()
    BT.Update()
end

-- Automatisch neu rechnen, wenn sich Bestand, Skills oder Rezepte geändert haben (z. B. beim Looten): erst, wenn
-- AUTO_DELAY Sekunden nichts mehr passiert ist, spätestens AUTO_MAX_WAIT nach der ersten Änderung, und
-- höchstens alle AUTO_GAP Sekunden. Nur, wenn die Ergebnisse gebraucht werden (Fenster offen oder eigener Guide
-- gewählt); sonst rechnet das Öffnen des Fensters ohnehin neu. Im Kampf wird gewartet.
local AUTO_DELAY, AUTO_MAX_WAIT, AUTO_GAP, COMBAT_RETRY = 2, 8, 10, 5
local autoToken, pendingSince, lastAuto = 0, nil, nil

local function Now() return GetTime and GetTime() or 0 end

-- Modi, deren Ergebnis gerade gebraucht wird: bei offenem Fenster alle (Kosten in den Auswahlmenüs),
-- sonst nur die gewählten eigenen Guides (Route, Materialbedarf, Tooltips); nil = keiner
local function Needed()
    local frame = BerufeTrackerFrame
    if frame and frame.IsShown and frame:IsShown() then return nil end
    local used = ModesInUse()
    return used, next(used) == nil
end

local function OutdatedAndNeeded()
    local relevant, none = Needed()
    return not none and BT.PlansOutdated(relevant)
end

function BT.SchedulePlanRefresh()
    if BT.syncCompute or not (C_Timer and C_Timer.After) then return end
    if not OutdatedAndNeeded() then return end
    local now = Now()
    pendingSince = pendingSince or now
    autoToken = autoToken + 1
    local token = autoToken
    local wait = math.max(0, math.min(AUTO_DELAY, pendingSince + AUTO_MAX_WAIT - now))
    if lastAuto then wait = math.max(wait, lastAuto + AUTO_GAP - now) end
    local function Fire()
        if token ~= autoToken then return end -- eine neuere Änderung hat einen eigenen Zeitpunkt
        if InCombatLockdown and InCombatLockdown() then C_Timer.After(COMBAT_RETRY, Fire) return end
        pendingSince = nil
        if not OutdatedAndNeeded() then return end
        lastAuto = Now()
        BT.RefreshPlans()
    end
    C_Timer.After(wait, Fire)
end

function BT.ComputeAllRecipes() return GetPlans("cost") end
function BT.ComputeCheapest() return GetPlans("cheapest") end
function BT.ComputeFastest() return GetPlans("time") end

local function OwnGuide(prof, key, title, url, compute)
    if prof.gather or not TEMPLATES[prof.key] then return nil end
    local guide = { key = key, title = title, cheapest = true, url = url }
    return setmetatable(guide, { __index = function(_, k)
        local plan = compute()[prof.key]
        if k == "steps" then return plan and #plan.steps > 0 and plan.steps or prof.steps end
        if k == "plan" then return plan end
    end })
end

function BT.AllRecipesGuide(prof)
    return OwnGuide(prof, "allrecipes", L["Günstigster berechneter Weg"],
        L["Eigener Guide aus allen Rezepten des Berufs (Forever-Spieldaten): je Skillpunkt das billigste Rezept nach Farbe und Chance, mit AH-, Händler-, Lehrer- und Rezeptpreisen; gelernte Rezepte und vorhandene Materialien zählen gratis."],
        BT.ComputeAllRecipes)
end

function BT.FastestGuide(prof)
    return OwnGuide(prof, "fastest", L["Schnellster berechneter Weg"],
        L["Eigener Guide aus allen Rezepten des Berufs: je Skillpunkt das Rezept mit der kürzesten Herstellzeit (Zauberzeit und Chance auf einen Punkt); bei Gleichstand das billigere."],
        BT.ComputeFastest)
end

-- ===== Kosten jedes Guides ab dem aktuellen Skill (für Auswahlmenüs und "Guide für alle") =====
-- Gleiche Rechnung für alle Guides: Material zum Marktpreis, vorhandene Materialien zuerst (über die Berufe
-- nacheinander verteilt), Lernkosten je Rezept einmal, nicht erhältliche Rezepte gezählt statt bezahlt.
EvalSteps = function(steps, profKey, stock, skill)
    local missing, learned, learnCost = 0, {}, 0
    local consumer = NewConsumer(stock)
    consumer.log = BT.costLog -- nur zur Diagnose
    skill = skill or BT.Skill(profKey) or 0
    for _, step in ipairs(steps) do
        local amounts = {}
        if step.lump then
            local part = skill >= step.t and 0 or (skill <= step.f and 1 or (step.t - skill) / (step.t - step.f))
            if part > 0 then for _, r in ipairs(step.r) do amounts[#amounts + 1] = { r[1], math.ceil(r[2] * part) } end end
        else
            local c = 0
            for s = math.max(skill, step.f), step.t - 1 do c = c + StepCrafts(step, s) end
            c = math.ceil(c - 1e-9)
            if c > 0 then
                for _, r in ipairs(step.r) do amounts[#amounts + 1] = { r[1], c * r[2] } end
                if step.out then amounts.out = c * (step.mk or 1) end
            end
        end
        if #amounts > 0 then
            consumer.at = step.f
            for _, a in ipairs(amounts) do consumer.Take(a[1], a[2]) end
            if amounts.out then stock[step.out] = (stock[step.out] or 0) + amounts.out end
            if not step.lump and not learned[step.en] then
                learned[step.en] = true
                local learn = LearnCost(step, profKey)
                -- lange Abklingzeit oder nur über Quest: so nicht machbar, wie ein fehlendes Rezept zählen
                if learn >= UNAVAILABLE or (BT.CRAFT_EXCLUDE and BT.CRAFT_EXCLUDE[step.en]) then missing = missing + 1 else learnCost = learnCost + learn end
            end
        end
    end
    return consumer.bought + learnCost, missing, consumer.estimated, learnCost, consumer.estimatedCost or 0
end

local costCache = {}

-- Ergebnis: [Guide-Schlüssel] = { total, missing, estimated, prof = { [Beruf] = {cost, missing} } },
-- dazu .active = Summe der gerade gewählten Guides.
function BT.GuideCosts()
    -- neu nur, wenn sich Eingaben, eigene Pläne oder die Guide-Auswahl geändert haben
    local key = (BT.syncCompute and tostring(BT.inputSig) or (tostring(BT.inputCtx) .. "|" .. (BT.openStamp or 0)))
        .. "|" .. BT.planVersion .. "|" .. tostring(BT.db.opt.guideAll)
    for profKey, guideKey in pairs(BT.db.opt.guide) do key = key .. "|" .. profKey .. "=" .. guideKey end
    if costCache.key == key then return costCache end
    local out = { key = key }
    local function Run(pickGuide)
        local stock = {}
        for item, count in pairs(BT.totals or {}) do stock[item] = count end
        local res = { total = 0, missing = 0, estimated = false, prof = {} }
        -- zuerst die Berufe, die beim Filter mitzählen (sie bilden die Summe und teilen sich den Bestand),
        -- danach die übrigen nur für das Auswahlmenü des einzelnen Berufs
        local log = BT.costLog
        for pass = 1, 2 do
            BT.costLog = pass == 1 and log or nil
            for _, prof in ipairs(BT.PROFS) do
                local counted = BT.ProfCounted(prof.key)
                -- Sammelberufe zählen nicht (ihr Material sammelt man selbst), wie in der Materialliste
                if not prof.gather and not BT.db.opt.off[prof.key] and counted == (pass == 1) then
                    local guide = pickGuide(prof)
                    local own = pass == 1 and stock or {}
                    if pass == 2 then for item, count in pairs(stock) do own[item] = count end end
                    -- wie die Materialliste: bei mehreren Charakteren jeder mit seinem eigenen Skill
                    local skills = counted and BT.FilteredSkills(prof.key) or { BT.Skill(prof.key) or 0 }
                    local cost, missing, est, learn, guess = 0, 0, false, 0, 0
                    for _, skill in ipairs(skills) do
                        local c, m, e, l, x = EvalSteps(guide.steps, prof.key, own, skill)
                        cost, missing, est, learn, guess = cost + c, math.max(missing, m), est or e, learn + l, guess + x
                    end
                    res.prof[prof.key] = { cost = cost, missing = missing, counted = counted, learn = learn, guess = guess }
                    if counted then
                        res.total, res.missing = res.total + cost, res.missing + missing
                        res.learn = (res.learn or 0) + learn
                        res.guess = (res.guess or 0) + guess
                        res.estimated = res.estimated or est
                    end
                end
            end
        end
        return res
    end
    for _, entry in ipairs(BT.ALL_GUIDES) do
        out[entry.key] = Run(function(prof)
            local list = BT.GuideList(prof)
            for _, guide in ipairs(list) do if guide.key == entry.key then return guide end end
            return list[1]
        end)
    end
    local all = BT.db.opt.guideAll
    if all and out[all] and not next(BT.db.opt.guide) and not BT.diagLog then
        out.active = out[all] -- ein Guide für alle Berufe: dieselbe Rechnung wie oben, nicht noch einmal
    else
        BT.costLog = BT.diagLog -- Diagnose: Einkäufe der aktiven Auswahl je Material
        out.active = Run(BT.ActiveGuide)
        BT.costLog = nil
    end
    costCache = out
    return out
end
