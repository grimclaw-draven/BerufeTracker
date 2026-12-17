-- BerufeTracker: own guide "Günstigster Weg".
-- Building blocks are all steps of all guides of a profession. The cheapest chain to the end is chosen,
-- with material costs (AH or vendor with unlimited stock), trainer and recipe costs.
-- Owned materials (all characters of the own faction) count as free until they are used up.
-- Vendor goods with limited stock (recipes as well as materials) only count if they are available in the AH.
local _, BT = ...
local L = BT.L
local COSTS = BT.COSTS or { train = {}, recipe = {}, vendor = {}, sell = {} }

local UNAVAILABLE = 10000000 -- 1000g: recipe not obtainable (drop only, not in the AH) -> only without an alternative
local UNKNOWN_PRICE = 1000   -- 10s per unit when there is no clue at all
local ESTIMATE_FACTOR = 4    -- without an AH price: vendor sell price x 4 as a rough estimate
local BELOW = 0.001          -- steps below the current skill hardly count (only so the route stays complete)
local TIME_WEIGHT = 1000000  -- fastest way: 100g per second, so time always comes before gold
local TIE_WEIGHT = 0.01      -- cheapest way: time only as a tiny tie-breaker when gold is equal

local dirty = { cost = true, time = true, cheapest = true }
BT.planVersion = 0

-- Recompute with current data: when opening the window, via the button "Wege neu berechnen" and
-- automatically shortly after the stock changed (BT.SchedulePlanRefresh). Changed settings (filter, character,
-- faction, deselected professions) recompute immediately anyway.
function BT.MarkPlansDirty()
    dirty.cost, dirty.time, dirty.cheapest = true, true, true
    BT.openStamp = (BT.openStamp or 0) + 1
end

-- Does it need recomputing? (Tests always compute with current data)
local function Stale(cache, kind)
    if cache.sig == nil then return true end
    if cache.sig == BT.inputSig then
        dirty[kind] = false -- already up to date: the "recompute" request is fulfilled (otherwise the next change would recompute immediately)
        return false
    end
    return BT.syncCompute or cache.ctx ~= BT.inputCtx or dirty[kind]
end



local StepCrafts -- crafts per skill point for each step (set below once the recipe templates exist)

local function Prices(key) return (BT.db and BT.db.prices and BT.db.prices[key]) or {} end

-- Market price per unit without stock: AH or vendor with unlimited stock. Returns price and source.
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

-- Cost to learn a recipe: 0 if known or the recipe item is already there.
local currentProf -- profession currently being computed (for "learned" on the right character)
local function LearnCost(step, profKey)
    if step.src == "A" then return 0, "auto" end
    if BT.RecipeStatus(step, profKey or currentProf) ~= "missing" then return 0, "known" end
    -- source unknown in Forever (e.g. the "discolored" potions): usable only once learned
    if step.src == "U" or (BT.UNKNOWN_SOURCE and BT.UNKNOWN_SOURCE[step.en]) then return UNAVAILABLE, "unknown" end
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

-- Market price with an estimate if there is none (without stock, without crafting).
local function BaseMarket(key)
    local price, how = Market(key)
    if price then return price, how end
    local sell = COSTS.sell[key]
    if sell then return sell * ESTIMATE_FACTOR, "est" end
    return UNKNOWN_PRICE, "none"
end

-- Time per unit to craft an intermediate product yourself: cast time plus cooldown as waiting time (seconds).
-- Mooncloth, Arcanite Bar, transmutations: hours to days per craft. Bought items cost no time.
local function MakeTime(key)
    local entry = BT.CRAFT_TIME and BT.CRAFT_TIME[key]
    if not entry then return 0 end
    return (entry[1] + entry[2]) / math.max(1, entry[3] or 1)
end
BT.MakeTime = MakeTime

local function TimeWeight(mode) return mode == "time" and TIME_WEIGHT or TIE_WEIGHT end

-- Replays material consumption: first from stock, whatever is missing is bought or - if cheaper -
-- crafted from raw materials (including own ones, e.g. Bolt of Linen Cloth from owned Linen Cloth).
-- Mode "time": crafting additionally costs its time (including cooldown), buying in the AH costs none.
-- ranOut[key] = skill at which the stock of a material was used up; seconds = time for intermediate products.
local function NewConsumer(stock, mode)
    local self = { stock = stock, bought = 0, estimated = false, ranOut = {}, at = 0, seconds = 0 }
    local weight = TimeWeight(mode)
    local function Unit(key, depth) -- value per unit right now (gold, in time mode plus time)
        if (stock[key] or 0) > 1e-9 then return 0 end
        local price = Market(key) -- without a real price: craft intermediate products instead of using an estimated price
        local recipe = BT.RECIPES[key]
        if recipe and depth < 5 then
            local sum = 0
            for reagent, amount in pairs(recipe.reag) do sum = sum + Unit(reagent, depth + 1) * amount end
            sum = sum / recipe.makes + MakeTime(key) * weight
            if not price or sum < price then return sum end
        end
        if price then return price end
        return (BaseMarket(key)) + MakeTime(key) * weight -- only craftable yourself: time counts too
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
            self.seconds = self.seconds + rest * MakeTime(key) -- without a market price, only crafting it yourself remains
        end
        if self.log then self.log[key] = (self.log[key] or 0) + rest end
        self.bought = self.bought + rest * price
        if how == "est" or how == "none" then
            self.estimated = true
            self.estimatedCost = (self.estimatedCost or 0) + rest * price -- estimated share (without a real price)
        end
    end
    return self
end
BT.NewConsumer = NewConsumer

-- Unit price per skill: free as long as the stock lasts according to the last simulation (freeUntil[key] = used up
-- from this skill on), otherwise market or crafting. Intermediate results cached per skill.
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

-- Replay the consumption of a planned route. Segments: { cand = {step}, from, to } (recipe, chance per point)
-- or { block = {step, perPoint}, from, to } (guide section). Sets seg.cost and seg.est.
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
            -- crafted intermediate products (e.g. Bolt of Silk Cloth) are available again later
            if step.out then consumer.stock[step.out] = (consumer.stock[step.out] or 0) + c * (step.mk or 1) end
        end
        seg.cost, seg.est = consumer.bought - before, consumer.estimated
        seg.extraSeconds = consumer.seconds - beforeSeconds -- time for intermediate products crafted yourself
        consumer.estimated = est or consumer.estimated
    end
    return consumer
end

-- Stock that is free up to which skill (after a simulation).
local function FreeUntil(stock, consumer, maxSkill)
    local out = {}
    for key, count in pairs(stock) do
        if count > 0 then out[key] = consumer and consumer.ranOut[key] or (maxSkill + 1) end
    end
    return out
end

-- All steps of all guides of a profession, duplicates merged.
local function Candidates(prof)
    local list, seen = {}, {}
    for _, guide in ipairs(BT.GuideList(prof, true)) do
        if not guide.lump then
            for _, step in ipairs(guide.steps) do
                local id = step.en .. "|" .. step.f .. "|" .. step.t .. "|" .. step.c
                -- cooldown and quest recipes do not apply to either of the own guides (BT.CRAFT_EXCLUDE)
                if step.t > step.f and not seen[id] and not (BT.CRAFT_EXCLUDE and BT.CRAFT_EXCLUDE[step.en]) then
                    seen[id] = true
                    list[#list + 1] = { step = step, guide = guide.title }
                end
            end
        end
    end
    return list
end

-- Merge identical recipes directly in a row into one step; rebuild the sums
-- (learning cost and unobtainable recipes only once per recipe).
local function Finish(steps)
    local merged = {}
    for _, step in ipairs(steps) do
        local prev = merged[#merged]
        if prev and prev.en == step.en and prev.t == step.f then
            prev.t, prev.c = step.t, prev.c + step.c
            if (prev.src or "") == "" then prev.src = step.src end -- source from the recipe data instead of "unknown"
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

-- Guide entry for the selection; the steps are only computed when needed.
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

-- ===== Guide "Günstigster berechneter Weg": independent of the other guides =====
-- Building blocks are all recipes of the profession from the Forever game data (BT.ALLREC). For each skill point the
-- expected number of crafts counts by color: orange certain, from yellow chance (gray - skill) / (gray - yellow).
-- Learning cost counts as soon as a recipe is used for the first time.

local function NormalizeName(text) return (tostring(text):lower():gsub("[%p%s]", "")) end

-- Build step templates once at load time (names, aliases for "already learned", recipe items for the inventory).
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
-- Recipes without a known source in Forever, by English name (also for guide steps that list them as trainer recipes)
BT.UNKNOWN_SOURCE = {}
for _, list in pairs(TEMPLATES) do
    for _, step in ipairs(list) do
        if step.src == "U" then BT.UNKNOWN_SOURCE[step.en] = true end
    end
end
BT.RECIPE_TEMPLATES = TEMPLATES

-- Expected crafts for one skill point at skill s; nil if the recipe no longer counts there (or not yet).
local function CraftsPerPoint(step, s)
    if s < step.l or s >= step.g then return nil end
    local chance = 1
    if s >= step.y and step.g > step.y then chance = (step.g - s) / (step.g - step.y) end
    return 1 / (chance * step.su)
end
BT.CraftsPerPoint = CraftsPerPoint

-- Recipe template (with color thresholds) for any step, including from the foreign guides
local TEMPLATE_BY_EN = {}
for _, list in pairs(TEMPLATES) do
    for _, tpl in ipairs(list) do TEMPLATE_BY_EN[tpl.en] = TEMPLATE_BY_EN[tpl.en] or tpl end
end
function BT.StepTemplate(step)
    if step.l and step.y and step.g then return step end
    return TEMPLATE_BY_EN[step.en]
end

-- Crafts for one skill point at skill s, as computed: own recipe steps by recipe color and
-- chance; steps of the foreign guides (and sections taken over from them) with the guide's number - the foreign
-- guides stay as they are, and the own way is never more expensive than a guide.
StepCrafts = function(step, s)
    local c = step.l and step.y and step.g and CraftsPerPoint(step, s)
    if c then return c end
    return step.c / math.max(1, step.t - step.f)
end
BT.StepCrafts = StepCrafts


local MAX_SKILL = 300

-- Cast time per craft in seconds: from the recipe data, for guide steps via the recipe name.
local CAST_BY_NAME = {}
for _, list in pairs(TEMPLATES) do
    for _, step in ipairs(list) do CAST_BY_NAME[step.en] = CAST_BY_NAME[step.en] or step.ct end
end
local function CastTime(step) return step.ct or CAST_BY_NAME[step.en] or 5 end
BT.CastTime = CastTime

-- Crafting time from now for a guide (display only): own ways from their computation, otherwise the open
-- crafts of the guide (its own numbers) times the recipe's cast time. Shopping lists have none.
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

-- Mode "time" (fastest way): one second of crafting time weighs more than any gold, gold only decides on a
-- tie. Unobtainable recipes remain the last choice in both modes.
local function LearnValue(learn, mode)
    if mode == "time" and learn >= UNAVAILABLE then return learn * 100000 end
    return learn
end

-- Cheapest (or fastest) way point by point. Two kinds of building blocks:
--  * Recipes (state = last used recipe, crafts per point by color and chance)
--  * Sections of the other guides (with their craft counts), start at any skill, end at a section boundary.
-- Material costs are evaluated for each skill point individually: stock is only free until, according to the simulation,
-- it is used up (also within a long guide section).
local function PlanAll(steps, blocks, skill, Price, withUnavailable, breaks, mode, yield)
    -- cost of one craft at skill s; changes only at the points where a material is used up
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
        -- fastest way: time before gold; cheapest way: time only as a tiny tie-breaker
        -- (e.g. two recipes from free stock: the one with fewer crafts wins)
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
            -- at the earliest from the recipe's learning level (some guides start a recipe before you can learn it)
            local tpl = BT.StepTemplate(step)
            block.first = math.max(step.f, tpl and tpl.l or step.f)
            -- cost up to each skill in the section, point by point: crafts by chance, stock only
            -- as long as it lasts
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

    local arrive = { [1] = 0 } -- cheapest cost to reach skill s
    local viaBlock = {}        -- [s] = {from, block} if s is reached most cheaply via a guide section
    local pend = {}
    local cur, bestArg, switched = {}, {}, {}
    local reached = 1
    for s = 1, MAX_SKILL - 1 do
        local base = arrive[s]
        if yield and s % 10 == 0 then yield() end -- compute in small pieces in the background (time budget per frame)
        if not base then
            -- reachable only via a guide section (guide way without single recipes): continue here, recipe chains end
            cur = {}
            local p = pend[s + 1]
            if p then arrive[s + 1], viaBlock[s + 1] = p[1], { p[2], p[3] } reached = s + 1 end
        else
        local weight = s >= skill and 1 or BELOW
        -- guide sections that can start at s
        for _, block in ipairs(guideBlocks) do
            local step = block.step
            if block.first <= s and s < step.t then
                for _, e in ipairs(endList) do
                    if e > s and e <= step.t then
                        -- full learning cost as soon as the section reaches beyond the current skill
                        local total = base + (block.pre[e] - block.pre[s]) + block.value * (e > skill and 1 or weight)
                        if not pend[e] or total < pend[e][1] then pend[e] = { total, s, block } end
                    end
                end
            end
        end
        -- recipes point by point
        local new, best, arg, sw = {}, nil, nil, {}
        for index, cand in ipairs(usable) do
            local crafts = CraftsPerPoint(cand.step, s)
            if crafts then
                local cont = cur[index]
                -- a recipe started below the current skill has paid its learning cost only with BELOW; if it is
                -- used further from here, it counts in full (otherwise e.g. a pattern from 90 at skill 91 looks free)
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
    -- backtrack: segments {cand or block, from, to}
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

-- Materials and crafts of a segment (open = from the current skill).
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

-- Computes all professions one after another (stock is distributed across the professions). yield: pause between the parts,
-- so the computation can run in the background over several frames.
-- mode: "cost" (cheapest computed way), "time" (fastest), "cheapest" (cheapest guide way: only
-- sections of the guides, no single recipes; same computation as "cost").
local EvalSteps -- below: cost of a way as in the selection menus

-- Cost of a way as in the menus (all skills of the filter), unobtainable recipes as a penalty.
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

-- Does a guide use a recipe from the current skill on before it can be learned? Then it is not feasible like this
-- and is not taken over as an own way (the guide itself stays unchanged).
local function TooEarly(steps, skill)
    for _, step in ipairs(steps) do
        local tpl = step.t > skill and BT.StepTemplate(step)
        if tpl and tpl.l and math.max(step.f, skill) < tpl.l then return true end
    end
    return false
end
BT.GuideTooEarly = TooEarly

-- A whole foreign guide as an own way (taken over unchanged, cost per step as in the menus).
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

-- ===== Tries with leftover stock =====
-- A known recipe whose materials are in stock, but only for part of a skill point (e.g. 2x Blackmouth Oil at
-- alchemy 97, 15 % per craft). The per-point planning never picks it, yet crafting it can be worth it: the
-- materials are not needed by any way any more, the product keeps (or gains) value, and every point it
-- yields is a point the next step does not have to pay for. Values: what you would get for it, i.e. the
-- higher of vendor sell price and 95 % of the AH price (auction cut).
local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local function SellValue(key, itemID)
    local sell = key and COSTS.sell[key]
    if not sell and itemID and GetInfo then
        local ok, value = pcall(function() return select(11, GetInfo(itemID)) end)
        if ok and type(value) == "number" and not (issecretvalue and issecretvalue(value)) then sell = value end
    end
    local entry = key and BT.db and BT.db.prices and BT.db.prices[key]
    local ah = entry and entry.ah
    return math.max(sell or 0, ah and ah * 0.95 or 0)
end

-- Price at a vendor with unlimited supply, else nil
local function VendorPrice(key)
    local price, source = BT.Price(key)
    if price and source == BT.L["Händler"] then return price end
    return nil
end

-- Expected skill points of n crafts from skill s on (the chance drops after each success).
local function ExpectedPoints(step, s, n)
    local dist, expected = { [0] = 1 }, 0
    for _ = 1, n do
        local nextDist = {}
        for gained, prob in pairs(dist) do
            local crafts = CraftsPerPoint(step, s + gained)
            local chance = crafts and math.min(1, 1 / crafts) or 0
            nextDist[gained] = (nextDist[gained] or 0) + prob * (1 - chance)
            nextDist[gained + 1] = (nextDist[gained + 1] or 0) + prob * chance
        end
        dist = nextDist
    end
    for gained, prob in pairs(dist) do expected = expected + gained * prob end
    return expected, 1 - (dist[0] or 0)
end

local MAX_TRIES = 3
local function AddTries(plan, templates, skill, stock, mode, profKey)
    local first
    for _, step in ipairs(plan.steps) do
        if step.t > skill and not step.try then first = step break end
    end
    local points = first and (first.t - math.max(first.f, skill)) or 0
    local goldPerPoint = points > 0 and (first.costMat or 0) / points or 0
    local secondsPerPoint = points > 0 and (first.seconds or 0) / points or 0
    local tries = {}
    currentProf = profKey
    for _ = 1, MAX_TRIES do
        local best
        for _, step in ipairs(templates) do
            local crafts = CraftsPerPoint(step, skill)
            if crafts and LearnCost(step) == 0 and not (BT.CRAFT_EXCLUDE and BT.CRAFT_EXCLUDE[step.en])
                and not (first and first.en == step.en) and not tries[step.en] then
                -- materials from the leftover stock; vendor goods (vials, thread …) may be bought instead
                local have, fromStock = math.huge, false
                for _, r in ipairs(step.r) do
                    local n = math.floor((stock[r[1]] or 0) / r[2])
                    if n >= 1 then fromStock = true end
                    if not VendorPrice(r[1]) then have = math.min(have, n) end
                end
                -- a whole point and more is a case for the normal planning ("Gratis-Material zuerst")
                if fromStock and have >= 1 and have < crafts then
                    local expected, chance = ExpectedPoints(step, skill, have)
                    local matValue = 0
                    for _, r in ipairs(step.r) do
                        local need = r[2] * have
                        local owned = math.min(need, math.max(0, stock[r[1]] or 0))
                        matValue = matValue + SellValue(r[1]) * owned + (VendorPrice(r[1]) or 0) * (need - owned)
                    end
                    local prodValue = SellValue(step.out, step.item) * (step.mk or 1) * have
                    local saved = expected * goldPerPoint
                    local net = matValue - prodValue - saved
                    local ok = net < 0
                    if mode == "time" then ok = ok and have * CastTime(step) < expected * secondsPerPoint end
                    if ok and (not best or net < best.net) then
                        best = { step = step, n = have, net = net, expected = expected, chance = chance,
                                 matValue = matValue, prodValue = prodValue, saved = saved }
                    end
                end
            end
        end
        if not best then break end
        tries[best.step.en] = true
        for _, r in ipairs(best.step.r) do stock[r[1]] = math.max(0, (stock[r[1]] or 0) - r[2] * best.n) end
        if best.step.out then stock[best.step.out] = (stock[best.step.out] or 0) + best.n * (best.step.mk or 1) end
        local step = {}
        for k, v in pairs(best.step) do step[k] = v end
        step.f, step.t, step.c = skill, skill, best.n
        step.costMat, step.costLearn, step.learnHow = 0, 0, "known"
        step.seconds = best.n * CastTime(best.step)
        local perPoint = CraftsPerPoint(best.step, skill)
        step.try = { expected = best.expected, chance = best.chance, perCraft = perPoint and math.min(1, 1 / perPoint) or 0, matValue = best.matValue,
                     prodValue = best.prodValue, saved = best.saved }
        table.insert(plan.steps, 1, step)
    end
end
BT.ExpectedPoints = ExpectedPoints

local function ComputePlans(mode, yield)
    local priceMode = mode == "time" and "time" or "cost"
    local stock = {}
    for key, count in pairs(BT.totals or {}) do stock[key] = count end
    local out, pending = {}, {}
    for _, prof in ipairs(BT.PROFS) do
        local templates = mode == "cheapest" and {} or TEMPLATES[prof.key]
        currentProf = prof.key
        if templates and not prof.gather then
            local skill = BT.Skill(prof.key) or 0
            local blocks = Candidates(prof)
            -- Several rounds: each plans with the consumption of the previous one. The round chosen is the one that according to
            -- the consumption simulation really costs the least (gold or time), not simply the last one.
            -- prefix: already fixed segments from the current skill on (free materials first, see below);
            -- planning then starts at startSkill with the stock left over after that.
            local function Rounds(prefix, startSkill, startStock, maxRounds)
                local freeUntil = FreeUntil(startStock, nil, MAX_SKILL)
                local segments, reached, consumer, bestScore
                -- one planning with these free limits, evaluated with the real consumption simulation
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
                    -- once recognized as scarce, a material stays scarce (otherwise the planning oscillates between two ways)
                    local nextFree, changed = FreeUntil(startStock, cons, MAX_SKILL), false
                    for key, value in pairs(nextFree) do
                        value = math.min(value, freeUntil[key] or value)
                        nextFree[key] = value
                        if freeUntil[key] ~= value then changed = true end
                    end
                    freeUntil = nextFree
                    if not changed then break end
                end
                -- stock that gets used up anyway is not free: every unit used early must be
                -- bought later. If it counts as free until then, the planning picks recipes that consume a lot
                -- of it (e.g. Wool gloves with 3 bolts instead of Wool capes with one). Therefore additionally a
                -- planning in which scarce stock counts at market price from the start; the simulation decides.
                local scarce, any = {}, false
                for key, value in pairs(freeUntil) do
                    if value > MAX_SKILL then scarce[key] = value else any = true end
                end
                if any then Try(scarce) end
                return segments, reached, consumer, bestScore
            end
            local segments, reached, consumer, bestScore = Rounds({}, skill, stock, 6)
            -- Variant "Gratis-Material zuerst": recipes you already know and whose materials are completely in stock
            -- are crafted right from the current skill as long as they give points (e.g. antidote from
            -- owned venom sacs, Mudsnapper before the catfish). The planning above does not see this, because
            -- stock counts as free until used up, no matter when you use it. First the recipe that turns
            -- gray earliest, on a tie the one with the smaller supply. The real simulation decides
            -- (applies to the cheapest and the fastest computed way; for the fastest, time comes before gold,
            -- so the variant only wins there without extra crafting time). The guide way has no single recipes.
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
                        -- the last point may also succeed with slightly fewer than the expected crafts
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
                    -- on a (near) tie, up to 1 silver, "Gratis-Material zuerst" wins: that is what one expects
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
                -- for the computed way the origin does not matter, for the guide way it does
                step.fromGuide = mode == "cheapest" and src.guide or nil
                if seg.block then step.y, step.l, step.g = nil, nil, nil end
                if step.costLearn >= UNAVAILABLE then step.unavailable = true step.costLearn = 0 end
                steps[#steps + 1] = step
            end
            local plan = Finish(steps)
            plan.seconds = seconds
            -- Comparison with the whole guides, computed as in the menus: if one is cheaper (e.g. because the
            -- planning distributes the stock differently), it is taken over. So the own way is never more expensive than a guide.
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
                    -- pass the consumption of the taken-over guide on to the next profession
                    local copy = {}
                    for key, count in pairs(stock) do copy[key] = count end
                    EvalSteps(winner.steps, prof.key, copy, skill)
                    consumer = { stock = copy }
                end
            end
            if yield then yield() end
            stock = consumer.stock -- the rest goes to the next profession
            out[prof.key] = plan
            if mode ~= "cheapest" and skill > 0 then pending[#pending + 1] = { prof = prof, skill = skill, templates = templates } end
        end
    end
    -- tries with what is left after all professions: no way needs these materials any more
    for _, entry in ipairs(pending) do
        AddTries(out[entry.prof.key], entry.templates, entry.skill, stock, mode, entry.prof.key)
    end
    return out
end

-- ===== Cache and background computation =====
-- Cache the result per mode; recomputed only if the inputs (BT.inputSig: stock,
-- prices, skills, learned recipes, filter) have changed and a recompute is requested (Stale). The computation
-- runs in the background; until then the old result applies.
-- All pending computations (at most one per mode) share one tick with a fixed time budget per frame: so
-- the game does not stutter, and still everything is done after about one second (previously a small piece per
-- frame, which took many seconds depending on the frame rate). First the mode whose guide is currently selected.
local FRAME_BUDGET_MS = 4   -- computation time per frame outside of combat
local COMBAT_BUDGET_MS = 1  -- much less in combat
local MODE_OF_GUIDE = { allrecipes = "cost", fastest = "time", cheapest = "cheapest" }
local MODES = { "cost", "cheapest", "time" }
local plans = { cost = {}, time = {}, cheapest = {} }
local jobs = {}
local ticking = false
local Clock = debugprofilestop or (os and os.clock and function() return os.clock() * 1000 end)

-- Modes whose guide is currently selected (for one profession or for all)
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
            -- refresh the display as soon as the selected guide is done, and when everything is done
            refresh = refresh or ModesInUse()[mode] or not next(jobs)
        end
    until not (start and Clock() - start < budget)
    if next(jobs) then C_Timer.After(0, Tick) else ticking = false end
    if refresh and BT.Update then BT.Update() end
end

local function StartJob(mode, sig)
    local job = jobs[mode]
    if job and job.sig == sig then return end -- already running with these inputs
    -- an older computation is simply replaced (its coroutine is not resumed anymore)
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

-- Is a computation currently running in the background?
function BT.PlansBusy() return next(jobs) ~= nil end

-- Does an already computed result no longer match the inputs (and nothing is computing on it)?
local function Outdated(mode)
    local cache, job = plans[mode], jobs[mode]
    if cache.sig == nil or cache.sig == BT.inputSig then return false end
    return not (job and job.sig == BT.inputSig)
end

-- relevant: check only these modes (table mode -> true), otherwise all
function BT.PlansOutdated(relevant)
    for _, mode in ipairs(MODES) do
        if (not relevant or relevant[mode]) and Outdated(mode) then return true end
    end
    return false
end

-- Button "Wege neu berechnen" (and automatic refresh): recompute in the background with current data.
function BT.RefreshPlans()
    BT.MarkPlansDirty()
    BT.Update()
end

-- Recompute automatically when stock, skills or recipes have changed (e.g. when looting): only once
-- nothing has happened for AUTO_DELAY seconds, at the latest AUTO_MAX_WAIT after the first change, and
-- at most every AUTO_GAP seconds. Only if the results are needed (window open or own guide
-- selected); otherwise opening the window recomputes anyway. In combat it waits.
local AUTO_DELAY, AUTO_MAX_WAIT, AUTO_GAP, COMBAT_RETRY = 2, 8, 10, 5
local autoToken, pendingSince, lastAuto = 0, nil, nil

local function Now() return GetTime and GetTime() or 0 end

-- Modes whose result is currently needed: with the window open all (costs in the selection menus),
-- otherwise only the selected own guides (route, material need, tooltips); nil = none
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
        if token ~= autoToken then return end -- a newer change has its own point in time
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

-- ===== Cost of each guide from the current skill on (for selection menus and "Guide für alle") =====
-- Same computation for all guides: materials at market price, owned materials first (distributed across the professions
-- one after another), learning cost once per recipe, unobtainable recipes counted instead of paid.
EvalSteps = function(steps, profKey, stock, skill)
    local missing, learned, learnCost = 0, {}, 0
    local consumer = NewConsumer(stock)
    consumer.log = BT.costLog -- for diagnostics only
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
                -- long cooldown or quest only: not feasible like this, count like a missing recipe
                if learn >= UNAVAILABLE or (BT.CRAFT_EXCLUDE and BT.CRAFT_EXCLUDE[step.en]) then missing = missing + 1 else learnCost = learnCost + learn end
            end
        end
    end
    return consumer.bought + learnCost, missing, consumer.estimated, learnCost, consumer.estimatedCost or 0
end

local costCache = {}

-- Result: [guide key] = { total, missing, estimated, prof = { [profession] = {cost, missing} } },
-- plus .active = sum of the currently selected guides.
function BT.GuideCosts()
    -- recompute only if inputs, own plans or the guide selection have changed
    local key = (BT.syncCompute and tostring(BT.inputSig) or (tostring(BT.inputCtx) .. "|" .. (BT.openStamp or 0)))
        .. "|" .. BT.planVersion .. "|" .. tostring(BT.db.opt.guideAll)
    for profKey, guideKey in pairs(BT.db.opt.guide) do key = key .. "|" .. profKey .. "=" .. guideKey end
    if costCache.key == key then return costCache end
    local out = { key = key }
    local function Run(pickGuide)
        local stock = {}
        for item, count in pairs(BT.totals or {}) do stock[item] = count end
        local res = { total = 0, missing = 0, estimated = false, prof = {} }
        -- first the professions that count for the filter (they form the sum and share the stock),
        -- then the rest only for the selection menu of the single profession
        local log = BT.costLog
        for pass = 1, 2 do
            BT.costLog = pass == 1 and log or nil
            for _, prof in ipairs(BT.PROFS) do
                local counted = BT.ProfCounted(prof.key)
                -- gathering professions do not count (you gather their materials yourself), as in the material list
                if not prof.gather and not BT.db.opt.off[prof.key] and counted == (pass == 1) then
                    local guide = pickGuide(prof)
                    local own = pass == 1 and stock or {}
                    if pass == 2 then for item, count in pairs(stock) do own[item] = count end end
                    -- like the material list: with several characters each with their own skill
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
        out.active = out[all] -- one guide for all professions: the same computation as above, not again
    else
        BT.costLog = BT.diagLog -- diagnostics: purchases of the active selection per material
        out.active = Run(BT.ActiveGuide)
        BT.costLog = nil
    end
    costCache = out
    return out
end
