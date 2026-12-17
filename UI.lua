-- BerufeTracker: window with the tabs Route, Materials and Characters.
local _, BT = ...
local L = BT.L

local WIDTH, ROW_HEIGHT, MATERIALS, ROUTE, CHARS, SETTINGS = 700, 22, 1, 2, 3, 4
local MIN_WIDTH, MIN_HEIGHT, CONTENT_TOP, CONTENT_BOTTOM = 700, 360, 84, 32
local SETTINGS_HEIGHT = 504 -- the Settings tab fits completely
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local tab, window = ROUTE, nil
local rows = {}
local INTERMEDIATES = "Zwischenprodukte (herstellen)"
-- Expanded professions per character, saved; without an entry: open = profession of the active character.
local expanded = setmetatable({}, {
    __index = function(_, key)
        local all = BT.db and BT.db.opt.expanded
        local mine = all and BT.me and all[BT.me]
        if mine then return mine[key] end
    end,
    __newindex = function(_, key, value)
        if not (BT.db and BT.me) then return end
        BT.db.opt.expanded = BT.db.opt.expanded or {}
        BT.db.opt.expanded[BT.me] = BT.db.opt.expanded[BT.me] or {}
        BT.db.opt.expanded[BT.me][key] = value
    end,
})

local function IsExpanded(profKey)
    if expanded[profKey] ~= nil then return expanded[profKey] end
    return BT.IsCurrentProf(profKey)
end

local MENU_PAD = 12 -- padding inside the game frame

local function ShowMenu(anchor, options, width, selected, onPick)
    local menu = window.filterMenu
    if menu:IsShown() and menu.anchor == anchor then
        menu:Hide()
        return
    end
    menu.anchor = anchor
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    menu:SetWidth(width)
    for index, option in ipairs(options) do
        local button = menu.buttons[index]
        if not button then
            button = CreateFrame("Button", nil, menu)
            button:SetHeight(20)
            button:SetPoint("TOPLEFT", MENU_PAD, -MENU_PAD - (index - 1) * 20)
            button:SetPoint("RIGHT", -MENU_PAD, 0)
            button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            -- every second row slightly offset, the selected one with a gold background
            button.stripe = button:CreateTexture(nil, "BACKGROUND")
            button.stripe:SetAllPoints()
            button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            button.label:SetPoint("LEFT", 4, 0)
            button.label:SetPoint("RIGHT", -4, 0)
            button.label:SetJustifyH("LEFT")
            button.label:SetWordWrap(false)
            menu.buttons[index] = button
        end
        button.label:SetText((option.value == selected and "|cffffd100" or "|cffffffff") .. option.text .. "|r")
        if option.value == selected then
            button.stripe:SetColorTexture(0.8, 0.65, 0.2, 0.25)
        else
            button.stripe:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.04 or 0)
        end
        button:SetScript("OnClick", function()
            menu:Hide()
            onPick(option.value)
            BT.Update()
        end)
        button:Show()
    end
    for index = #options + 1, #menu.buttons do menu.buttons[index]:Hide() end
    -- as wide as the longest entry so nothing wraps or overlaps
    local widest = width
    for index = 1, #options do
        local w = menu.buttons[index].label:GetStringWidth()
        if type(w) == "number" then widest = math.max(widest, math.ceil(w) + 16 + 2 * MENU_PAD) end
    end
    menu:SetWidth(math.min(widest, 760))
    menu:SetHeight(2 * MENU_PAD + #options * 20)
    menu:Show()
end

-- Button text stays inside the button: limited left/right, too long text is truncated with "...".
local function FitButtonText(button, font)
    local text = button:GetFontString()
    if not text then return end
    if font then text:SetFontObject(font) end
    text:ClearAllPoints()
    text:SetPoint("LEFT", 6, 0)
    text:SetPoint("RIGHT", -18, 0)
    text:SetWordWrap(false)
end

-- Dropdown button: always as bright as on hover (red, gold text), white text on hover
local function StyleDropdown(button, small)
    button:SetNormalFontObject(small and "GameFontNormalSmall" or "GameFontNormal")
    button:SetHighlightFontObject(small and "GameFontHighlightSmall" or "GameFontHighlight")
    button:SetDisabledFontObject(small and "GameFontDisableSmall" or "GameFontDisable")
    button:LockHighlight()
end

local function AddDropArrow(button)
    local arrow = button:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(18, 18)
    arrow:SetPoint("RIGHT", 0, 0)
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
end

local function OpenGuideMenu(button, prof)
    local options = {}
    local costs = BT.GuideCosts and BT.GuideCosts() or {}
    for _, guide in ipairs(BT.GuideList(prof)) do
        local last = guide.steps[#guide.steps].t
        local notes = {}
        if guide.lump then notes[#notes + 1] = L["Einkaufsliste"] end
        if last < 300 then notes[#notes + 1] = L["bis %d"]:format(last) end
        local cost = costs[guide.key] and costs[guide.key].prof[prof.key]
        if cost then
            notes[#notes + 1] = L["ca. %s"]:format(BT.Money(cost.cost))
        end
        options[#options + 1] = { value = guide.key,
            text = guide.title .. (#notes > 0 and ("  |cff999999" .. table.concat(notes, ", ") .. "|r") or "") }
    end
    ShowMenu(button, options, 340, BT.ActiveGuide(prof).key, function(key) BT.SetGuide(prof, key) end)
end

local function OpenAllGuidesMenu(button)
    local options = {}
    local costs = BT.GuideCosts and BT.GuideCosts() or {}
    for _, guide in ipairs(BT.ALL_GUIDES) do
        local cost, notes = costs[guide.key], {}
        -- Where does the guide end? Across all crafting professions that have it.
        local lowest, highest, lump = nil, nil, false
        for _, prof in ipairs(BT.PROFS) do
            if not prof.gather then
                for _, entry in ipairs(BT.GuideList(prof, true)) do
                    if entry.key == guide.key then
                        local last = entry.steps[#entry.steps].t
                        lowest, highest = math.min(lowest or last, last), math.max(highest or last, last)
                        lump = lump or entry.lump
                    end
                end
            end
        end
        if lump then notes[#notes + 1] = L["Einkaufsliste"] end
        if lowest and lowest < 300 then
            notes[#notes + 1] = (highest == lowest and L["bis %d"] or L["teils nur bis %d"]):format(lowest)
        end
        if cost then
            notes[#notes + 1] = L["ca. %s"]:format(BT.Money(cost.total))
        end
        options[#options + 1] = { value = guide.key, text = guide.title .. (#notes > 0 and ("  |cff999999" .. table.concat(notes, ", ") .. "|r") or "") }
    end
    local selected = not next(BT.db.opt.guide) and (BT.db.opt.guideAll or "metabot") or nil
    ShowMenu(button, options, 380, selected, BT.SetAllGuides)
end

-- Integer shares per profession that add up exactly to the demand.
local function ProfessionShares(res)
    local list, assigned = {}, 0
    for key, amount in pairs(res.byProf) do
        local whole = math.floor(amount + 0.000001)
        list[#list + 1] = { key = key, amount = whole, rest = amount - whole }
        assigned = assigned + whole
    end
    table.sort(list, function(a, b)
        if a.rest ~= b.rest then return a.rest > b.rest end
        return a.key < b.key
    end)
    for i = 1, math.min(#list, res.need - assigned) do list[i].amount = list[i].amount + 1 end
    table.sort(list, function(a, b)
        if a.amount ~= b.amount then return a.amount > b.amount end
        return a.key < b.key
    end)
    return list
end

local function ColorName(id, class)
    local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    return color and ("|c" .. color.colorStr .. id .. "|r") or id
end

local function Ago(ts)
    local sec = time() - ts
    if sec < 3600 then return L["vor %d Min"]:format(math.max(1, math.floor(sec / 60))) end
    if sec < 86400 then return L["vor %d Std"]:format(math.floor(sec / 3600)) end
    return L["vor %d Tagen"]:format(math.floor(sec / 86400))
end

local AddSourceLines -- further down, needs NpcLine
local AddNeedLines -- further down, same display as in the game's item tooltip

local function ItemTooltip(row)
    local key, res = row.entry.key, BT.result[row.entry.key]
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(BT.ItemName(key), 1, 1, 1)
    AddNeedLines(GameTooltip, key, true)
    GameTooltip:AddLine(" ")
    local price, source, stamp = BT.Price(key)
    if price then
        GameTooltip:AddDoubleLine(L["Preis je Stück"], BT.Money(price), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L["Quelle"], source .. (stamp and (", " .. Ago(stamp)) or ""), 1, 0.82, 0, 0.7, 0.7, 0.7)
        if res.missing > 0 then
            GameTooltip:AddDoubleLine(L["Kaufkosten"], BT.Money(price * res.missing), 1, 0.82, 0, 1, 1, 1)
        end
        if BT.RECIPES[key] and res.buy then
            GameTooltip:AddLine(L["Im AH günstiger als selbst herstellen"], 0.2, 0.8, 0.2)
        elseif BT.RECIPES[key] then
            GameTooltip:AddLine(L["Fertig kaufen, zählt nicht zur Summe"], 0.7, 0.7, 0.7)
        end
    else
        GameTooltip:AddLine(L["Noch kein Preis: im Auktionshaus scannen"], 0.7, 0.7, 0.7)
    end
    local recipe = BT.RECIPES[key]
    if recipe then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Noch %s× herstellen (ergibt je %s):"]:format(BT.Format(res.crafts), recipe.makes), 1, 0.82, 0)
        for reagent, amount in pairs(recipe.reag) do
            GameTooltip:AddLine("  " .. amount .. "× " .. BT.ItemName(reagent), 1, 1, 1)
        end
    end
    AddSourceLines(key)
    local owners = {}
    for id, count in pairs(BT.byChar[key] or {}) do owners[#owners + 1] = { id = id, count = count } end
    if #owners > 0 then
        table.sort(owners, function(a, b) return a.count > b.count end)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Verteilung:"], 1, 0.82, 0)
        for _, owner in ipairs(owners) do
            GameTooltip:AddDoubleLine(owner.id, BT.Format(owner.count), 1, 1, 1, 1, 1, 1)
        end
    end
    if BT.ITEMS[key] and BT.ITEMS[key].id then
        GameTooltip:AddLine(L["Umschalt+Klick: im Auktionshaus suchen bzw. in den Chat einfügen"], 0.4, 0.8, 1, true)
    end
    GameTooltip:Show()
end

-- Shift+click on a material like in the inventory: open chat line -> insert link, open auction house ->
-- name into the search box and search, otherwise like the game (HandleModifiedItemClick). Everything guarded.
function BT.ItemShiftClick(key)
    local item = BT.ITEMS[key]
    local id = item and item.id
    if not id then return false end
    local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name, link = pcall(getInfo, id)
    if not ok then name, link = nil, nil end
    name = name or BT.ItemName(key)
    link = link or ("item:" .. id)
    local chat = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if chat and ChatEdit_InsertLink then
        ChatEdit_InsertLink(link)
        return true
    end
    local ah = AuctionHouseFrame
    if ah and ah.IsShown and ah:IsShown() and ah.SearchBar then
        local bar = ah.SearchBar
        if bar.SearchBox and bar.SearchBox.SetText then
            bar.SearchBox:SetText(name)
            if bar.StartSearch then pcall(bar.StartSearch, bar) end
            return true
        end
    end
    if BrowseName and BrowseName.IsVisible and BrowseName:IsVisible() then -- old auction house
        BrowseName:SetText(name)
        if AuctionFrameBrowse_Search then pcall(AuctionFrameBrowse_Search) end
        return true
    end
    if HandleModifiedItemClick then pcall(HandleModifiedItemClick, link) end
    return true
end

local function StepTooltip(row)
    local step, prof = row.entry.step, row.entry.prof
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(BT.StepName(step), 1, 1, 1)
    local teachers = BT.UNKNOWN_SOURCE and BT.UNKNOWN_SOURCE[step.en] and BT.RecipeTeacherText and BT.RecipeTeacherText(step.en)
    if teachers then
        GameTooltip:AddLine(L["Gelehrt von: %s"]:format(teachers), 0.7, 0.7, 0.7, true)
    else
        GameTooltip:AddLine(({ R = L["Benötigt ein Rezept-Item"], T = L["Beim Lehrer"], A = L["Automatisch gelernt"] })[step.src] or " ", 0.7, 0.7, 0.7)
    end
    if step.src == "R" then
        local state, who = BT.RecipeStatus(step, prof)
        GameTooltip:AddLine(" ")
        if step.rc then GameTooltip:AddLine(BT.RecipeItemName(step.rc), 1, 0.82, 0) end
        if state == "known" then
            GameTooltip:AddLine(L["Gelernt: %s"]:format(who), 0.2, 0.8, 0.2)
        elseif state == "owned" then
            GameTooltip:AddLine(L["Rezept-Item bei: %s"]:format(who), 1, 0.8, 0.2)
        else
            GameTooltip:AddLine(L["Noch nicht gesammelt"], 1, 0.4, 0.4)
            GameTooltip:AddLine((step.rc and BT.RecipeWhere(step.rc)) or L["Fundort unbekannt"], 1, 1, 1, true)
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(step.lump and L["Menge für diesen Bereich:"] or L["Je Herstellung:"], 1, 0.82, 0)
    for _, reagent in ipairs(step.r) do
        GameTooltip:AddLine("  " .. reagent[2] .. "× " .. BT.ItemName(reagent[1]), 1, 1, 1)
    end
    if not step.lump then
        local total = BT.RemainingCrafts(step, step.f)
        GameTooltip:AddDoubleLine(L["Noch offen"], L["%s von %s"]:format(BT.Format(BT.StepRemaining(step, prof)), BT.Format(total)), 1, 0.82, 0, 1, 1, 1)
        -- only own recipe steps are computed by chance; other guides have already included their amounts
        if step.y then GameTooltip:AddLine(L["Voraussichtlich nach Chance auf einen Skillpunkt"], 0.7, 0.7, 0.7) end
    end
    if step.try then
        -- try with leftover stock: why it is worth it
        local try = step.try
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Versuch mit vorhandenem Material, das dein Weg sonst nicht braucht"], 0.4, 0.8, 1, true)
        GameTooltip:AddDoubleLine(L["Chance auf mindestens einen Skillpunkt mit %d×"]:format(step.c), L["ca. %d %%"]:format(math.floor(try.chance * 100 + 0.5)), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L["je Herstellung"], L["ca. %d %%"]:format(math.floor(try.perCraft * 100 + 0.5)), 0.7, 0.7, 0.7, 0.7, 0.7, 0.7)
        GameTooltip:AddDoubleLine(L["Material (Verkaufswert)"], BT.Money(math.floor(try.matValue + 0.5)), 1, 0.82, 0, 1, 1, 1)
        GameTooltip:AddDoubleLine(L["Ergebnis (Verkaufswert)"], BT.Money(math.floor(try.prodValue + 0.5)), 1, 0.82, 0, 1, 1, 1)
        if try.saved >= 1 then
            GameTooltip:AddDoubleLine(L["Erspart beim nächsten Schritt im Schnitt"], BT.Money(math.floor(try.saved + 0.5)), 1, 0.82, 0, 1, 1, 1)
        end
        GameTooltip:AddLine(L["Verkaufswert: Händlerpreis oder 95 % des AH-Preises, der höhere."], 0.7, 0.7, 0.7, true)
    elseif step.costMat then
        -- Guide "cheapest path": costs from the current skill
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(L["Materialkosten offen"], BT.Money(step.costMat) .. (step.estimated and (" " .. L["(geschätzt)"]) or ""), 1, 0.82, 0, 1, 1, 1)
        local how = ({ trainer = L["Lehrer"], ["trainer?"] = L["Lehrer, Preis unbekannt"], ah = L["Auktionshaus"], vendor = L["Händler"],
            known = L["schon gelernt oder im Besitz"], auto = L["Automatisch gelernt"], limited = L["nur begrenzt beim Händler, nicht im AH"],
            unavailable = L["nicht im AH gefunden"] })[step.learnHow] or ""
        GameTooltip:AddDoubleLine(L["Rezept"], (step.costLearn > 0 and (BT.Money(step.costLearn) .. ", ") or "") .. how, 1, 0.82, 0, 1, 1, 1)
        if step.fromGuide then GameTooltip:AddDoubleLine(L["Aus Guide"], step.fromGuide, 0.7, 0.7, 0.7, 0.7, 0.7, 0.7) end
        if step.seconds and step.seconds > 0 then
            GameTooltip:AddDoubleLine(L["Herstellzeit"], BT.Duration(step.seconds), 1, 0.82, 0, 1, 1, 1)
        end
        if step.y then
            GameTooltip:AddLine(L["Lernbar ab %d, gelb ab %d, grün ab %d, grau ab %d"]:format(step.l, step.y, math.floor((step.y + step.g) / 2), step.g), 0.7, 0.7, 0.7)
        end
    end
    local craftTpl = BT.CraftTemplateFor and BT.CraftTemplateFor(prof, step)
    if craftTpl and BT.CraftChanceLine then
        GameTooltip:AddLine(" ")
        BT.CraftChanceLine(GameTooltip, craftTpl, prof)
    end
    if craftTpl then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Klick: im Berufsfenster öffnen und Menge eintragen; fehlt das Rezept: Wegpunkt zum Händler bzw. Lehrer"], 0.4, 0.8, 1, true)
    end
    GameTooltip:Show()
end

local function NpcLine(entry)
    local place = BT.NpcPlace(entry)
    local npc = entry.npc
    local coords = npc.x and (" " .. string.format("%.1f, %.1f", npc.x, npc.y)) or ""
    local distance = entry.distance and (BT.Format(entry.distance) .. " m") or (entry.located and npc.m and L["anderer Kontinent"]) or nil
    return BT.NpcName(npc), place .. coords, distance
end

local function ZoneName(mapID)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    return info and info.name or L["Karte %d"]:format(mapID)
end

-- Vendors of a material, nearest first, own faction only.
local function ItemVendors(key)
    local source = BT.SOURCES and BT.SOURCES[key]
    if not source or not source.v then return {} end
    local npcs = {}
    for _, id in ipairs(source.v) do npcs[#npcs + 1] = BT.VENDORS[id] end
    return BT.NearestNpcs({ npcs = npcs })
end

-- Where to get the material: hint, nodes, loot, nearest vendors.
AddSourceLines = function(key)
    if BT.RECIPES[key] then return end -- Intermediate products: already listed under "craft"
    local source = BT.SOURCES and BT.SOURCES[key] or {}
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Bezug:"], 1, 0.82, 0)
    if source.h then GameTooltip:AddLine(source.ha and L[source.h]:format(source.ha) or L[source.h], 1, 1, 1, true) end
    for _, node in ipairs(source.o or {}) do
        local zones = {}
        for index, mapID in ipairs(node.z) do zones[index] = ZoneName(mapID) end
        GameTooltip:AddLine(BT.NodeName(node) .. ": " .. table.concat(zones, ", "), 0.8, 0.8, 0.8, true)
    end
    local drops = source.d
    if drops and drops.n then
        local names = {}
        for index, name in ipairs(drops.n) do names[index] = BT.MobName(drops.ids and drops.ids[index], name) end
        GameTooltip:AddLine(L["Beute von: %s"]:format(table.concat(names, ", ")), 0.8, 0.8, 0.8, true)
    elseif drops then
        GameTooltip:AddLine(L["Beute von %d Gegnern, meiste in:"]:format(drops.c), 0.8, 0.8, 0.8)
        for _, zone in ipairs(drops.z) do
            local level = zone.lo and (" (" .. L["Stufe %s"]:format(zone.lo .. (zone.hi and zone.hi ~= zone.lo and ("–" .. zone.hi) or "")) .. ")") or ""
            GameTooltip:AddLine("   " .. ZoneName(zone.m) .. level, 0.8, 0.8, 0.8)
        end
    end
    local vendors = ItemVendors(key)
    if #vendors > 0 then
        GameTooltip:AddLine((#vendors > 3 and L["Händler (die nächsten 3 von %d):"]:format(#vendors)) or L["Händler:"], 0.8, 0.8, 0.8)
        for index = 1, math.min(#vendors, 3) do
            local name, place, distance = NpcLine(vendors[index])
            GameTooltip:AddDoubleLine("   " .. name, distance or "", 1, 1, 1, 0.7, 0.7, 0.7)
            GameTooltip:AddLine("      " .. place, 0.7, 0.7, 0.7)
        end
        GameTooltip:AddLine(L["Klick: Wegpunkt zum nächsten Händler, erneut klicken: der nächste"], 0.4, 0.8, 1, true)
    end
    if not source.h and not source.o and not drops and #vendors == 0 then
        GameTooltip:AddLine(L["Keine Bezugsquelle bekannt"], 0.7, 0.7, 0.7)
    end
end

local function TrainerTooltip(row)
    local rank, list = row.entry.rank, row.entry.nearest
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(BT.RankLabel(rank), 1, 1, 1)
    GameTooltip:AddLine(rank.skill > 0 and L["Ab Skill %d und Charakterstufe %d"]:format(rank.skill, rank.level) or L["Ohne Voraussetzung"], 0.7, 0.7, 0.7)
    if rank.how then GameTooltip:AddLine(L[rank.how], 1, 0.82, 0) end
    GameTooltip:AddLine(" ")
    if #list == 0 then GameTooltip:AddLine(L["Kein Lehrer für deine Fraktion bekannt"], 1, 0.4, 0.4) end
    for index = 1, math.min(#list, 8) do
        local name, place, distance = NpcLine(list[index])
        GameTooltip:AddDoubleLine(name, distance or "", 1, 1, 1, 0.7, 0.7, 0.7)
        GameTooltip:AddLine("   " .. place, 0.7, 0.7, 0.7)
    end
    if list[1] then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["Klick: Wegpunkt zu %s, erneut klicken: der nächste"]:format(BT.NpcName(list[1].npc)), 0.4, 0.8, 1, true)
    end
    GameTooltip:Show()
end

local function CreateRow()
    local row = CreateFrame("Button", nil, window.content)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(20, 20)
    row.check:SetPoint("LEFT", 2, 0)
    row.check:SetScript("OnClick", function(self)
        row.entry.onToggle(self:GetChecked())
        BT.Update()
    end)

    -- colored background of a block (Characters tab: faction)
    row.tint = row:CreateTexture(nil, "BACKGROUND", nil, -8)
    row.tint:SetAllPoints()
    row.tint:Hide()
    -- faction banner/guild emblem on the right below the header row, above the following rows
    row.badgeFrame = CreateFrame("Frame", nil, row)
    row.badgeFrame:SetSize(30, 30)
    row.badgeFrame:SetFrameLevel(row:GetFrameLevel() + 5)
    row.badge = row.badgeFrame:CreateTexture(nil, "ARTWORK")
    row.badge:SetAllPoints()
    row.badgeFrame:Hide()

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(18, 18)
    row.icon:SetPoint("LEFT", 4, 0)

    row.guide = row:CreateTexture(nil, "BACKGROUND")
    row.guide:SetWidth(2)
    row.guide:SetPoint("TOPLEFT", 10, 0)
    row.guide:SetPoint("BOTTOMLEFT", 10, 0)
    row.guide:SetColorTexture(0.5, 0.42, 0.2, 0.8)

    row.line = row:CreateTexture(nil, "BACKGROUND")
    row.line:SetHeight(2)
    row.line:SetPoint("LEFT", 4, 0)
    row.line:SetPoint("RIGHT", -4, 0)
    row.line:SetColorTexture(0.8, 0.65, 0.2, 0.8)

    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetPoint("RIGHT", -4, 0)
    row.right:SetJustifyH("RIGHT")
    row.right:SetWordWrap(false)

    row.barBg = row:CreateTexture(nil, "BACKGROUND")
    row.barBg:SetSize(130, 12)
    row.barBg:SetPoint("RIGHT", -206, 0) -- room for five-digit gold with silver and copper
    row.barBg:SetColorTexture(0.15, 0.15, 0.15, 0.9)
    row.barFill = row:CreateTexture(nil, "BORDER")
    row.barFill:SetHeight(12)
    row.barFill:SetPoint("LEFT", row.barBg, "LEFT", 0, 0)

    row.count = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.count:SetPoint("CENTER", row.barBg, "CENTER", 0, 0)

    row.cost = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.cost:SetPoint("RIGHT", -80, 0) -- to the right of it "123x craft"
    row.cost:SetJustifyH("RIGHT")

    row.actionButton = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.actionButton:SetSize(112, 22)
    row.actionButton:SetPoint("LEFT", 2, 0)
    row.actionButton:SetScript("OnClick", function()
        row.entry.onAction()
        BT.RefreshUI()
    end)

    row.guideButton = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.guideButton:SetSize(128, 18)
    row.guideButton:SetPoint("RIGHT", -158, 0)
    StyleDropdown(row.guideButton, true)
    FitButtonText(row.guideButton)
    row.guideButton:SetScript("OnClick", function(self) row.entry.onGuide(self) end)
    AddDropArrow(row.guideButton)
    row.guideButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(L["Guide wechseln"], 1, 1, 1)
        if row.entry.guideFull then GameTooltip:AddLine(row.entry.guideFull, 1, 0.82, 0) end
        GameTooltip:AddLine(row.entry.guideUrl, 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    row.guideButton:SetScript("OnLeave", function() GameTooltip:Hide() end)

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)

    if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    row:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if self.entry.onRightClick then
                self.entry.onRightClick()
                BT.RefreshUI()
            end
            return
        end
        -- Trainers and materials: waypoint to the nearest trainer/vendor, each further click to the next one
        if self.entry.kind == "trainer" then
            BT.CycleWaypoint("trainer:" .. self.entry.note, self.entry.nearest, self.entry.note, L["Lehrer %d von %d"])
            BT.RefreshUI()
            return
        end
        if self.entry.kind == "item" and IsShiftKeyDown and IsShiftKeyDown() and BT.ItemShiftClick(self.entry.key) then
            return
        end
        if self.entry.kind == "step" and BT.CraftOrFindRecipe then
            local step, prof = self.entry.step, self.entry.prof
            if BT.CraftOrFindRecipe(prof, step, nil, BT.StepRemaining(step, prof)) then return end
        end
        if self.entry.kind == "item" and BT.RECIPES[self.entry.key] and BT.CraftOrFindRecipe and not IsControlKeyDown() then
            -- craftable intermediate product: profession window with the missing amount (Ctrl+click: vendor as before)
            local res = BT.result and BT.result[self.entry.key]
            local count = res and (res.crafts or res.missing) or 1
            if BT.CraftOrFindRecipe(nil, nil, self.entry.key, count) then return end
        end
        if self.entry.kind == "item" then
            local vendors = ItemVendors(self.entry.key)
            if #vendors > 0 then BT.CycleWaypoint("vendor:" .. self.entry.key, vendors, L["Händler für %s"]:format(BT.ItemName(self.entry.key)), L["Händler %d von %d"]) end
            return
        end
        if self.entry.onClick then
            self.entry.onClick()
            BT.RefreshUI()
        end
    end)
    row:SetScript("OnEnter", function(self)
        if self.entry.kind == "item" then ItemTooltip(self)
        elseif self.entry.kind == "step" then StepTooltip(self)
        elseif self.entry.kind == "trainer" then TrainerTooltip(self)
        elseif self.entry.tooltip then self.entry.tooltip(self) end
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return row
end

-- Indentation: children sit as far to the right of their parent entry as the parent sits relative to its heading
-- (section "[-]" at 6, profession "[-]" at 26 -> profession content at 46); the line is centered below "[-]".
local INDENT, PROF_X = 20, 26
local toggleWidth
local function ToggleCenter(row)
    if not toggleWidth then
        local w = row.text.GetStringWidth and select(2, pcall(function()
            local probe = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            probe:SetText("[-]")
            local width = probe:GetStringWidth()
            probe:Hide()
            return width
        end))
        toggleWidth = (type(w) == "number" and w > 4 and w < 40) and w or 12
    end
    return math.floor(toggleWidth / 2 + 0.5)
end

local function ConfigureRow(row, entry)
    row.entry = entry
    local isItem = entry.kind == "item"
    row.check:SetShown(entry.onToggle ~= nil)
    row.check:SetChecked(entry.checked)
    -- info rows only accept the mouse with their own click or tooltip (e.g. gathering zones)
    row:EnableMouse((entry.kind ~= "gap" and entry.kind ~= "divider" and entry.kind ~= "info" and entry.kind ~= "action")
        or (entry.kind == "info" and (entry.onClick ~= nil or entry.tooltip ~= nil)))
    row.actionButton:SetShown(entry.kind == "action")
    if entry.actionText then row.actionButton:SetText(entry.actionText) end
    -- vertical line: through everything that belongs to a profession, and from the profession's "[-]" downwards
    row.guide:SetShown(entry.child or entry.hasChildren or entry.kind == "step" or entry.kind == "trainer")
    row.line:SetShown(entry.kind == "divider")
    if entry.tint then row.tint:SetColorTexture(unpack(entry.tint)) end
    row.tint:SetShown(entry.tint ~= nil)
    if entry.badge then
        row.badge:SetTexture(entry.badge)
        row.badgeFrame:ClearAllPoints()
        row.badgeFrame:SetPoint("TOPRIGHT", row, "BOTTOMRIGHT", -8, -2)
    end
    row.badgeFrame:SetShown(entry.badge ~= nil)
    row.icon:SetShown(isItem)
    row.barBg:SetShown(isItem)
    row.barFill:SetShown(isItem)
    row.count:SetShown(isItem)
    row.cost:SetShown(isItem)
    row.guideButton:SetShown(entry.guideTitle ~= nil)
    if entry.guideTitle then row.guideButton:SetText(entry.guideTitle) end
    row.right:SetText(entry.right or "")
    local rightInset = isItem and -342 or ((entry.kind == "step" or entry.kind == "trainer") and -60) or (entry.kind == "info" and -(entry.padRight or 6)) or (entry.kind == "prof" and -292) or -190

    row.text:ClearAllPoints()
    local left = (isItem and 6 + INDENT + 22) or (entry.child and PROF_X + INDENT)
        or ((entry.onToggle or entry.kind == "prof" or entry.kind == "info" or entry.kind == "step" or entry.kind == "trainer") and PROF_X) or 6
    row.text:SetPoint("LEFT", left, 0)
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", 6 + INDENT, 0) -- materials indented below their category
    -- vertical line of the route centered below the profession's "[-]"
    local lineX = ((entry.child or entry.hasChildren) and PROF_X or 6) + ToggleCenter(row) - 1
    row.guide:ClearAllPoints()
    row.guide:SetPoint("TOPLEFT", lineX, entry.hasChildren and -((entry.height or ROW_HEIGHT) / 2 + 7) or 0)
    row.guide:SetPoint("BOTTOMLEFT", lineX, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", rightInset, 0)
    row.text:SetFontObject((entry.kind == "head") and "GameFontNormal" or (entry.kind == "info" and "GameFontHighlightSmall") or "GameFontHighlight")
    row.text:SetText(entry.text or "")

    if isItem then
        local res = BT.result[entry.key]
        local item = BT.ITEMS[entry.key]
        local fallback = item.id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item.id)
        row.icon:SetTexture(item.icon and ("Interface\\Icons\\" .. item.icon) or fallback or QUESTION)
        local done = res.missing == 0
        local share = res.need > 0 and math.min(1, res.have / res.need) or 1
        row.barFill:SetWidth(math.max(1, 130 * share))
        row.barFill:SetColorTexture(done and 0.2 or 0.75, done and 0.7 or 0.55, 0.15, 0.9)
        row.count:SetText(BT.Format(res.have) .. " / " .. BT.Format(res.need))
        local price = BT.Price(entry.key)
        if price and res.missing > 0 then
            local money = BT.Money(price * res.missing)
            row.cost:SetText(BT.RECIPES[entry.key] and ("|cff777777" .. money .. "|r") or ("|cffffd100" .. money .. "|r"))
        else
            row.cost:SetText("")
        end
    end
end

local function MaterialTitles()
    local titles = { INTERMEDIATES }
    for _, title in ipairs(BT.CATS) do titles[#titles + 1] = title end
    return titles
end

local function AnyOpen()
    if tab == MATERIALS then
        for _, title in ipairs(MaterialTitles()) do
            if not BT.db.opt.matCollapsed[title] then return true end
        end
        return false
    end
    for _, prof in ipairs(BT.PROFS) do
        if IsExpanded(prof.key) then return true end
    end
    return false
end

local function ToggleAll()
    local anyOpen = AnyOpen()
    if tab == MATERIALS then
        for _, title in ipairs(MaterialTitles()) do BT.db.opt.matCollapsed[title] = anyOpen or nil end
    else
        for _, prof in ipairs(BT.PROFS) do expanded[prof.key] = not anyOpen end
    end
end

local function AddCollapseAll(list)
    local anyOpen = AnyOpen()
    list[#list + 1] = { kind = "action", height = 28, onAction = ToggleAll,
        actionText = anyOpen and L["Alle einklappen"] or L["Alle ausklappen"] }
end

local function MatchesSearch(key, item, search)
    return search == "" or item.de:lower():find(search, 1, true) or item.en:lower():find(search, 1, true)
        or BT.ItemName(key):lower():find(search, 1, true)
end

local function AddItems(list, category, title, onlyMissing, search)
    local keys = {}
    for key, item in pairs(BT.ITEMS) do
        local res = BT.result[key]
        if item.cat == category and res.need > 0 and (not onlyMissing or res.missing > 0) and MatchesSearch(key, item, search) then
            keys[#keys + 1] = key
        end
    end
    if #keys == 0 then return end
    local collapsed = BT.db.opt.matCollapsed
    local open = search ~= "" or not collapsed[title]
    local names = {}
    for _, key in ipairs(keys) do names[key] = BT.ItemName(key) end
    table.sort(keys, function(a, b) return BT.Before(names[a], names[b]) end)
    local openItems = 0
    for _, key in ipairs(keys) do
        if BT.result[key].missing > 0 then openItems = openItems + 1 end
    end
    list[#list + 1] = {
        kind = "head",
        text = (open and "|cff999999[-]|r " or "|cff999999[+]|r ") .. L[title],
        right = openItems > 0 and L["%d offen"]:format(openItems) or ("|cff33cc33" .. L["fertig"] .. "|r"),
        onClick = function() collapsed[title] = (not collapsed[title]) or nil end,
    }
    if not open then return end
    for _, key in ipairs(keys) do
        local res = BT.result[key]
        local right
        if res.missing == 0 then
            right = "|cff33cc33" .. L["fertig"] .. "|r"
        elseif BT.RECIPES[key] then
            right = "|cffffcc33" .. L["%s× bauen"]:format(BT.Format(res.crafts)) .. "|r"
        else
            right = "|cffff6666-" .. BT.Format(res.missing) .. "|r"
        end
        list[#list + 1] = { kind = "item", key = key, text = names[key], right = right }
    end
end

local function BuildMaterials(list)
    local search = (window.search:GetText() or ""):lower()
    local onlyMissing = BT.db.opt.onlyMissing
    AddCollapseAll(list)
    -- categories alphabetically, intermediate products are sorted in as well
    local categories = { { index = 0, title = INTERMEDIATES } }
    for index, title in ipairs(BT.CATS) do categories[#categories + 1] = { index = index, title = title } end
    table.sort(categories, function(a, b) return BT.Before(L[a.title], L[b.title]) end)
    for _, category in ipairs(categories) do AddItems(list, category.index, category.title, onlyMissing, search) end
end

local function RecipeTag(step, profKey)
    local excluded = BT.CRAFT_EXCLUDE and BT.CRAFT_EXCLUDE[step.en]
    if excluded == "cooldown" then return "  |cffff9933[" .. L["lange Abklingzeit"] .. "]|r" end
    if excluded == "quest" then return "  |cffff9933[" .. L["nur über Quest"] .. "]|r" end
    if step.src == "U" or (BT.UNKNOWN_SOURCE and BT.UNKNOWN_SOURCE[step.en]) then
        if BT.RecipeStatus(step, profKey) == "known" then return "  |cff33cc33[" .. L["gelernt"] .. "]|r" end
        if BT.RecipeTeacherText and BT.RecipeTeacherText(step.en) then return "  |cffff6666[" .. L["Rezept fehlt"] .. "]|r" end
        return "  |cffff9933[" .. L["Quelle unbekannt"] .. "]|r"
    end
    if step.src ~= "R" then return "" end
    local state, who = BT.RecipeStatus(step, profKey)
    if state == "known" then return "  |cff33cc33[" .. L["gelernt"] .. "]|r" end
    if state == "owned" then return "  |cffffcc33[" .. L["im Besitz: %s"]:format(who) .. "]|r" end
    return "  |cffff6666[" .. L["Rezept fehlt"] .. "]|r"
end

local function RecipeCounts(prof)
    local total, found = 0, 0
    for _, step in ipairs(BT.GuideSteps(prof)) do
        if step.src == "R" and BT.StepRemaining(step, prof.key) > 0 then
            total = total + 1
            if BT.RecipeStatus(step, prof.key) ~= "missing" then found = found + 1 end
        end
    end
    return total, found
end

local function TrainerEntry(prof, rank, current)
    local nearest = BT.NearestNpcs(rank)
    local learned = BT.RankLearned(prof.key, rank)
    local head = "> " .. BT.RankLabel(rank)
    local how = rank.how and (L[rank.how] .. ": ") or ""
    local text
    if learned and not current then
        -- completed: still name the trainer, the whole row gray
        local target = L["kein Lehrer für deine Fraktion"]
        if nearest[1] then
            local name, place, distance = NpcLine(nearest[1])
            target = name .. ", " .. place .. (distance and (" (" .. distance .. ")") or "")
        end
        text = "|cff777777" .. head .. "  " .. how .. target .. "|r"
    else
        local target = "|cffff6666" .. L["kein Lehrer für deine Fraktion"] .. "|r"
        if nearest[1] then
            local name, place, distance = NpcLine(nearest[1])
            target = "|cffffffff" .. name .. "|r, " .. place .. (distance and (" |cff999999(" .. distance .. ")|r") or "")
        end
        text = "|cff66ccff" .. head .. "|r  " .. how .. target
    end
    local right = learned and ("|cff33cc33" .. L["gelernt"] .. "|r")
        or (BT.RankDue(prof.key, rank) and ("|cffffcc33" .. L["fällig"] .. "|r")) or L["ab %d"]:format(rank.skill)
    local note = BT.ProfTitle(prof) .. ": " .. BT.RankLabel(rank) .. " " .. (rank.how and ("- " .. L[rank.how]) or L["lernen"])
    return { kind = "trainer", rank = rank, nearest = nearest, text = text, right = right, learned = learned, note = note }
end

-- Gathering zone in the route: name, skill range, node points or mob levels, distance; click shows it on the map
local function GatherZoneEntry(prof, zone, skill)
    local key = prof.key
    local sel = BT.db.opt.gatherMap
    local active = sel and sel.prof == key and sel.m == zone.m
    local detail
    if key == "fishing" then
        local base = zone.kinds[1].req
        detail = L["Skill %d-%d"]:format(math.max(1, base), math.max(1, base + 95))
        if zone.value < 0.95 then detail = detail .. ", " .. L["jetzt %d %%"]:format(math.floor(zone.value * 100 + 0.5)) end
    elseif key == "skinning" then
        local lo, hi
        for _, kind in ipairs(zone.kinds) do
            if BT.GatherSkillChance(skill, kind.req) > 0 then
                lo = math.min(lo or kind.lo, kind.lo)
                hi = math.max(hi or kind.hi, kind.hi)
            end
        end
        detail = L["Skill %d-%d"]:format(zone.lo, zone.hi) .. ", " .. L["Gegner Stufe %d-%d"]:format(lo or 1, hi or 1)
    else
        detail = L["Skill %d-%d"]:format(zone.lo, zone.hi) .. ", " .. L["%d Fundpunkte"]:format(zone.count)
    end
    local distance = zone.distance and (BT.Format(zone.distance) .. " m") or nil
    local text = BT.SKILL_COLOR[BT.ZoneColor(key, zone.m, skill)] .. "> " .. BT.MapName(zone.m) .. "|r  " .. detail .. (distance and (" |cff999999(" .. distance .. ")|r") or "")
        .. (active and ("  |cff33cc33" .. L["auf der Karte"] .. "|r") or "")
    local function Tooltip(row)
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:AddLine(BT.MapName(zone.m), 1, 1, 1)
        if key == "fishing" then
            GameTooltip:AddLine(L["Ab Skill %d fängt man hier etwas, ab %d jedes Mal (Classic-Werte)."]:format(math.max(1, zone.kinds[1].req), math.max(1, zone.kinds[1].req + 95)), 0.8, 0.8, 0.8, true)
        else
            GameTooltip:AddLine(L["Gut zum Leveln von Skill %d bis %d."]:format(zone.lo, zone.hi), 0.8, 0.8, 0.8, true)
            -- per beast/node: name (level) in the skill color, on the right chance of a skill point and count
            GameTooltip:AddLine(L["Rechts: Chance auf einen Skillpunkt, Anzahl auf der Karte"], 0.6, 0.6, 0.6, true)
            GameTooltip:AddLine(" ")
            local lines = {}
            for _, kind in ipairs(zone.kinds) do
                local chance = BT.GatherSkillChance(skill, kind.req)
                local name
                if kind.node then name = BT.NodeName({ n = kind.node.n, id = kind.node.ids[1] })
                elseif kind.npc then
                    local info = BT.MOB_INFO and BT.MOB_INFO[kind.npc]
                    name = BT.MobName(kind.npc, info and info.de or ("#" .. kind.npc)) .. ", " .. L["Stufe %s"]:format(kind.lo .. (kind.hi ~= kind.lo and ("-" .. kind.hi) or ""))
                end
                lines[#lines + 1] = { name = name or "?", req = kind.req, count = kind.count, chance = chance, color = BT.GatherKindColor(key, kind, skill) }
            end
            table.sort(lines, function(a, b) if a.chance ~= b.chance then return a.chance > b.chance end return a.req < b.req end)
            local unit = key == "skinning" and L["%d Tiere"] or L["%d Vorkommen"]
            for i, r in ipairs(lines) do
                if i > 12 then break end
                local right
                if r.color == "red" then right = L["erst ab Skill %d"]:format(r.req)
                elseif r.color == "gray" then right = L["bringt nichts mehr"]
                else right = L["%d %% Chance"]:format(math.floor(r.chance * 100 + 0.5)) .. " · " .. unit:format(math.floor(r.count + 0.5)) end
                GameTooltip:AddDoubleLine(BT.SKILL_COLOR[r.color] .. r.name .. "|r", right, 1, 1, 1, 0.9, 0.9, 0.9)
            end
            GameTooltip:AddLine(" ")
        end
        if key == "fishing" then
            GameTooltip:AddLine(L["Klick: Karte öffnen"], 0.2, 1, 0.2, true)
        else
            GameTooltip:AddLine(L["Klick: Karte öffnen mit Fundpunkten und Rundweg (auch auf der Minimap)"], 0.2, 1, 0.2, true)
        end
        if BT.db.opt.gatherProfs or BT.db.opt.gatherMap then
            GameTooltip:AddLine(L["Rechtsklick: Fundpunkte und Rundwege ein-/ausblenden"], 0.2, 1, 0.2, true)
        end
        GameTooltip:Show()
    end
    return { kind = "info", height = 16, text = text, tooltip = Tooltip,
        onClick = function() BT.ShowGatherZone(key, zone, skill) end,
        onRightClick = function() BT.ToggleGatherDisplay() end } -- right click: display on/off, selection is kept
end

local function AddProfession(list, prof, onlyMissing, trainerOnly)
    if trainerOnly then
        -- not learned yet: only say where to learn it
        list[#list + 1] = { kind = "prof", text = "|cffffd100" .. BT.ProfTitle(prof) .. "|r  |cff999999" .. L["noch nicht gelernt"] .. "|r", right = "" }
        local first = BT.TRAINERS[prof.key] and BT.TRAINERS[prof.key][1]
        if first then list[#list + 1] = TrainerEntry(prof, first, false) end
        return
    end
    local skill, who = BT.Skill(prof.key)
    local off = BT.db.opt.off[prof.key]
    local key = prof.key
    local open = IsExpanded(key)
    local total, found = RecipeCounts(prof)
    local guide = BT.ActiveGuide(prof)
    local guides = BT.GuideList(prof)
    local right = off and ("|cff999999" .. L["aus"] .. "|r") or (guide.lump and L["Einkaufsliste"] or L["%s offen"]:format(BT.Format(prof.remaining)))
    if not off and total > 0 then right = right .. "  |cffffcc33" .. L["Rezepte %d/%d"]:format(found, total) .. "|r" end
    list[#list + 1] = {
        kind = "prof",
        text = (open and "|cff999999[-]|r " or "|cff999999[+]|r ") .. "|cffffd100" .. BT.ProfTitle(prof) .. "|r  " .. L["Skill %d/300"]:format(skill) .. (who == "manuell" and ("  |cff999999(" .. L["manuell"] .. ")|r") or ""),
        right = right,
        checked = not off,
        onToggle = function(on) BT.db.opt.off[key] = (not on) or nil end,
        onClick = function() expanded[key] = not open end,
        guideTitle = #guides > 1 and guide.title or nil,
        guideFull = guide.title,
        guideUrl = guide.url,
        onGuide = function(button) OpenGuideMenu(button, prof) end,
    }
    local learned = {}
    for _, entry in ipairs(BT.ProfChars(key)) do
        local label = entry.id:match("^%S+") .. " (" .. entry.rank .. ")"
        learned[#learned + 1] = entry.id == BT.me and ("|cffffd100" .. label .. "|r") or label
    end
    if #learned > 0 then
        list[#list + 1] = { kind = "info", height = 16, text = "|cff999999" .. L["Gelernt:"] .. "|r " .. table.concat(learned, ", ") }
    end
    if not open or off then return end
    list.detailFrom = #list + 1
 local activeSteps = guide.steps
    if guide.lump then
        list[#list + 1] = { kind = "info", height = 16, text = "|cff999999" .. L["Nur Einkaufsliste, keine einzelnen Rezepte"] .. "|r" }
    end
    -- Crafting time and costs from now on for each guide (other guides with their own numbers, display only)
    local plan = guide.cheapest and guide.plan
    local seconds = BT.GuideSeconds and BT.GuideSeconds(guide, prof)
    if seconds and seconds > 0 then
        list[#list + 1] = { kind = "info", height = 16, text = "|cff999999" .. L["Herstellzeit ab jetzt ca. %s"]:format(BT.Duration(seconds)) .. "|r" }
    end
    local cost = plan and plan.total
    if not cost and BT.GuideCosts then
        local entry = BT.GuideCosts()[guide.key]
        cost = entry and entry.prof[prof.key] and entry.prof[prof.key].cost
    end
    if cost and (cost > 0 or (seconds or 0) > 0) then -- finished professions without a row
        list[#list + 1] = { kind = "info", height = 16, text = "|cff999999" .. L["Kosten ab jetzt ca. %s (vorhandene Materialien gratis)"]:format(BT.Money(cost)) .. "|r" }
    end
    if plan and plan.estimated then
        list[#list + 1] = { kind = "info", height = 16, text = "|cff999999" .. L["Teils geschätzt: im Auktionshaus Preise scannen"] .. "|r" }
    end
    if not prof.gather and activeSteps[#activeSteps].t < 300 then
        list[#list + 1] = { kind = "info", height = 16, text = "|cffff9933" .. L["Guide endet bei Skill %d"]:format(activeSteps[#activeSteps].t) .. "|r" }
    end
    if prof.gather then
        list[#list + 1] = { kind = "info", height = 16, text = "|cff999999" .. L["Ab Skill %d nur noch durchs Sammeln, ohne Materialbedarf"]:format(prof.steps[#prof.steps].t) .. "|r" }
        -- the best gathering zones for the current skill (Gather.lua)
        local gatherSkill = math.max(1, BT.Skill(prof.key) or 1)
        local zones = BT.GatherZones and BT.GatherZones(prof.key, gatherSkill, 4) or {}
        if #zones > 0 then
            list[#list + 1] = { kind = "info", height = 16, text = "|cff999999" .. L["Sammelgebiete für Skill %d (nach Dichte und Nähe; Klick zeigt Wegpunkt und Fundpunkte auf der Karte):"]:format(gatherSkill) .. "|r" }
            for _, zone in ipairs(zones) do list[#list + 1] = GatherZoneEntry(prof, zone, gatherSkill) end
        end
    end
    local ranks = BT.TRAINERS[prof.key]
    -- current rank = highest learned; stays visible with "Nur Offenes" too
    local currentRank
    for index, rank in ipairs(ranks or {}) do
        if BT.RankLearned(prof.key, rank) then currentRank = index end
    end
    local nextRank = 1
    local function AddRanksBefore(limit)
        -- a rank appears before the first step that goes beyond its lower limit (Apprentice at the very top)
        local function Bound(rank) return (rank.from or 1) <= 1 and 0 or rank.from end
        while ranks and ranks[nextRank] and (not limit or limit > Bound(ranks[nextRank])) do
            local entry = TrainerEntry(prof, ranks[nextRank], nextRank == currentRank)
            if not onlyMissing or not entry.learned or nextRank == currentRank then list[#list + 1] = entry end
            nextRank = nextRank + 1
        end
    end
    for _, step in ipairs(activeSteps) do
        AddRanksBefore(step.t)
        local remaining = BT.StepRemaining(step, prof.key)
        if not onlyMissing or remaining > 0 then
            local range = (step.try and tostring(step.f) or (step.f .. "-" .. step.t)) .. "  " .. BT.StepName(step)
            local tag = step.try and (" |cff66ccff[" .. L["Versuch mit Vorrat"] .. "]|r") or RecipeTag(step, prof.key)
            local text = remaining == 0 and ("|cff777777" .. range .. "|r") or (range .. tag)
            list[#list + 1] = { kind = "step", prof = prof.key, step = step, text = text,
                right = remaining == 0 and ("|cff33cc33" .. L["fertig"] .. "|r") or (step.lump and L["offen"] or (remaining .. "×")) }
        end
    end
    AddRanksBefore(nil)
end

local function AddGroup(list, profs, onlyMissing, trainerOnly)
    for index, prof in ipairs(profs) do
        if index > 1 then list[#list + 1] = { kind = "gap", height = 10 } end
        list.detailFrom = nil
        local head = #list + 1
        AddProfession(list, prof, onlyMissing, trainerOnly)
        -- everything below the profession row belongs to the profession and is indented
        for row = head + 1, #list do list[row].child = true end
        if #list > head then list[head].hasChildren = true end -- line starts below the profession's "[-]"
        -- mark expanded rows: they do not count towards the window's minimum height
        if list.detailFrom then
            for row = list.detailFrom, #list do list[row].detail = true end
        end
    end
end

-- Collapses or expands all professions of a section together.
local function SectionHead(title, profs)
    local anyOpen = false
    for _, prof in ipairs(profs) do
        anyOpen = anyOpen or IsExpanded(prof.key)
    end
    return {
        kind = "head",
        text = (anyOpen and "|cff999999[-]|r " or "|cff999999[+]|r ") .. L[title],
        onClick = function()
            for _, prof in ipairs(profs) do expanded[prof.key] = not anyOpen end
        end,
    }
end

local SECONDARY = { ["first-aid"] = true, cooking = true, fishing = true } -- secondary professions

local function BuildRoute(list)
    local onlyMissing = BT.db.opt.onlyMissing
    AddCollapseAll(list)
    local current, others, gathering, learnable = {}, {}, {}, {}
    local focus = BT.FocusChar()
    local filter = BT.MatFilter()
    -- character selected: its primary professions count (two are possible)
    local mains = 0
    if focus then
        for _, prof in ipairs(BT.PROFS) do
            if not SECONDARY[prof.key] and BT.IsCurrentProf(prof.key) then mains = mains + 1 end
        end
    end
    for _, prof in ipairs(BT.PROFS) do
        local group
        if focus then
            -- only this character's professions; unlearned secondary professions and (with fewer than two primary professions)
            -- unlearned primary professions only with the first trainer
            if BT.IsCurrentProf(prof.key) then group = current
            elseif SECONDARY[prof.key] or mains < 2 then group = learnable end
        elseif filter == "once" or BT.LearnedByAnyone(prof.key) then
            -- the character's learned professions on top, gathering professions too (they are primary professions)
            group = (BT.IsCurrentProf(prof.key) and current) or (prof.gather and gathering) or others
        end
        -- "Nur Offenes": hide finished professions (skill 300) completely (not yet learned ones stay)
        if group and group ~= learnable and onlyMissing and (BT.Skill(prof.key) or 0) >= 300 then group = nil end
        if group then group[#group + 1] = prof end
    end
    -- This character: primary professions first, then First Aid and Cooking, Fishing last (otherwise alphabetical)
    local RANK = { ["first-aid"] = 1, cooking = 1, fishing = 2 }
    local order = {}
    for index, prof in ipairs(BT.PROFS) do order[prof.key] = index end
    local function ByKind(a, b)
        local ra, rb = RANK[a.key] or 0, RANK[b.key] or 0
        if ra ~= rb then return ra < rb end
        return order[a.key] < order[b.key]
    end
    table.sort(current, ByKind)
    table.sort(learnable, ByKind)
    if #current > 0 then
        list[#list + 1] = SectionHead(focus and focus ~= BT.me and L["Charakter: %s"]:format(focus) or "Dieser Charakter", current)
        AddGroup(list, current, onlyMissing)
        list.firstSectionEnd = #list -- the window must be at least this tall
        list[#list + 1] = { kind = "gap", height = 12 }
        list[#list + 1] = { kind = "divider", height = 6 }
        list[#list + 1] = { kind = "gap", height = 12 }
    end
    local groups = { { "Weitere Berufe", others }, { "Sammelberufe", gathering }, { "Noch nicht gelernt", learnable, true } }
    local first = true
    for _, entry in ipairs(groups) do
        if #entry[2] > 0 then
            if not first then
                list[#list + 1] = { kind = "gap", height = 12 }
                list[#list + 1] = { kind = "divider", height = 6 }
                list[#list + 1] = { kind = "gap", height = 12 }
            end
            first = false
            list[#list + 1] = SectionHead(entry[1], entry[2])
            AddGroup(list, entry[2], onlyMissing, entry[3])
        end
    end
end

local function SectionState(id, section)
    local _, source, ts = BT.Source(id, section)
    if source == "own" then return "|cff33cc33" .. Ago(ts) .. "|r" end
    if source == "bagnon" then return "|cffcccc66Bagnon|r" end
    return "|cff999999-|r"
end

-- Materials of a character: pieces, distinct, of which needed for the route, value (only with price)
local function CharStock(id)
    local count, kinds, needed, value, seen = 0, 0, 0, 0, {}
    local result = BT.result or {}
    for _, section in ipairs({ "bags", "bank", "mail" }) do
        for key, n in pairs(BT.Source(id, section) or {}) do
            if type(n) == "number" and n > 0 then
                count = count + n
                if not seen[key] then seen[key], kinds = true, kinds + 1 end
                local res = result[key]
                if res and (res.need or 0) > 0 then needed = needed + n end
                local price = BT.Price and BT.Price(key)
                if price then value = value + price * n end
            end
        end
    end
    return count, kinds, needed, value
end

local function CharProfessions(id)
    local rec = BT.db.chars[id]
    local skills = rec and rec.skills
    if type(skills) ~= "table" or not next(skills) then return nil end
    local parts = {}
    for _, prof in ipairs(BT.PROFS) do
        local rank = skills[prof.key]
        if rank then parts[#parts + 1] = BT.ProfTitle(prof) .. " |cffffffff" .. rank .. "|r" end
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

-- color and banner per faction (guild bank: guild emblem)
local FACTION_STYLE = {
    Alliance = { tint = { 0.15, 0.3, 0.75, 0.16 }, banner = "Interface\\Icons\\INV_BannerPVP_02", color = "|cff4f8fff" },
    Horde = { tint = { 0.75, 0.12, 0.1, 0.16 }, banner = "Interface\\Icons\\INV_BannerPVP_01", color = "|cffff4f4f" },
}
local NEUTRAL_TINT = { 0.5, 0.5, 0.5, 0.08 }
local GUILD_ICON = "Interface\\Icons\\INV_Shirt_GuildTabard_01"

local function BuildChars(list)
    local ids, mineCount = BT.CharOrder()
    local chars, banks, money = 0, 0, 0
    for _, id in ipairs(ids) do
        if BT.IsGuild(id) then banks = banks + 1 else chars = chars + 1 end
        if not BT.IsGuild(id) and BT.SameFaction(id) then money = money + (BT.CharInfo(id).money or 0) end
    end
    list[#list + 1] = { kind = "info", height = 18, text = "|cff999999" .. L["%d Charaktere, %d Gildenbanken"]:format(chars, banks)
        .. "  ·  " .. L["Gold (eigene Fraktion):"] .. "|r " .. BT.Money(money) }
    list[#list + 1] = { kind = "gap", height = 6 }
    list[#list + 1] = { kind = "head", text = L["Name  (Taschen / Bank / Post)"] }
    for index, id in ipairs(ids) do
        local info = BT.CharInfo(id)
        local guildBank = BT.IsGuild(id)
        local ignored = BT.IsIgnored(id)
        local faction = guildBank and BT.BankFaction(id) or BT.CharFaction(id)
        local style = FACTION_STYLE[faction]
        local tint = style and style.tint or NEUTRAL_TINT
        -- heading above the own faction
        if index == 1 and mineCount and mineCount > 0 then
            local own = UnitFactionGroup and UnitFactionGroup("player")
            local ownStyle = FACTION_STYLE[own]
            if ownStyle then
                local name = (own == "Alliance" and FACTION_ALLIANCE) or (own == "Horde" and FACTION_HORDE) or own
                list[#list + 1] = { kind = "info", height = 18, text = ownStyle.color .. name .. "|r  |cff999999" .. L["zählt mit"] .. "|r" }
            end
        end
        if index > 1 then list[#list + 1] = { kind = "gap", height = 6 } end
        -- heading before the other faction
        if mineCount and index == mineCount + 1 then
            local name = (faction == "Alliance" and FACTION_ALLIANCE) or (faction == "Horde" and FACTION_HORDE) or faction or ""
            list[#list + 1] = { kind = "divider", height = 10 }
            list[#list + 1] = { kind = "info", height = 18, text = (style and style.color or "|cffcccccc") .. name .. "|r  |cff999999" .. L["andere Fraktion, zählt nicht mit"] .. "|r" }
        end
        list[#list + 1] = {
            kind = "char",
            tint = tint,
            badge = guildBank and GUILD_ICON or (style and style.banner) or nil,
            text = ColorName(id, info.class) .. (id == BT.me and ("  |cffffd100(" .. L["aktiv"] .. ")|r") or "") .. (guildBank and ("  |cff999999(" .. L["Gildenbank"] .. ")|r") or ""),
            right = SectionState(id, "bags") .. " / " .. SectionState(id, "bank") .. " / " .. SectionState(id, "mail"),
            checked = not ignored,
            onToggle = function(on) BT.db.opt.ignored[id] = not on end,
        }
        -- row 1: level, guild, gold (guild bank: which characters are in the guild)
        local parts = {}
        if guildBank then
            local members = {}
            for _, other in ipairs(ids) do
                if not BT.IsGuild(other) and BT.CharInfo(other).guild == id:sub(1, -2) then members[#members + 1] = other:match("^%S+") end
            end
            parts[#parts + 1] = #members > 0 and (L["Gilde von:"] .. " " .. table.concat(members, ", ")) or L["kein eigener Charakter in dieser Gilde bekannt"]
        else
            if info.level then parts[#parts + 1] = L["Stufe %d"]:format(info.level) end
            if info.guild then parts[#parts + 1] = L["Gilde:"] .. " <" .. info.guild .. ">" end
            if info.money then parts[#parts + 1] = L["Gold:"] .. " " .. BT.Money(info.money) end
        end
        -- other faction is already stated in the heading
        if not (mineCount and index > mineCount) and ignored then parts[#parts + 1] = "|cffff9933" .. L["zählt nicht mit"] .. "|r" end
        if #parts > 0 then list[#list + 1] = { kind = "info", height = 16, tint = tint, padRight = 44, text = "|cff999999" .. table.concat(parts, "  ·  ") .. "|r" } end
        -- row 2: professions with skill
        if not guildBank then
            local profs = CharProfessions(id)
            list[#list + 1] = { kind = "info", height = 16, tint = tint, padRight = 44, text = profs and ("|cff999999" .. L["Berufe:"] .. "|r " .. profs)
                or ("|cff999999" .. L["Berufe unbekannt – einmal mit diesem Charakter einloggen"] .. "|r") }
        end
        -- row 3: materials
        local count, kinds, needed, value = CharStock(id)
        local text = count > 0 and L["Materialien: %s Stück (%d verschiedene), davon %s gebraucht"]:format(BT.Format(count), kinds, BT.Format(needed))
            or L["Materialien: keine"]
        if value > 0 then text = text .. ", " .. L["Wert ca. %s"]:format(BT.Money(value)) end
        list[#list + 1] = { kind = "info", height = 16, tint = tint, padRight = 44, text = "|cff999999" .. text .. "|r" }
    end
    list[#list + 1] = { kind = "gap", height = 12 }
    list[#list + 1] = { kind = "divider", height = 6 }
    list[#list + 1] = { kind = "info", height = 16, text = "|cff999999" .. L["Grün: eigener Scan (Taschen beim Einloggen, Bank und Post beim Öffnen)."]
        .. (next(BT.imported or {}) and (" " .. L["Gelb: aus Bagnon."]) or "") .. " " .. L["Haken: Bestand zählt mit."] .. "|r" }
end

local function FilterLabel()
    local filter = BT.db.opt.matFilter
    if filter == "me" then return L["Aktueller Charakter"] .. (BT.me and (": " .. BT.me:match("^%S+")) or "") end
    if filter == "learned" then return L["Gelernte Berufe (bester Charakter)"] end
    if filter == "once" then return L["Alle Berufe (auch ungelernte)"] end
    return filter or L["Alle Charaktere (gelernte Berufe)"]
end

BT.FilterLabel = function() return FilterLabel() end

local function OpenFilterMenu(button)
    local options = {
        { text = L["Aktueller Charakter"] .. "  |cff999999" .. L["immer der eingeloggte Charakter"] .. "|r", value = "me" },
        { text = L["Alle Charaktere (gelernte Berufe)"] .. "  |cff999999" .. L["jeder Charakter mit seinen Berufen"] .. "|r" },
        { text = L["Gelernte Berufe (bester Charakter)"] .. "  |cff999999" .. L["jeder gelernte Beruf einmal"] .. "|r", value = "learned" },
        { text = L["Alle Berufe (auch ungelernte)"] .. "  |cff999999" .. L["jeder Beruf einmal, ungelernte ab Skill 1"] .. "|r", value = "once" },
    }
    for _, id in ipairs(BT.FilterChars()) do
        local names = {}
        for _, prof in ipairs(BT.PROFS) do
            if BT.db.chars[id].skills[prof.key] then names[#names + 1] = BT.ProfTitle(prof) end
        end
        if #names > 0 then options[#options + 1] = { text = id .. "  |cff999999" .. table.concat(names, ", ") .. "|r", value = id } end
    end
    ShowMenu(button, options, 380, BT.db.opt.matFilter, function(value) BT.db.opt.matFilter = value end)
end

-- Costs of the selected guides, same in route and material list: "ca. X (davon Lehrer/Rezepte Y, geschätzt Z)"
local function CostSummary(active)
    local text = "|cffffd100" .. L["ca. %s"]:format(BT.Money(active.total or 0)) .. "|r"
    local extra = {}
    if (active.learn or 0) > 0 then extra[#extra + 1] = L["davon Lehrer/Rezepte %s"]:format(BT.Money(active.learn)) end
    if (active.guess or 0) >= 1 then extra[#extra + 1] = L["geschätzt %s"]:format(BT.Money(active.guess)) end
    if #extra > 0 then text = text .. " |cff999999(" .. table.concat(extra, ", ") .. ")|r" end
    return text
end

-- set checkboxes in the Settings tab from the saved values
function BT.RefreshSettings()
    if not window then return end
    local opt = BT.db.opt
    for i, box in ipairs(window.stockScope) do box:SetChecked(window.stockScopeKeys[i] == (opt.stockScope or false)) end
    window.noGather:SetChecked(opt.noGather and true or false)
    window.nodeGlow:SetChecked(BT.NodeGlowOn and BT.NodeGlowOn() or false)
    window.nodeSound:SetChecked(BT.NodeSoundOn and BT.NodeSoundOn() or false)
    window.stockHelper:SetChecked(BT.db.opt.stockHelper == true)
    window.mailAutoSend:SetChecked(BT.db.opt.mailAutoSend == true)
end

function BT.RefreshUI()
    if not window or not window:IsShown() then return end
    local list = {}
    if tab == MATERIALS then BuildMaterials(list)
    elseif tab == ROUTE then BuildRoute(list)
    elseif tab == CHARS then BuildChars(list) end
    window.scroll:SetShown(tab ~= SETTINGS)
    window.settings:SetShown(tab == SETTINGS)
    if tab == SETTINGS then BT.RefreshSettings() end

    local y = 0
    for index, entry in ipairs(list) do
        local row = rows[index] or CreateRow()
        rows[index] = row
        local height = entry.height or ROW_HEIGHT
        ConfigureRow(row, entry)
        row:SetHeight(height)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("RIGHT", window.content, "RIGHT", 0, 0)
        row:Show()
        y = y + height
    end
    for index = #list + 1, #rows do rows[index]:Hide() end
    window.content:SetHeight(math.max(1, y))
    -- without controls below the tabs (Characters) the list starts directly below them
    window.scroll:SetPoint("TOPLEFT", 12, tab == CHARS and -58 or -CONTENT_TOP)
    window.scroll:SetPoint("BOTTOMRIGHT", -34, (tab == MATERIALS or tab == ROUTE) and CONTENT_BOTTOM or 12)

    -- Minimum height: on the Route tab the section "Dieser Charakter" fits completely (at most 90 % of the screen)
    local minHeight = tab == SETTINGS and SETTINGS_HEIGHT or MIN_HEIGHT
    if tab == ROUTE and list.firstSectionEnd then
        local section = 0
        -- collapsed size: expanding does not change the window height
        for index = 1, list.firstSectionEnd do
            if not list[index].detail then section = section + (list[index].height or ROW_HEIGHT) end
        end
        local screen = UIParent and UIParent.GetHeight and UIParent:GetHeight()
        local cap = (type(screen) == "number" and screen > 0) and screen * 0.9 or 1400
        minHeight = math.max(MIN_HEIGHT, math.min(CONTENT_TOP + section + CONTENT_BOTTOM, cap))
    end
    if window.SetResizeBounds then window:SetResizeBounds(MIN_WIDTH, minHeight, 1600, 1400)
    elseif window.SetMinResize then window:SetMinResize(MIN_WIDTH, minHeight) end
    local h = window.GetHeight and window:GetHeight()
    if type(h) == "number" and h < minHeight then window:SetHeight(minHeight) end
    window.minHeight = minHeight

    local need, have = BT.needTotal or 0, BT.haveTotal or 0
    local percent = need > 0 and math.floor(have / need * 100) or 100
    window.summary:SetText(L["Grundmaterialien:"] .. " " .. BT.Format(have) .. " / " .. BT.Format(need) .. "  (" .. percent .. " %)")
    window.search:SetShown(tab == MATERIALS)
    window.searchLabel:SetShown(tab == MATERIALS)
    window.filter:SetText(FilterLabel())
    window.guideAll:SetShown(tab == ROUTE)
    window.guideAllLabel:SetShown(tab == ROUTE)
    window.guideAll:SetText(next(BT.db.opt.guide) and L["gemischt"] or BT.GlobalGuideTitle())
    -- state of the own paths: computing / outdated (button active) / up to date
    window.replan:SetShown(tab == ROUTE)
    if tab == ROUTE and BT.PlansBusy then
        local busy, outdated = BT.PlansBusy(), BT.PlansOutdated()
        window.replan:SetEnabled(not busy and outdated)
        window.replan:SetText(busy and L["Wird berechnet …"] or (outdated and L["Wege neu berechnen"] or L["Wege sind aktuell"]))
    end
    window.scan:SetShown(tab == MATERIALS)
    window.scan:SetEnabled(BT.atAH or BT.scanText ~= nil)
    window.scan:SetText(BT.scanText or L["Preise scannen"])
    -- purchase costs at the bottom, same amount in Route and Materials (same calculation, same snapshot)
    local showCost = tab == MATERIALS or tab == ROUTE
    window.cost:SetShown(showCost)
    window.costLine:SetShown(showCost)
    if showCost and BT.GuideCosts then
        window.cost:SetText(L["Kaufkosten"] .. ": " .. CostSummary(BT.GuideCosts().active))
    end
    window.missing:SetChecked(BT.db.opt.onlyMissing)
    for index, button in ipairs(window.tabs) do
        if index == tab then button:LockHighlight() else button:UnlockHighlight() end
    end
end

local function CreateWindow()
    local f = CreateFrame("Frame", "BerufeTrackerFrame", UIParent, "BasicFrameTemplateWithInset")
    window = f
    f:SetSize(WIDTH, 600)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnShow", function()
        if BT.MarkPlansDirty then BT.MarkPlansDirty() end -- recompute with current data when opening
        BT.Update()
    end)
    f:SetScript("OnHide", function() f.filterMenu:Hide() end)
    tinsert(UISpecialFrames, "BerufeTrackerFrame")
    local title = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
    if title then title:SetText("BerufeTracker") end

    f.tabs = {}
    local labels = { [MATERIALS] = L["Materialien"], [ROUTE] = L["Route"], [CHARS] = L["Charaktere"],
        [SETTINGS] = L["Einstellungen"] }
    for position, index in ipairs({ ROUTE, MATERIALS, CHARS, SETTINGS }) do -- order of the tabs from the left
        local button = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        button:SetSize(100, 22)
        button:SetPoint("TOPLEFT", 12 + (position - 1) * 104, -28)
        button:SetText(labels[index])
        button:SetScript("OnClick", function()
            tab = index
            f.filterMenu:Hide()
            f.scroll:SetVerticalScroll(0)
            BT.RefreshUI()
        end)
        f.tabs[index] = button
    end

    f.summary = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.summary:SetPoint("LEFT", f.tabs[SETTINGS], "RIGHT", 10, 0) -- between the tabs and the right edge
    f.summary:SetPoint("RIGHT", f, "RIGHT", -16, 0)
    f.summary:SetJustifyH("RIGHT")
    f.summary:SetWordWrap(false)

    f.searchLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.searchLabel:SetPoint("TOPLEFT", 18, -61)
    f.searchLabel:SetText(L["Suche:"])
    f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.search:SetSize(120, 20)
    f.search:SetPoint("LEFT", f.searchLabel, "RIGHT", 10, 0)
    f.search:SetAutoFocus(false)
    f.search:SetScript("OnTextChanged", function() BT.RefreshUI() end)
    f.search:SetScript("OnEscapePressed", f.search.ClearFocus)


    f.guideAllLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.guideAllLabel:SetPoint("TOPLEFT", 18, -61)
    f.guideAllLabel:SetText(L["Guide für alle:"])
    f.guideAll = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.guideAll:SetSize(220, 22)
    f.guideAll:SetPoint("LEFT", f.guideAllLabel, "RIGHT", 8, 0)
    f.guideAll:SetScript("OnClick", OpenAllGuidesMenu)
    AddDropArrow(f.guideAll)
    StyleDropdown(f.guideAll)
    FitButtonText(f.guideAll)

    -- recompute own paths with current data (otherwise happens on opening and shortly after looting)
    f.replan = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.replan:SetSize(170, 22)
    f.replan:SetPoint("TOPRIGHT", -16, -56)
    f.replan:SetScript("OnClick", function() BT.RefreshPlans() end)
    f.replan:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Wege neu berechnen"], 1, 1, 1)
        GameTooltip:AddLine(L["Rechnet die eigenen Wege (günstigster und schnellster berechneter Weg, günstigster Guide-Weg) mit dem aktuellen Bestand, den Preisen und Skills neu. Das geschieht auch beim Öffnen des Fensters und automatisch ein paar Sekunden nach dem Looten, im Hintergrund ohne Ruckeln."], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.replan:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local replanText = f.replan:GetFontString()
    if replanText then
        replanText:ClearAllPoints()
        replanText:SetPoint("LEFT", 6, 0)
        replanText:SetPoint("RIGHT", -6, 0)
        replanText:SetWordWrap(false)
    end

    f.scan = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.scan:SetSize(116, 22)
    f.scan:SetPoint("TOPRIGHT", -16, -56)
    f.scan:SetScript("OnClick", function() BT.StartScan() end)

    -- purchase costs fixed at the bottom (Route and Materials, same amount)
    f.cost = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.cost:SetPoint("BOTTOMLEFT", 18, 13)
    f.cost:SetPoint("RIGHT", f, "RIGHT", -30, 0) -- room for the resize grip
    f.cost:SetJustifyH("LEFT")
    f.cost:SetWordWrap(false)
    f.costLine = f:CreateTexture(nil, "ARTWORK")
    f.costLine:SetColorTexture(1, 1, 1, 0.12)
    f.costLine:SetHeight(1)
    f.costLine:SetPoint("BOTTOMLEFT", 12, 30)
    f.costLine:SetPoint("BOTTOMRIGHT", -12, 30)

    f.filterMenu = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f.filterMenu:SetSize(380, 40)
    f.filterMenu:SetPoint("TOPLEFT", f.filter, "BOTTOMLEFT", 0, -2)
    f.filterMenu:SetFrameStrata("DIALOG")
    f.filterMenu:SetClampedToScreen(true)
    f.filterMenu:EnableMouse(true)
    -- menu in the frame of the game's dropdown lists, background like the BerufeTracker window (marble of the inset)
    if f.filterMenu.SetBackdrop then
        f.filterMenu:SetBackdrop({
            bgFile = "Interface\\FrameGeneral\\UI-Background-Marble",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 256, edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
    else
        local menuBackground = f.filterMenu:CreateTexture(nil, "BACKGROUND")
        menuBackground:SetAllPoints()
        menuBackground:SetColorTexture(0.05, 0.05, 0.07, 0.97)
    end
    f.filterMenu.buttons = {}
    f.filterMenu:Hide()

    -- Settings tab: stock, material list, gathering
    local panel = CreateFrame("Frame", nil, f)
    f.settings = panel
    panel:SetPoint("TOPLEFT", 16, -60)
    panel:SetPoint("BOTTOMRIGHT", -16, 12)
    panel:Hide()
    local function Heading(text, y)
        local fs = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fs:SetPoint("TOPLEFT", 0, y)
        fs:SetText(text)
        return fs
    end
    local function Hint(text, y)
        local fs = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        fs:SetPoint("TOPLEFT", 26, y)
        fs:SetPoint("RIGHT", panel, "RIGHT", 0, 0)
        fs:SetJustifyH("LEFT")
        fs:SetText(text)
        return fs
    end
    local function Check(y, label, x)
        local box = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        box:SetSize(22, 22)
        box:SetPoint("TOPLEFT", x or 0, y)
        box.label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        box.label:SetPoint("LEFT", box, "RIGHT", 2, 0)
        box.label:SetText(label)
        return box
    end

    -- Display: for whom it is computed (filter) and whether completed items are hidden
    Heading(L["Anzeige"], 0)
    Hint(L["Gilt für Materialien und Route."], -18)
    local filterLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    filterLabel:SetPoint("TOPLEFT", 4, -40)
    filterLabel:SetText(L["Charaktere und Berufe:"])
    f.filter = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    f.filter:SetSize(300, 22)
    f.filter:SetPoint("LEFT", filterLabel, "RIGHT", 10, 0)
    f.filter:SetScript("OnClick", OpenFilterMenu)
    AddDropArrow(f.filter)
    StyleDropdown(f.filter)
    FitButtonText(f.filter)
    f.missing = Check(-62, L["Nur Offenes"])
    f.missing:SetScript("OnClick", function(self)
        BT.db.opt.onlyMissing = self:GetChecked() or nil
        BT.RefreshUI()
    end)

    Heading(L["Vorhandenes Material"], -96)
    Hint(L["Was als vorhanden zählt: in der Materialliste, in der Route und in den berechneten Wegen (dort gratis, bis es aufgebraucht ist)."], -114)
    local scopes = {
        { key = nil, text = L["Alle Charaktere der Fraktion (Taschen, Bank, Post)"] },
        { key = "char", text = L["Nur aktueller Charakter (Taschen, Bank, Post)"] },
        { key = "bags", text = L["Nur Taschen des aktuellen Charakters"] },
    }
    f.stockScope, f.stockScopeKeys = {}, {}
    for i, scope in ipairs(scopes) do
        local box = Check(-130 - (i - 1) * 24, scope.text)
        f.stockScopeKeys[i] = scope.key or false
        box:SetScript("OnClick", function()
            BT.db.opt.stockScope = scope.key
            BT.Update()
        end)
        f.stockScope[i] = box
    end
    Hint(L["Aktueller Charakter = der im Filter gewählte, sonst der eingeloggte."], -204)

    Heading(L["Materialliste"], -230)
    f.noGather = Check(-248, L["Sammelberufe ausschließen"])
    f.noGather:SetScript("OnClick", function(self)
        BT.db.opt.noGather = self:GetChecked() or nil
        BT.Update()
    end)

    -- highlight ores and herbs in the world (NodeGlow.lua); automatically on with Herbalism/Mining
    Heading(L["Sammeln"], -282)
    f.nodeGlow = Check(-300, L["Sammelbares hervorheben"])
    f.nodeGlow:SetScript("OnClick", function(self)
        if BT.SetNodeGlow then BT.SetNodeGlow(self:GetChecked()) end
        BT.RefreshUI()
    end)
    f.nodeGlow:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Sammelbares hervorheben"], 1, 1, 1)
        GameTooltip:AddLine(L["Kräuter, Erzadern und häutbare Tiere in der Nähe leuchten: hell, wenn du das Material brauchst oder Sammeln noch Skillpunkte bringt, sonst grau. Nutzt das Soft Targeting des Spiels; die Spieleinstellungen werden beim Abschalten wiederhergestellt."], 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(L["Automatisch an, wenn der Charakter Kräuterkunde, Bergbau oder Kürschnerei hat. Das Spiel zeigt immer nur das nächste Objekt in bis zu ca. 15 m Entfernung."], 0.8, 0.8, 0.8, true)
        local other = BT.NodeGlowConflict and BT.NodeGlowConflict()
        if other then GameTooltip:AddLine(L["Läuft zusammen mit %s; schalte dort Erz und Kräuter aus, sonst leuchten beide."]:format(other), 1, 0.82, 0, true) end
        GameTooltip:Show()
    end)
    f.nodeGlow:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- sound as soon as something gatherable is nearby; independent of the glow
    f.nodeSound = Check(-324, L["Ton"])
    f.nodeSound:SetScript("OnClick", function(self)
        if BT.SetNodeSound then BT.SetNodeSound(self:GetChecked()) end
        BT.RefreshUI()
    end)
    f.nodeSound:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Ton"], 1, 1, 1)
        GameTooltip:AddLine(L["Leiser Ton, sobald ein Kraut, eine Erzader oder ein häutbares Tier in der Nähe ist, das du sammeln kannst. Unabhängig vom Leuchten; folgt der Lautstärke für Soundeffekte."], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.nodeSound:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- bank and mailbox (BankMail.lua): fetch needed items from the bank, send to own characters
    Heading(L["Bank und Post"], -358)
    f.stockHelper = Check(-376, L["Hilfe an Bank und Briefkasten"])
    f.stockHelper:SetScript("OnClick", function(self)
        BT.db.opt.stockHelper = self:GetChecked() and true or nil
        if BT.RefreshStockPanels then BT.RefreshStockPanels() end
    end)
    f.stockHelper:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Hilfe an Bank und Briefkasten"], 1, 1, 1)
        GameTooltip:AddLine(L["An der Bank: was dieser Charakter für seine Berufe braucht und was deine anderen Charaktere brauchen; ein Knopf legt es in die Taschen. Am Briefkasten: was deine anderen Charaktere brauchen und du in den Taschen übrig hast; ein Klick hängt es an."], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.stockHelper:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- send mail without an own click on "Send" (default off)
    f.mailAutoSend = Check(-400, L["Post automatisch abschicken"], 20)
    f.mailAutoSend:SetScript("OnClick", function(self)
        BT.db.opt.mailAutoSend = self:GetChecked() and true or nil
        if BT.RefreshStockPanels then BT.RefreshStockPanels() end
    end)
    f.mailAutoSend:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Post automatisch abschicken"], 1, 1, 1)
        GameTooltip:AddLine(L["An: der Knopf am Briefkasten hängt alles an und schickt den Brief gleich ab. Aus: er hängt nur an, abschicken musst du selbst mit „Senden“."], 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.mailAutoSend:SetScript("OnLeave", function() GameTooltip:Hide() end)

    f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 12, -106)
    f.scroll:SetPoint("BOTTOMRIGHT", -34, 12)
    f.content = CreateFrame("Frame", nil, f.scroll)
    f.content:SetSize(WIDTH - 46, 1)
    f.scroll:SetScrollChild(f.content)
    f.scroll:HookScript("OnVerticalScroll", function() f.filterMenu:Hide() end)

    -- Size freely draggable (grip bottom right); the size is saved.
    if f.SetResizable then
        f:SetResizable(true)
        if f.SetResizeBounds then f:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT, 1600, 1400)
        elseif f.SetMinResize then f:SetMinResize(MIN_WIDTH, MIN_HEIGHT) f:SetMaxResize(1600, 1400) end
    end
    local saved = BT.db and BT.db.opt.windowSize
    if type(saved) == "table" and saved[1] and saved[2] then f:SetSize(math.max(MIN_WIDTH, saved[1]), math.max(MIN_HEIGHT, saved[2])) end
    f:SetScript("OnSizeChanged", function(self, width)
        if type(width) == "number" then self.content:SetWidth(math.max(1, width - 46)) end
    end)
    f.content:SetWidth(math.max(1, (f:GetWidth() or WIDTH) - 46))
    f.grip = CreateFrame("Button", nil, f)
    f.grip:SetSize(16, 16)
    f.grip:SetPoint("BOTTOMRIGHT", -4, 4)
    f.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    f.grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    f.grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    f.grip:SetScript("OnMouseDown", function() f.filterMenu:Hide() f:StartSizing("BOTTOMRIGHT") end)
    f.grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        BT.db.opt.windowSize = { math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5) }
        BT.RefreshUI()
    end)

    f:Hide()
end

local function FillMinimapTooltip(tip)
    tip:AddLine("BerufeTracker")
    tip:AddLine(L["Materialbedarf aller Berufe bis 300, über alle Charaktere und Banken"], 1, 1, 1, true)
    tip:AddLine(" ")
    tip:AddLine(L["Klicken: Fenster öffnen"], 0.2, 1, 0.2)
    tip:AddLine(L["Ziehen: Symbol verschieben"], 0.2, 1, 0.2)
    if BT.db and (BT.db.opt.gatherProfs or BT.db.opt.gatherMap) then
        tip:AddLine(L["Rechtsklick: Fundpunkte und Rundwege ein-/ausblenden"], 0.2, 1, 0.2)
    end
end

-- Via LibDBIcon if another addon ships the library: minimap collectors (Leatrix Plus, MinimapButtonBag ...)
-- then recognize the icon as a normal addon icon including tooltip. Otherwise an own button.
local function RegisterLibDBIcon()
    local stub = _G.LibStub
    if type(stub) ~= "table" or not stub.GetLibrary then return false end
    local ldb = stub:GetLibrary("LibDataBroker-1.1", true)
    local icon = stub:GetLibrary("LibDBIcon-1.0", true)
    if not ldb or not icon then return false end
    local ok = pcall(function()
        local opt = BT.db.opt
        opt.minimapIcon = opt.minimapIcon or { minimapPos = opt.minimapAngle or 200 }
        local obj = ldb:GetDataObjectByName("BerufeTracker") or ldb:NewDataObject("BerufeTracker", {
            type = "launcher",
            label = "BerufeTracker",
            icon = "Interface\\Icons\\Trade_BlackSmithing",
            OnClick = function(_, button)
                if button == "RightButton" then
                    if BT.ToggleGatherDisplay then BT.ToggleGatherDisplay() end -- display on/off, selection is kept
                else
                    BT.Toggle()
                end
            end,
            OnTooltipShow = function(tip) if tip and tip.AddLine then FillMinimapTooltip(tip) end end,
        })
        if not icon:IsRegistered("BerufeTracker") then icon:Register("BerufeTracker", obj, opt.minimapIcon) end
    end)
    return ok
end

BT.RegisterMinimapIcon = RegisterLibDBIcon

local function CreateMinimapButton()
    if RegisterLibDBIcon() then return end
    local button = CreateFrame("Button", "BerufeTracker_MinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", 0, 1)
    icon:SetTexture("Interface\\Icons\\Trade_BlackSmithing")
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local function Place()
        local angle = math.rad(BT.db.opt.minimapAngle or 200)
        local radius = Minimap:GetWidth() / 2 + 5
        button:ClearAllPoints()
        button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
    end
    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            if BT.ToggleGatherDisplay then BT.ToggleGatherDisplay() end -- display on/off, selection is kept
        else
            BT.Toggle()
        end
    end)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            BT.db.opt.minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
            Place()
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        FillMinimapTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Place()
    C_Timer.After(1, Place) -- the minimap size may not be fixed yet at login
    Minimap:HookScript("OnSizeChanged", Place)
end

function BT.Toggle()
    if window:IsShown() then window:Hide() else window:Show() end
end

local waypointLabel

local function RefreshWaypointLabel()
    local wp, distance, angle = BT.ActiveWaypoint()
    if not wp then
        waypointLabel:Hide()
        return
    end
    waypointLabel.arrow:SetShown(angle ~= nil)
    if angle then waypointLabel.arrow:SetRotation(angle) end
    waypointLabel.title:SetText(wp.name .. (distance and ("  |cffffffff" .. BT.Format(distance) .. " m|r") or ""))
    waypointLabel.note:SetText((wp.note and (wp.note .. "  ") or "") .. "|cff999999" .. wp.place .. "|r")
end

-- Opens the map at the target. Via C_Map.OpenWorldMap, because an own SetMapID would taint the map for the session.
local function OpenWaypointMap()
    local wp = BT.ActiveWaypoint()
    if not wp then return end
    if C_Map.OpenWorldMap then
        if InCombatLockdown() then
            print("|cffffcc00BerufeTracker:|r " .. L["Im Kampf lässt sich die Karte nicht öffnen."])
            return
        end
        C_Map.OpenWorldMap(wp.m)
    else
        if not WorldMapFrame:IsShown() then WorldMapFrame:Show() end
        WorldMapFrame:SetMapID(wp.m)
    end
    C_Timer.After(0.2, function() -- additionally center OpenMap's continuous map on the point
        local api = _G.OpenMapAPI
        if api and api.IsStitched and api.IsStitched() then
            local u, v = api.WorldFromMap(wp.m, wp.x / 100, wp.y / 100)
            if u then api.ShowWorld(u, v) end
        end
    end)
end

local function CreateWaypointLabel()
    local f = CreateFrame("Frame", "BerufeTrackerWaypointLabel", UIParent)
    waypointLabel = f
    f:SetSize(390, 46)
    -- default spot: left of the minimap, bottom aligned (if moved, it stays where the player drags it)
    if Minimap then
        f:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMLEFT", -12, 0)
    else
        f:SetPoint("TOP", 0, -110)
    end
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    local dragged = false
    f:SetScript("OnMouseDown", function() dragged = false end)
    f:SetScript("OnDragStart", function(self)
        dragged = true
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and not dragged then OpenWaypointMap() end
    end)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L["Klicken: Karte beim Ziel öffnen"], 1, 1, 1)
        GameTooltip:AddLine(L["Ziehen: Leiste verschieben"], 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local background = f:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0, 0, 0, 0.65)
    f.arrow = f:CreateTexture(nil, "ARTWORK")
    f.arrow:SetSize(38, 38)
    f.arrow:SetPoint("LEFT", 6, 0)
    f.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 50, -8)
    f.title:SetPoint("RIGHT", -24, 0)
    f.title:SetJustifyH("LEFT")
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
    f.note:SetPoint("RIGHT", -8, 0)
    f.note:SetJustifyH("LEFT")
    f.note:SetWordWrap(false)
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetSize(22, 22)
    f.close:SetPoint("TOPRIGHT", 0, 0)
    f.close:SetScript("OnClick", function()
        BT.db.opt.waypoint = nil
        if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
        f:Hide()
    end)
    local elapsed = 0
    f:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed >= 0.05 then
            elapsed = 0
            RefreshWaypointLabel()
        end
    end)
    f:Hide()
end

local mapLabel

-- Where the label has to go: with OpenMap a point on the map, otherwise Blizzard's marker.
local function MapLabelTarget(wp)
    local map = WorldMapFrame
    local api = _G.OpenMapAPI
    if api and api.IsStitched and api.IsStitched() then
        local u, v = api.WorldFromMap(wp.m, wp.x / 100, wp.y / 100)
        local x, y
        if u then x, y = api.MapFromWorld(map:GetMapID(), u, v) end
        if not x then return nil end
        local canvas = map:GetCanvas()
        mapLabel.anchor:ClearAllPoints()
        mapLabel.anchor:SetPoint("CENTER", canvas, "TOPLEFT", x * canvas:GetWidth(), -y * canvas:GetHeight())
        return mapLabel.anchor
    end
    if map.EnumeratePinsByTemplate then
        for pin in map:EnumeratePinsByTemplate("WaypointLocationPinTemplate") do
            if pin:IsShown() then return pin end
        end
    end
    return nil
end

local function RefreshMapLabel()
    local wp = BT.ActiveWaypoint()
    local target = wp and MapLabelTarget(wp)
    if not target then
        mapLabel:Hide()
        return
    end
    mapLabel.title:SetText(wp.name)
    mapLabel.note:SetText(wp.note or wp.place)
    mapLabel:SetSize(math.max(mapLabel.title:GetStringWidth(), mapLabel.note:GetStringWidth()) + 14, 34)
    local api = _G.OpenMapAPI
    local artTop = api and api.ArtTopLevel and api.ArtTopLevel() or 0
    mapLabel:SetFrameLevel(math.max(WorldMapFrame:GetCanvas():GetFrameLevel(), artTop) + 600)
    mapLabel:ClearAllPoints()
    mapLabel:SetPoint("LEFT", target, "RIGHT", 8, 0)
    mapLabel:Show()
end

local function EnsureMapLabel()
    if mapLabel or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
    local f = CreateFrame("Frame", "BerufeTrackerMapLabel", WorldMapFrame.ScrollContainer)
    mapLabel = f
    local background = f:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0, 0, 0, 0.7)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.title:SetPoint("TOPLEFT", 7, -4)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -2)
    f.anchor = CreateFrame("Frame", nil, WorldMapFrame:GetCanvas())
    f.anchor:SetSize(1, 1)
    f:Hide()
    local driver = CreateFrame("Frame", "BerufeTrackerMapDriver", WorldMapFrame)
    local elapsed = 0
    driver:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed >= 0.1 then
            elapsed = 0
            RefreshMapLabel()
        end
    end)
end

function BT.ShowWaypointLabel()
    EnsureMapLabel()
    if not BT.ActiveWaypoint() then return end
    RefreshWaypointLabel()
    waypointLabel:Show()
end

-- Extra lines in the tooltip of the map marker.
local function HookWaypointTooltip()
    GameTooltip:HookScript("OnShow", function(tip)
        local owner = tip:GetOwner()
        local wp = owner and owner.pinTemplate == "WaypointLocationPinTemplate" and BT.db.opt.waypoint
        if not wp then return end
        tip:AddLine(wp.name, 1, 0.82, 0)
        if wp.note then tip:AddLine(wp.note, 1, 1, 1, true) end
        tip:Show()
    end)
end

local function Plain(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

local itemById, itemsByNode
local function ItemKeyById(id)
    if not itemById then
        itemById = {}
        for key, item in pairs(BT.ITEMS) do
            if item.id then itemById[item.id] = key end
        end
    end
    return itemById[id]
end

-- Node in the world -> materials from it; the main material (listed first there) first.
local function ItemsOfNode(name)
    if not itemsByNode then
        itemsByNode = {}
        for key, source in pairs(BT.SOURCES or {}) do
            for index, node in ipairs(source.o or {}) do
                local nodeName = BT.NodeName(node) -- this is the node's name in the tooltip in the game language
                local list = itemsByNode[nodeName] or {}
                itemsByNode[nodeName] = list
                list[#list + 1] = { key = key, rank = index }
            end
        end
        for _, list in pairs(itemsByNode) do
            table.sort(list, function(a, b)
                if a.rank ~= b.rank then return a.rank < b.rank end
                return BT.Before(BT.ItemName(a.key), BT.ItemName(b.key))
            end)
        end
    end
    return itemsByNode[name]
end

BT.ItemsOfNode = ItemsOfNode

-- crafting material according to the game (item class 7, "Trade Goods")?
local TRADE_GOODS = (Enum and Enum.ItemClass and Enum.ItemClass.Tradegoods) or 7
local function IsTradeGood(id)
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not instant then return false end
    local ok, _, _, _, _, _, classID = pcall(instant, id)
    return ok and classID == TRADE_GOODS
end

local function TrackerHeader(tip)
    tip:AddLine(" ")
    tip:AddLine("BerufeTracker |cff999999(" .. FilterLabel() .. (BT.db.opt.noGather and (", " .. L["ohne Sammelberufe"]) or "") .. ")|r", 1, 0.82, 0)
end

-- Gathering professions level up by gathering: from which skill a herb or ore is gatherable (Classic values).
-- Orange up to +25, yellow up to +50, green up to +100, then gray (no more skill points).
local GATHER_REQ = {
    herbalism = { peacebloom = 1, silverleaf = 1, earthroot = 15, mageroyal = 50, briarthorn = 70, stranglekelp = 85,
        bruiseweed = 100, ["wild-steelbloom"] = 115, ["grave-moss"] = 120, kingsblood = 125, liferoot = 150, fadeleaf = 160,
        goldthorn = 170, ["khadgars-whisker"] = 185, wintersbite = 195, firebloom = 205, ["purple-lotus"] = 210,
        ["arthas-tears"] = 220, sungrass = 230, blindweed = 235, ["ghost-mushroom"] = 245, gromsblood = 250,
        ["golden-sansam"] = 260, dreamfoil = 270, ["mountain-silversage"] = 280, plaguebloom = 285, icecap = 290,
        ["black-lotus"] = 300, swiftthistle = 50 },
    mining = { ["copper-ore"] = 1, ["tin-ore"] = 65, ["silver-ore"] = 75, ["iron-ore"] = 125, ["gold-ore"] = 155,
        ["mithril-ore"] = 175, ["truesilver-ore"] = 230, ["dark-iron-ore-11370"] = 230, ["thorium-ore"] = 245,
        ["rough-stone"] = 1, ["coarse-stone"] = 65, ["heavy-stone"] = 125, ["solid-stone"] = 175, ["dense-stone"] = 245 },
}
BT.GATHER_REQ = GATHER_REQ

-- Line "Kräuterkunde (75): Sammeln bringt Skillpunkte" for the current (or filter-selected) character.
-- Returns true if a line was added.
-- Gathering (Classic): orange and yellow (up to level + 50) almost always give a point, green (up to + 100) ever
-- less often, then gray. Estimated like crafting, chance in green falling linearly (at least 20 %).
local GATHER_YIELD = 2 -- pieces per gather, roughly
local function GatherChance(skill, req)
    local green, gray = req + 50, req + 100
    if skill >= gray then return 0 end
    if skill < green then return 1 end
    return math.max(0.2, (gray - skill) / (gray - green))
end
local function GatherUntilGray(skill, req)
    local total = 0
    for s = skill, req + 99 do total = total + 1 / GatherChance(s, req) end
    return math.ceil(total)
end

local function GatherLine(tip, key)
    local id = BT.FocusChar and BT.FocusChar() or BT.me
    local rec = id and BT.db.chars[id]
    local added = false
    for profKey, list in pairs(GATHER_REQ) do
        local need = list[key]
        local skill = rec and rec.skills and rec.skills[profKey]
        if need and skill then
            local name = BT.ProfTitle(BT.PROF_BY_KEY[profKey]) .. " (" .. skill .. ")"
            if skill < need then
                tip:AddLine(L["%s: sammelbar ab Skill %d"]:format(name, need), 1, 0.4, 0.4)
            elseif skill < need + 100 then
                local r, g, b = 1, 0.5, 0.25 -- orange
                if skill >= need + 50 then r, g, b = 0.25, 0.75, 0.25 elseif skill >= need + 25 then r, g, b = 1, 1, 0 end
                -- how often to gather until it gives nothing: skill points until gray, plus the professions' demand
                local toGray = GatherUntilGray(skill, need)
                local res = BT.result and BT.result[key]
                local forCrafts = res and math.ceil((res.missing or 0) / GATHER_YIELD) or 0
                tip:AddLine(L["%s: noch ca. %d× sammeln"]:format(name, math.max(toGray, forCrafts)), r, g, b)
                if forCrafts > 0 then
                    tip:AddLine("   " .. L["bis grau ca. %d×, für Berufe ca. %d× (%s Stück)"]:format(toGray, forCrafts, BT.Format(res.missing)), 0.7, 0.7, 0.7)
                end
                -- chance of a skill point on the next gather
                tip:AddLine("   " .. L["Jetzt ca. %d %% Chance auf einen Skillpunkt"]:format(math.floor(GatherChance(skill, need) * 100 + 0.5)), 0.7, 0.7, 0.7)
            else
                tip:AddLine(L["%s: grau, keine Skillpunkte mehr"]:format(name), 0.5, 0.5, 0.5)
            end
            added = true
        end
    end
    return added
end

-- Demand of a material according to the current filters; allProfs = all professions instead of the largest four.
AddNeedLines = function(tip, key, allProfs)
    local res = BT.result and BT.result[key]
    if not res then return end
    TrackerHeader(tip)
    -- craftable: chance of a skill point when crafting (logged-in character)
    if BT.CraftTemplateFor and BT.CraftChanceLine then
        local tpl, prof = BT.CraftTemplateFor(nil, nil, key)
        if tpl then BT.CraftChanceLine(tip, tpl, prof) end
    end
    if res.need == 0 then
        -- gathering professions still need their material: for leveling
        if not GatherLine(tip, key) then tip:AddLine(L["Wird nicht mehr gebraucht"], 0.6, 0.6, 0.6) end
        return
    end
    GatherLine(tip, key)
    tip:AddDoubleLine(L["Benötigt"], BT.Format(res.need), 1, 1, 1, 1, 1, 1)
    tip:AddDoubleLine(L["Im Besitz"], BT.Format(res.have), 1, 1, 1, 1, 1, 1)
    if res.missing > 0 then
        tip:AddDoubleLine(L["Fehlt noch"], BT.Format(res.missing), 1, 0.4, 0.4, 1, 0.4, 0.4)
    else
        tip:AddLine(L["Genug vorhanden"], 0.2, 0.8, 0.2)
    end
    local shown = 0
    for _, part in ipairs(ProfessionShares(res)) do
        if part.amount > 0 and (allProfs or shown < 4) then
            shown = shown + 1
            tip:AddDoubleLine("   " .. BT.ProfTitle(BT.PROF_BY_KEY[part.key]), BT.Format(part.amount), 0.7, 0.7, 0.7, 0.7, 0.7, 0.7)
        end
    end
end

-- Extra lines in item tooltips (bags, bank, auction house, loot, links)
-- and in the tooltip of ore veins and herbs in the world.
-- Level ranges from the source hints (the same ones the material tooltip shows):
-- cloth from humanoids, leather from beasts (skinning), enchanting material by item level.
local CLOTH_HINT = "Beute von humanoiden Gegnern, Stufe %s"
local LEATHER_HINT = "Kürschnerei: Tiere häuten, Stufe %s"
local hintRanges = {}
local function KeysForLevel(hint, level)
    local ranges = hintRanges[hint]
    if not ranges then
        ranges = {}
        for key, source in pairs(BT.SOURCES or {}) do
            if source.h == hint and source.ha then
                local lo, hi = source.ha:match("(%d+)%D+(%d+)")
                if lo then ranges[#ranges + 1] = { key = key, lo = tonumber(lo), hi = tonumber(hi) } end
            end
        end
        table.sort(ranges, function(a, b) return a.lo < b.lo end)
        hintRanges[hint] = ranges
    end
    local keys = {}
    for _, range in ipairs(ranges) do
        if level >= range.lo and level <= range.hi then keys[#keys + 1] = range.key end
    end
    return keys
end

-- One line "material   missing X (stock/demand)", only if it is needed according to the filter.
local function NeedLine(tip, key, tag)
    local res = BT.result and BT.result[key]
    if not res or res.need == 0 then return false end
    local state = res.missing > 0 and ("|cffff6666" .. L["fehlt %s"]:format(BT.Format(res.missing)) .. "|r") or ("|cff33cc33" .. L["genug"] .. "|r")
    tip:AddDoubleLine(BT.ItemName(key) .. (tag and (" |cff999999(" .. tag .. ")|r") or ""),
        state .. " |cff999999(" .. BT.Format(res.have) .. "/" .. BT.Format(res.need) .. ")|r", 1, 1, 1, 1, 1, 1)
    return true
end

-- Several materials: header only if at least one is needed; each material only once.
local function NeedBlock(tip, entries, subtitle)
    local seen, shown = {}, false
    for _, entry in ipairs(entries) do
        local res = not seen[entry.key] and BT.result and BT.result[entry.key]
        seen[entry.key] = true
        if res and res.need > 0 then
            if not shown then
                TrackerHeader(tip)
                if subtitle then tip:AddLine(subtitle, 0.8, 0.8, 0.8) end
                shown = true
            end
            NeedLine(tip, entry.key, entry.tag)
        end
    end
    return shown
end

-- Creature type: via the game ID (1 beast, 7 humanoid), otherwise via known names in all languages.
local TYPE_NAMES = {
    [1] = { "Beast", "Wildtier", "Bête", "Bestia", "Fera", "Животное", "야수", "野兽", "野獸" },
    [7] = { "Humanoid", "Humanoide", "Humanoïde", "Umanoide", "Гуманоид", "인간형", "人型生物" },
}
local function IsCreatureType(unit, typeID)
    local name = UnitCreatureType and Plain(UnitCreatureType(unit))
    if not name then return false end
    if C_CreatureInfo and C_CreatureInfo.GetCreatureTypeInfo then
        local ok, info = pcall(C_CreatureInfo.GetCreatureTypeInfo, typeID)
        if ok and info and info.name == name then return true end
    end
    for _, known in ipairs(TYPE_NAMES[typeID]) do
        if known == name then return true end
    end
    return false
end

-- Loot entry {material, chance %, amount from, to, skinning} -> "11 %, 1-2" or "39 %, Kürschnern"
-- skinCode: color code for "Kürschnern" (skill color for this beast); after it continues in gray (bracket)
local function DropTag(drop, skinCode)
    local chance = (drop[2] >= 10 or drop[2] == math.floor(drop[2])) and ("%.0f"):format(drop[2]) or ("%.1f"):format(drop[2])
    local count = drop[3] == drop[4] and tostring(drop[3]) or (drop[3] .. "-" .. drop[4])
    local skin = skinCode and (skinCode .. L["Kürschnern"] .. "|cff999999") or L["Kürschnern"]
    return chance .. " %, " .. count .. (drop[5] and (", " .. skin) or "")
end

-- Skill color of the logged-in character for skinning this mob (by level); nil without Skinning/level
local function SkinColorCode(unit)
    local rec = BT.me and BT.db.chars[BT.me]
    local skill = rec and rec.skills and rec.skills.skinning
    local level = UnitLevel and Plain(UnitLevel(unit))
    if not (skill and skill > 0 and type(level) == "number" and level > 0 and BT.SkinReq and BT.GatherKindColor) then return nil end
    return BT.SKILL_COLOR[BT.GatherKindColor("skinning", { req = BT.SkinReq(level) }, skill)]
end
BT.DropTag = DropTag

-- Cloth (humanoids) and leather for skinning (beasts) by level; only if level and type are readable.
local function LevelEntries(unit, entries)
    local level = UnitLevel and Plain(UnitLevel(unit))
    if type(level) ~= "number" or level <= 0 then return end
    if IsCreatureType(unit, 7) then
        for _, key in ipairs(KeysForLevel(CLOTH_HINT, level)) do entries[#entries + 1] = { key = key } end
    elseif IsCreatureType(unit, 1) then
        local code = SkinColorCode(unit)
        for _, key in ipairs(KeysForLevel(LEATHER_HINT, level)) do entries[#entries + 1] = { key = key, tag = code and (code .. L["Kürschnern"] .. "|cff999999") or L["Kürschnern"] } end
    end
end

-- Does cMaNGOS know the mob? (GatherData.lua, ranges "from-to"; unpacked once)
local classicRanges
function BT.IsClassicCreature(id)
    if not classicRanges then
        classicRanges = {}
        for a, b in (BT.CM_CREATURES or ""):gmatch("(%d+)%-?(%d*)") do
            classicRanges[#classicRanges + 1] = { tonumber(a), tonumber(b) or tonumber(a) }
        end
    end
    local lo, hi = 1, #classicRanges
    while lo <= hi do
        local mid = math.floor((lo + hi) / 2)
        local r = classicRanges[mid]
        if id < r[1] then hi = mid - 1 elseif id > r[2] then lo = mid + 1 else return true end
    end
    return false
end

-- Mob with readable GUID: what it drops according to QuestieDB, plus cloth/leather by level.
local function AddMobLines(tip, unit, guid)
    if not BT.result or not unit then return end
    if Plain(UnitIsPlayer and UnitIsPlayer(unit)) == true then return end
    if Plain(UnitCanAttack and UnitCanAttack("player", unit)) == false then return end
    local npcID = type(guid) == "string" and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    local entries = {}
    local known = npcID and BT.MOB_DROPS and BT.MOB_DROPS[npcID]
    local skinCode = SkinColorCode(unit)
    for _, drop in ipairs(known or {}) do entries[#entries + 1] = { key = drop[1], tag = DropTag(drop, skinCode) } end
    -- Cloth/leather by level only for unknown mobs: for known ones the loot table applies (otherwise every
    -- beast would be skinnable, e.g. Strigid Screecher, which according to the data and in game is not skinnable)
    if not known and not (npcID and BT.IsClassicCreature(npcID)) then LevelEntries(unit, entries) end
    NeedBlock(tip, entries) -- no tip:Show() here: for mobs it triggers the next processing (endless loop)
end

-- Mob with protected GUID/name (WoW Forever): the addon must not read or compare the name.
-- Therefore the text block is prebuilt for every loot mob of the current map; safe game functions
-- compare the protected name with each candidate and leave only the matching block visible.
-- The addon never learns which mob it is. The number of lines must not depend on the result: always exactly one.
-- Current map: in WoW Forever GetBestMapForUnit is temporarily protected (e.g. in combat). Therefore the map is
-- remembered on zone changes and whenever it is readable; otherwise the last known one applies (like ATT).
local lastMapID
local function CurrentMapID()
    local raw = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local mapID = Plain(raw)
    if type(mapID) == "number" and mapID > 0 then lastMapID = mapID end
    return lastMapID, raw
end
BT.CurrentMapID = CurrentMapID
do
    local frame = CreateFrame("Frame")
    for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED" }) do
        frame:RegisterEvent(event)
    end
    frame:SetScript("OnEvent", function() CurrentMapID() end)
end

local SecretMob = {}
do
    local function CanSelect()
        return Enum and Enum.CollationStrength and Enum.CollationStrength.Identical
            and Enum.NormalizationForm and Enum.NormalizationForm.Nfc
            and C_Intl and type(C_Intl.CompareStrings) == "function" and type(C_Intl.IsNormalized) == "function"
            and C_StringUtil and type(C_StringUtil.TruncateWhenZero) == "function" and type(C_StringUtil.WrapString) == "function"
            and C_CurveUtil and type(C_CurveUtil.EvaluateColorValueFromBoolean) == "function"
    end
    SecretMob.CanSelect = CanSelect
    -- Equal texts yield 0 -> empty text -> the marker is normalized. Otherwise an "e" with
    -- combining accent remains, which is not NFC-normalized. Result possibly protected, only pass it on.
    local function Matches(secretText, publicText)
        local comparison = C_Intl.CompareStrings(secretText, publicText, Enum.CollationStrength.Identical)
        local marker = C_StringUtil.WrapString(C_StringUtil.TruncateWhenZero(comparison), "e\204\129", "")
        return C_Intl.IsNormalized(marker, Enum.NormalizationForm.Nfc)
    end
    -- gate 1: an invisible color code before the text becomes complete, the text stays; gate 0: everything is dropped.
    local function Fragment(gate, text)
        return C_StringUtil.WrapString(C_StringUtil.TruncateWhenZero(gate), "|c0000000", "|r" .. text)
    end

    -- Current map and the parent maps up to the zone (buildings, caves and subzones have their own IDs).
    local function MapChain(mapID)
        local chain, guard = { [mapID] = true }, 0
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        while info and info.parentMapID and info.parentMapID > 0 and guard < 6 and (info.mapType or 3) > 3 do
            chain[info.parentMapID] = true
            info = C_Map.GetMapInfo(info.parentMapID)
            guard = guard + 1
        end
        return chain
    end
    SecretMob.MapChain = MapChain

    local cache = {}
    local function Candidates(mapID)
        if cache.result == BT.result and cache.map == mapID and cache.filter == BT.db.opt.matFilter then return cache.list end
        local maps = mapID and MapChain(mapID) -- without map: all loot mobs (capped, see below)
        local byName, order = {}, {}
        for id, info in pairs(BT.MOB_INFO or {}) do
            local here = not maps
            for _, m in ipairs(maps and info.m or {}) do if maps[m] then here = true break end end
            local drops = here and BT.MOB_DROPS and BT.MOB_DROPS[id]
            if drops then
                local name = BT.MobName(id, info.de)
                local entry = byName[name]
                if not entry then
                    entry = { name = name, drops = {}, seen = {} }
                    byName[name] = entry
                    order[#order + 1] = entry
                end
                for _, drop in ipairs(drops) do
                    if not entry.seen[drop[1]] then entry.seen[drop[1]] = true entry.drops[#entry.drops + 1] = drop end
                end
            end
        end
        local list = {}
        local header = "|cffffd100BerufeTracker|r |cff999999(" .. BT.FilterLabel() .. ")|r"
        for _, entry in ipairs(order) do
            local lefts, rights = { header }, { " " }
            for _, drop in ipairs(entry.drops) do
                local key = drop[1]
                local res = BT.result and BT.result[key]
                if res and res.need > 0 then
                    lefts[#lefts + 1] = BT.ItemName(key) .. " |cff999999(" .. DropTag(drop) .. ")|r"
                    rights[#rights + 1] = (res.missing > 0 and ("|cffff6666" .. L["fehlt %s"]:format(BT.Format(res.missing)) .. "|r") or ("|cff33cc33" .. L["genug"] .. "|r"))
                        .. " |cff999999(" .. BT.Format(res.have) .. "/" .. BT.Format(res.need) .. ")|r"
                end
            end
            if #lefts > 1 and (maps or #list < 150) then -- capped without map so hovering stays smooth
                list[#list + 1] = { name = entry.name, left = table.concat(lefts, "\n"), right = table.concat(rights, "\n") }
            end
        end
        cache.result, cache.map, cache.filter, cache.list = BT.result, mapID, BT.db.opt.matFilter, list
        cache.mobsHere = #order
        return list
    end
    SecretMob.Candidates = Candidates
    SecretMob.cache = cache

    function SecretMob.Attach(tip, secretName)
        if not CanSelect() or not BT.result then return false end
        local list = Candidates(CurrentMapID())
        if #list == 0 then return false end
        local leftOut, rightOut = "", ""
        for _, candidate in ipairs(list) do
            local gate = C_CurveUtil.EvaluateColorValueFromBoolean(Matches(secretName, candidate.name), 1, 0)
            leftOut = leftOut .. Fragment(gate, candidate.left)
            rightOut = rightOut .. Fragment(gate, candidate.right)
        end
        tip:AddDoubleLine(leftOut, rightOut)
        return true
    end
end
BT.SecretMob = SecretMob

-- Disenchanting (Classic table): results per item level with chance and amount.
-- Green: dust/essence/shard (armor 75 % dust, weapon 75 % essence), blue: shard, purple: shard or nexus crystal.
local DE_MATS = { -- key -> item ID, fallback name German, English (if the game does not know the name yet)
    ["strange-dust"] = { 10940, "Seltsamer Staub", "Strange Dust" },
    ["soul-dust"] = { 11083, "Seelenstaub", "Soul Dust" },
    ["vision-dust"] = { 11137, "Visionenstaub", "Vision Dust" },
    ["dream-dust"] = { 11176, "Traumstaub", "Dream Dust" },
    ["illusion-dust"] = { 16204, "Illusionsstaub", "Illusion Dust" },
    ["lesser-magic-essence"] = { 10938, "Geringe Magieessenz", "Lesser Magic Essence" },
    ["greater-magic-essence"] = { 10939, "Große Magieessenz", "Greater Magic Essence" },
    ["lesser-astral-essence"] = { 10998, "Geringe Astralessenz", "Lesser Astral Essence" },
    ["greater-astral-essence"] = { 11082, "Große Astralessenz", "Greater Astral Essence" },
    ["lesser-mystic-essence"] = { 11134, "Geringe Mystikeressenz", "Lesser Mystic Essence" },
    ["greater-mystic-essence"] = { 11135, "Große Mystikeressenz", "Greater Mystic Essence" },
    ["lesser-nether-essence"] = { 11174, "Geringe Netheressenz", "Lesser Nether Essence" },
    ["greater-nether-essence"] = { 11175, "Große Netheressenz", "Greater Nether Essence" },
    ["lesser-eternal-essence"] = { 16202, "Geringe ewige Essenz", "Lesser Eternal Essence" },
    ["greater-eternal-essence"] = { 16203, "Große ewige Essenz", "Greater Eternal Essence" },
    ["small-glimmering-shard"] = { 10978, "Kleiner gleißender Splitter", "Small Glimmering Shard" },
    ["large-glimmering-shard"] = { 11084, "Großer gleißender Splitter", "Large Glimmering Shard" },
    ["small-glowing-shard"] = { 11138, "Kleiner leuchtender Splitter", "Small Glowing Shard" },
    ["large-glowing-shard"] = { 11139, "Großer leuchtender Splitter", "Large Glowing Shard" },
    ["small-radiant-shard"] = { 11177, "Kleiner strahlender Splitter", "Small Radiant Shard" },
    ["large-radiant-shard"] = { 11178, "Großer strahlender Splitter", "Large Radiant Shard" },
    ["small-brilliant-shard"] = { 14343, "Kleiner glänzender Splitter", "Small Brilliant Shard" },
    ["large-brilliant-shard"] = { 14344, "Großer glänzender Splitter", "Large Brilliant Shard" },
    ["nexus-crystal"] = { 20725, "Nexuskristall", "Nexus Crystal" },
}
-- Green: level from, to, dust {from, to}, essence {from, to}, shard, shares dust/essence/shard (armor)
local DE_GREEN = {
    { 5, 15, "strange-dust", 1, 2, "lesser-magic-essence", 1, 2, nil, 80, 20, 0 },
    { 16, 20, "strange-dust", 2, 3, "greater-magic-essence", 1, 2, "small-glimmering-shard", 75, 20, 5 },
    { 21, 25, "strange-dust", 4, 6, "lesser-astral-essence", 1, 2, "small-glimmering-shard", 75, 15, 10 },
    { 26, 30, "soul-dust", 1, 2, "greater-astral-essence", 1, 2, "large-glimmering-shard", 75, 20, 5 },
    { 31, 35, "soul-dust", 2, 5, "lesser-mystic-essence", 1, 2, "small-glowing-shard", 75, 20, 5 },
    { 36, 40, "vision-dust", 1, 2, "greater-mystic-essence", 1, 2, "large-glowing-shard", 75, 20, 5 },
    { 41, 45, "vision-dust", 2, 5, "lesser-nether-essence", 1, 2, "small-radiant-shard", 75, 20, 5 },
    { 46, 50, "dream-dust", 1, 2, "greater-nether-essence", 1, 2, "large-radiant-shard", 75, 20, 5 },
    { 51, 55, "dream-dust", 2, 5, "lesser-eternal-essence", 1, 2, "small-brilliant-shard", 75, 20, 5 },
    { 56, 60, "illusion-dust", 1, 2, "greater-eternal-essence", 1, 2, "large-brilliant-shard", 75, 20, 5 },
    { 61, 65, "illusion-dust", 2, 5, "greater-eternal-essence", 2, 3, "large-brilliant-shard", 75, 20, 5 },
}
-- Blue: level from, to, shard (always 1 piece)
local DE_BLUE = {
    { 1, 25, "small-glimmering-shard" }, { 26, 30, "large-glimmering-shard" }, { 31, 35, "small-glowing-shard" },
    { 36, 40, "large-glowing-shard" }, { 41, 45, "small-radiant-shard" }, { 46, 50, "large-radiant-shard" },
    { 51, 55, "small-brilliant-shard" }, { 56, 65, "large-brilliant-shard" },
}
-- Purple: level from, to, result, amount from, to
local DE_PURPLE = {
    { 40, 45, "small-radiant-shard", 2, 4 }, { 46, 50, "large-radiant-shard", 2, 4 },
    { 51, 55, "small-brilliant-shard", 2, 4 }, { 56, 60, "nexus-crystal", 1, 1 }, { 61, 94, "nexus-crystal", 1, 2 },
}

-- Items that WoW Forever disenchants differently than Classic (item ID -> result, chance, amount from, to).
-- Source: Wowhead disenchant statistics for Forever.
local DE_ITEM = {
    [271204] = { -- Fleischhakenschlitzer (blue, disenchants like green)
        { "greater-magic-essence", 70, 2, 3 }, { "strange-dust", 25, 3, 4 }, { "small-glimmering-shard", 5, 1, 1 },
    },
}
BT.DE_ITEM = DE_ITEM
local DE_CLASSIC_MAX_ID = 24283 -- highest item ID from Classic; above that are new Forever items

local function DisenchantResults(quality, itemLevel, isWeapon)
    local results = {}
    local function add(key, chance, lo, hi) if key and chance > 0 then results[#results + 1] = { key, chance, lo, hi } end end
    if quality == 2 then
        for _, row in ipairs(DE_GREEN) do
            if itemLevel >= row[1] and itemLevel <= row[2] then
                local dust, essence = row[10], row[11]
                if isWeapon then dust, essence = essence, dust end -- weapons mostly give essence
                add(row[3], dust, row[4], row[5])
                add(row[6], essence, row[7], row[8])
                add(row[9], row[12], 1, 1)
            end
        end
    elseif quality == 3 then
        for _, row in ipairs(DE_BLUE) do
            if itemLevel >= row[1] and itemLevel <= row[2] then add(row[3], 100, 1, 1) end
        end
    elseif quality == 4 then
        for _, row in ipairs(DE_PURPLE) do
            if itemLevel >= row[1] and itemLevel <= row[2] then add(row[3], 100, row[4], row[5]) end
        end
    end
    table.sort(results, function(a, b) return a[2] > b[2] end)
    return results
end
BT.DisenchantResults = DisenchantResults

local function DisenchantName(key)
    if BT.ITEMS[key] then return BT.ItemName(key) end
    local mat = DE_MATS[key]
    local get = C_Item and C_Item.GetItemNameByID
    local ok, name = pcall(get or function() end, mat[1])
    if ok and type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name)) then return name end
    return BT.LOCALE == "deDE" and mat[2] or mat[3]
end

-- Weapons and armor (green and better): all disenchant results with chance and amount, for every
-- disenchantable item. Needed results colored with demand, the others gray.
local function AddDisenchantLines(tip, id)
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not (instant and get) then return end
    local ok, _, _, _, _, _, classID = pcall(instant, id)
    if not ok or (classID ~= 2 and classID ~= 4) then return end -- weapons and armor only
    local ok2, _, _, quality, itemLevel = pcall(get, id)
    if not ok2 or type(quality) ~= "number" or quality < 2 or quality > 4 or type(itemLevel) ~= "number" then return end
    local results = DE_ITEM[id] or DisenchantResults(quality, itemLevel, classID == 2)
    if #results == 0 then return end
    TrackerHeader(tip)
    tip:AddLine(L["Entzaubern ergibt ca.:"], 0.8, 0.8, 0.8)
    if not DE_ITEM[id] and id > DE_CLASSIC_MAX_ID then
        tip:AddLine(L["(Classic-Werte, in Forever evtl. anders)"], 0.6, 0.6, 0.6)
    end
    for _, result in ipairs(results) do
        local tag = DropTag(result)
        local res = BT.result and BT.result[result[1]]
        if not (res and res.need > 0 and NeedLine(tip, result[1], tag)) then
            tip:AddLine(DisenchantName(result[1]) .. " (" .. tag .. ")", 0.6, 0.6, 0.6)
        end
    end
end

local function HookItemTooltips()
    local function OnItem(tip, data)
        if tip ~= GameTooltip and tip ~= ItemRefTooltip then return end
        local id = data and Plain(data.id)
        if not id and tip.GetItem then
            local _, link = tip:GetItem()
            link = Plain(link)
            id = link and tonumber(link:match("item:(%d+)"))
        end
        local key = id and ItemKeyById(id)
        if key then
            AddNeedLines(tip, key)
        elseif id and IsTradeGood(id) then
            -- crafting material that no route needs: say so instead of staying silent
            TrackerHeader(tip)
            tip:AddLine(L["Für keine Route gebraucht"], 0.6, 0.6, 0.6)
        elseif id then
            AddDisenchantLines(tip, id)
        end
    end
    -- Mob tooltips: the game keeps rebuilding them. Lock against reentry, lines only once per content.
    local mobBusy, mobDone = false, false
    local function MobTooltip(tip, data)
        local name, unit, guid
        if TooltipUtil and TooltipUtil.GetDisplayedUnit then
            local ok, n, u, g = pcall(TooltipUtil.GetDisplayedUnit, tip)
            if ok then name, unit, guid = n, u, g end
        end
        if unit == nil or (issecretvalue and issecretvalue(unit)) then
            local ok, _, u = pcall(tip.GetUnit, tip)
            unit = (ok and Plain(u)) or "mouseover"
        end
        if guid == nil then guid = data and data.guid end
        if guid == nil and UnitGUID then guid = UnitGUID(unit) end
        if issecretvalue and issecretvalue(guid) then
            -- protected: only pass the name to safe game functions, never read it ourselves
            if name == nil and UnitName then name = UnitName(unit) end
            local attached = SecretMob.Attach(tip, name)
            local entries = {}
            LevelEntries(unit, entries)
            NeedBlock(tip, entries)
            return "geschützt", attached
        end
        AddMobLines(tip, unit, guid)
        return "lesbar"
    end
    local function OnUnit(tip, data)
        if tip ~= GameTooltip or mobBusy or mobDone then return end
        mobBusy, mobDone = true, true
        local ok, mode, attached = pcall(MobTooltip, tip, data)
        BT.mobDebug = { at = time(), mode = ok and mode or nil, attached = attached, error = not ok and tostring(mode) or nil }
        mobBusy = false
    end
    GameTooltip:HookScript("OnTooltipCleared", function() mobDone = false end)
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnUnit)
    else
        GameTooltip:HookScript("OnTooltipSetUnit", OnUnit)
    end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, OnItem)
    else
        for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
            if tip then tip:HookScript("OnTooltipSetItem", function(self) OnItem(self) end) end
        end
    end

    -- Nodes in the world: if the tooltip stays open when moving from one node to the next, no
    -- OnShow comes anymore, only new content. Therefore also check after each content update (TooltipDataProcessor);
    -- nodeDone prevents duplicate lines and is reset with each new content.
    local nodeDone = false
    local function AddNodeLines(tip, name, fromShow)
        if nodeDone or not BT.result then return end
        if tip.GetItem and tip:GetItem() then return end
        if tip.GetUnit and tip:GetUnit() then return end
        local owner = tip.GetOwner and tip:GetOwner()
        if owner and window and owner.GetParent and owner:GetParent() == window.content then return end -- own window
        local line = _G.GameTooltipTextLeft1
        local text = Plain(name) or (line and Plain(line:GetText()))
        local list = text and ItemsOfNode(text)
        if not list then return end
        nodeDone = true
        if BT.NoteNodeSeen then BT.NoteNodeSeen(text) end -- for learning the node location while gathering
        local any = false
        for _, entry in ipairs(list) do
            local res = BT.result[entry.key]
            if res and res.need > 0 then
                if not any then TrackerHeader(tip) any = true end
                local state = res.missing > 0 and ("|cffff6666" .. L["fehlt %s"]:format(BT.Format(res.missing)) .. "|r") or ("|cff33cc33" .. L["genug"] .. "|r")
                tip:AddDoubleLine(BT.ItemName(entry.key), state .. " |cff999999(" .. BT.Format(res.have) .. "/" .. BT.Format(res.need) .. ")|r", 1, 1, 1, 1, 1, 1)
            end
        end
        if not any then TrackerHeader(tip) end
        local gathered = false
        for _, entry in ipairs(list) do
            if not gathered and GATHER_REQ and (GATHER_REQ.herbalism[entry.key] or GATHER_REQ.mining[entry.key]) then
                gathered = GatherLine(tip, entry.key)
            end
        end
        if not any and not gathered then tip:AddLine(L["Wird nicht mehr gebraucht"], 0.6, 0.6, 0.6) end
        tip:AddLine(" ") -- spacing to the lines of other addons (AllTheThings, Questie ...) below
        -- adjust size only on the OnShow path; while processing the content the game does it itself
        if fromShow then tip:Show() end
    end
    GameTooltip:HookScript("OnTooltipCleared", function() nodeDone = false end)
    GameTooltip:HookScript("OnShow", function(tip) AddNodeLines(tip, nil, true) end)
    local kind = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
        and (TooltipDataProcessor.AllTypes or (Enum and Enum.TooltipDataType and Enum.TooltipDataType.Object))
    if kind then
        TooltipDataProcessor.AddTooltipPostCall(kind, function(tip, data)
            if tip ~= GameTooltip then return end
            local first = data and data.lines and data.lines[1]
            AddNodeLines(tip, first and first.leftText)
        end)
    end
end

-- Inserts the description of the active waypoint as plain text after its chat link.
local function IsWaypointLink(text, wp)
    for mapID, x, y in text:gmatch("worldmap:(%d+):(%d+):(%d+)") do
        if tonumber(mapID) == wp.m and math.abs(tonumber(x) - wp.x * 100) <= 30 and math.abs(tonumber(y) - wp.y * 100) <= 30 then
            return true
        end
    end
    local ok, link = pcall(C_Map.GetUserWaypointHyperlink or function() end)
    return ok and link ~= nil and text:find(link, 1, true) ~= nil
end

local handledLink = setmetatable({}, { __mode = "k" }) -- per chat line: this link has already been extended
local chatInfo = { boxes = 0 }

local function CheckChatBox(box, source)
    local text = box:GetText() or ""
    if not text:find("worldmap:", 1, true) then
        handledLink[box] = nil
        return
    end
    chatInfo.source, chatInfo.text = source, text
    local wp = BT.ActiveWaypoint()
    if not wp then
        chatInfo.result = "kein aktiver Wegpunkt"
    elseif not IsWaypointLink(text, wp) then
        chatInfo.result = "Link passt nicht zu " .. wp.m .. " " .. wp.x .. " " .. wp.y
    elseif handledLink[box] then
        chatInfo.result = "bereits ergänzt"
    else
        handledLink[box] = true -- stays set as long as the link is there: manually deleted text does not come back
        local description = wp.name .. (wp.note and (" - " .. wp.note) or "")
        if text:find(description, 1, true) or #text + #description + 1 > 250 then
            chatInfo.result = "Text schon da oder zu lang"
            return
        end
        chatInfo.result = "ergänzt"
        C_Timer.After(0, function() -- only once inserting the link is completely done
            local now = box:GetText() or ""
            if now:find("worldmap:", 1, true) and not now:find(description, 1, true) then box:Insert(" " .. description) end
        end)
    end
end

local function ActiveChatBox()
    local get = (ChatFrameUtil and ChatFrameUtil.GetActiveWindow) or ChatEdit_GetActiveWindow
    return get and get() or nil
end

local function CheckActiveBox()
    local box = ActiveChatBox()
    if box then CheckChatBox(box, "Link-Funktion") end
end

local function HookChatBoxes()
    local seen = {}
    for index = 1, NUM_CHAT_WINDOWS or 10 do
        local frame = _G["ChatFrame" .. index]
        local box = _G["ChatFrame" .. index .. "EditBox"] or (frame and frame.editBox)
        if type(box) == "table" and box.HookScript and not seen[box] then
            seen[box] = true
            chatInfo.boxes = chatInfo.boxes + 1
            box:HookScript("OnTextChanged", function(self) CheckChatBox(self, "Chatzeile") end)
        end
    end
    if ChatFrameUtil then
        for _, name in ipairs({ "InsertLink", "OpenChat" }) do
            if ChatFrameUtil[name] then hooksecurefunc(ChatFrameUtil, name, CheckActiveBox) end
        end
    end
    for _, name in ipairs({ "ChatEdit_InsertLink", "ChatFrame_OpenChat" }) do
        if _G[name] then hooksecurefunc(name, CheckActiveBox) end
    end
end

-- /berufe mobdebug: shows what the mob tooltip sees about the mob under the mouse.
local function DebugValue(value)
    if issecretvalue and issecretvalue(value) then return "|cffff6666geschützt|r" end
    return tostring(value)
end
function BT.PrintMobDebug()
    local tag = "|cffffcc00BerufeTracker:|r "
    local unit = "mouseover"
    print(tag .. "mouseover vorhanden: " .. DebugValue(UnitExists and UnitExists(unit)))
    if not (UnitExists and UnitExists(unit)) then
        print(tag .. "Maus über einen Gegner halten und /berufe mobdebug per Tastenkürzel oder Makro ausführen.")
    end
    print(tag .. "Spieler: " .. DebugValue(UnitIsPlayer and UnitIsPlayer(unit)) .. ", angreifbar: " .. DebugValue(UnitCanAttack and UnitCanAttack("player", unit)))
    local guid = UnitGUID and UnitGUID(unit)
    print(tag .. "GUID: " .. DebugValue(guid) .. ", Stufe: " .. DebugValue(UnitLevel and UnitLevel(unit)) .. ", Typ: " .. DebugValue(UnitCreatureType and UnitCreatureType(unit)))
    local plainGuid = Plain(guid)
    local npcID = type(plainGuid) == "string" and tonumber(plainGuid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    local drops = npcID and BT.MOB_DROPS and BT.MOB_DROPS[npcID]
    local names = {}
    for index, drop in ipairs(drops or {}) do names[index] = drop[1] .. " " .. DropTag(drop) end
    print(tag .. "NPC-ID: " .. tostring(npcID) .. ", Beute-Einträge: " .. (#names > 0 and table.concat(names, ", ") or "-"))
    print(tag .. "Wildtier: " .. tostring(IsCreatureType(unit, 1)) .. ", Humanoid: " .. tostring(IsCreatureType(unit, 7)))
    local info = BT.mobDebug
    print(tag .. "Sichere Namensauswahl verfügbar: " .. tostring(SecretMob.CanSelect() and true or false))
    local mapID, raw = CurrentMapID()
    print(tag .. "Karte gerade: " .. (raw == nil and "leer" or DebugValue(raw)) .. ", gemerkt: " .. tostring(mapID))
    local maps = {}
    for m in pairs(mapID and SecretMob.MapChain(mapID) or {}) do maps[#maps + 1] = m end
    local list = SecretMob.Candidates(mapID)
    print(tag .. "Karten: " .. (#maps > 0 and table.concat(maps, ", ") or "alle (keine bekannt)") .. ", Beute-Gegner: " .. tostring(SecretMob.cache.mobsHere) .. ", davon mit benötigter Beute: " .. #list)
    for index = 1, math.min(#list, 5) do print(tag .. "   " .. list[index].name) end
    print(tag .. "Letzter Gegner-Tooltip: " .. (info and ("vor " .. (time() - info.at) .. " s, GUID " .. tostring(info.mode) .. ", Block angehängt: " .. tostring(info.attached) .. ", Fehler: " .. tostring(info.error or "keiner")) or "noch keiner"))
end

function BT.PrintChatDebug()
    local wp = BT.ActiveWaypoint()
    local tag = "|cffffcc00BerufeTracker:|r "
    print(tag .. "Chatzeilen: " .. chatInfo.boxes .. ", Wegpunkt: " .. (wp and (wp.name .. " " .. wp.m .. " " .. wp.x .. " " .. wp.y) or "keiner"))
    local ok, link = pcall(C_Map.GetUserWaypointHyperlink or function() end)
    print(tag .. "Spiel-Link: " .. tostring(ok and link or "-"):gsub("|", "||"))
    print(tag .. "Zuletzt: " .. tostring(chatInfo.result or "noch kein Karten-Link gesehen") .. " (" .. tostring(chatInfo.source or "-") .. ")")
    print(tag .. "Text: " .. tostring(chatInfo.text or "-"):gsub("|", "||"))
end


-- ===== Game profession window: mark recipes of the active route =====
-- Open steps of the active route of all professions, findable via the crafted item ("#ID") or the name.
-- The first open step of a profession is the current one.
local routeIndex, routeIndexKey = {}, nil
local function NormalizeName(text) return (tostring(text):lower():gsub("[%p%s]", "")) end

function BT.RouteRecipeIndex()
    local key = tostring(BT.solveStamp) .. "|" .. tostring(BT.planVersion)
    if routeIndexKey == key then return routeIndex end
    local index = {}
    for _, prof in ipairs(BT.PROFS) do
        if not BT.db.opt.off[prof.key] then
            local current = true
            for _, step in ipairs(BT.GuideSteps(prof)) do
                local open = not step.lump and BT.StepRemaining(step, prof.key) or 0
                if open > 0 then
                    local entry = { step = step, prof = prof, open = open, current = current }
                    if current then
                        local guide = BT.ActiveGuide(prof)
                        entry.guide = guide and guide.title
                    end
                    current = false
                    for _, alias in ipairs(step.aliases or {}) do
                        if not index[alias] then index[alias] = entry end
                    end
                end
            end
        end
    end
    routeIndex, routeIndexKey = index, key
    return index
end

-- Route entry for a recipe of the profession window (via the crafted item, otherwise the name).
function BT.RouteRecipeInfo(name, outputID)
    local index = BT.RouteRecipeIndex()
    return (outputID and index["#" .. outputID]) or (name and index[NormalizeName(name)]) or nil
end

-- Tooltip lines: route section and per material demand, stock and where it is.
function BT.AddRouteRecipeLines(tip, entry)
    local step = entry.step
    -- blank line only as a separator if the tooltip already has content (own tooltip starts directly with the title)
    local lines = tip.NumLines and tip:NumLines()
    if type(lines) ~= "number" or lines > 0 then tip:AddLine(" ") end
    tip:AddLine("BerufeTracker |cff999999(" .. BT.FilterLabel() .. ")|r", 1, 0.82, 0)
    if entry.current and entry.guide then
        tip:AddLine(L["Empfohlen als Nächstes laut Guide: %s"]:format(entry.guide), 0.4, 1, 0.4, true)
        tip:AddLine(" ")
    end
    tip:AddDoubleLine((entry.current and L["Aktueller Routen-Schritt"] or L["Späterer Routen-Schritt"]) .. " " .. step.f .. "-" .. step.t,
        L["%s× offen"]:format(BT.Format(entry.open)), 1, 1, 1, 1, 0.82, 0)
    for _, reagent in ipairs(step.r) do
        local key, per = reagent[1], reagent[2]
        local need = per * entry.open
        local have = (BT.totals and BT.totals[key]) or 0
        local color = have >= need and "|cff33cc33" or "|cffff6666"
        tip:AddDoubleLine("  " .. BT.ItemName(key), color .. BT.Format(have) .. "/" .. BT.Format(need) .. "|r", 1, 1, 1, 1, 1, 1)
        local owners = {}
        for id, count in pairs((BT.byChar or {})[key] or {}) do
            if count > 0 then owners[#owners + 1] = { id = id, count = count } end
        end
        table.sort(owners, function(a, b) return a.count > b.count end)
        for i = 1, math.min(3, #owners) do
            local who = owners[i].id == BT.me and ("|cffffd100" .. owners[i].id .. "|r") or owners[i].id
            tip:AddDoubleLine("     " .. who, BT.Format(owners[i].count), 0.7, 0.7, 0.7, 0.7, 0.7, 0.7)
        end
    end
end

-- Crafted item of a recipe (cached, the query is not exactly cheap).
local outputCache = {}
local function RecipeOutput(recipeID)
    if not recipeID then return nil end
    if outputCache[recipeID] ~= nil then return outputCache[recipeID] or nil end
    local ui = C_TradeSkillUI
    local out = false
    if ui and ui.GetRecipeSchematic then
        local ok, schematic = pcall(ui.GetRecipeSchematic, recipeID, false)
        if ok and type(schematic) == "table" and schematic.outputItemID then out = schematic.outputItemID end
    end
    outputCache[recipeID] = out
    return out or nil
end

local profHook = { hooked = false, rows = 0, marked = 0 }

local function RecipeRowEnter(self, owner)
    profHook.enter = (profHook.enter or 0) + 1
    local entry = rawget(self, "btEntry")
    if not entry then return end
    owner = owner or self
    local now = GetTime and GetTime() or 0
    if rawget(self, "btEnterAt") == now and GameTooltip:IsOwned(owner) then return end -- already from the other place
    self.btEnterAt = now
    if not GameTooltip:IsOwned(owner) then GameTooltip:SetOwner(owner, "ANCHOR_RIGHT") end
    BT.AddRouteRecipeLines(GameTooltip, entry)
    GameTooltip:Show()
    profHook.shown = (profHook.shown or 0) + 1
end

local function RecipeRowLeave(self, owner)
    if rawget(self, "btEntry") and GameTooltip:IsOwned(owner or self) then GameTooltip:Hide() end
end

-- Hover without an own frame over the row (a frame would have swallowed the clicks, the row would no longer be
-- craftable): a watcher only checks whether the mouse is over a marked row (right of the arrows for
-- the skill chance, which have their own tooltip), and then shows the tooltip. Runs only with the profession window open.
local HOVER_LEFT = 22
local watched = setmetatable({}, { __mode = "k" }) -- marked rows
local hoverRow, watcher

local function RowHovered(row)
    if not (rawget(row, "btEntry") and row:IsVisible()) then return false end
    local over
    if MouseIsOver then over = MouseIsOver(row) elseif row.IsMouseOver then over = row:IsMouseOver() end
    if not over then return false end
    profHook.over = (profHook.over or 0) + 1
    local left, scale = row:GetLeft(), row:GetEffectiveScale()
    local x = GetCursorPosition and GetCursorPosition()
    if type(left) ~= "number" or type(x) ~= "number" or type(scale) ~= "number" or scale <= 0 then return true end
    return x / scale >= left + HOVER_LEFT
end

function BT.ProfHoverCheck()
    local found
    for row in pairs(watched) do
        if RowHovered(row) then found = row break end
    end
    if found == hoverRow then return end
    if hoverRow and GameTooltip:IsOwned(hoverRow) then GameTooltip:Hide() end
    hoverRow = found
    if found then RecipeRowEnter(found) end
end

local function EnsureHoverWatcher()
    if watcher then return end
    watcher = CreateFrame("Frame")
    local elapsed = 0
    watcher:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + (dt or 0)
        if elapsed < 0.05 then return end
        elapsed = 0
        profHook.ticks = (profHook.ticks or 0) + 1
        if not (ProfessionsFrame and ProfessionsFrame:IsVisible()) then
            if hoverRow then BT.ProfHoverCheck() end
            return
        end
        if next(watched) or hoverRow then BT.ProfHoverCheck() end
    end)
end

-- A row of the recipe list: the current recommendation gets a thin gold border, a slightly
-- tinted background and the open count on the right.
local function DecorateRecipeRow(frame, node)
    local data = node and node.GetData and node:GetData()
    local info = type(data) == "table" and data.recipeInfo
    if not rawget(frame, "btBar") then
        frame.btBg = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
        frame.btBg:SetPoint("TOPLEFT", 0, 0)
        frame.btBg:SetPoint("BOTTOMRIGHT", 0, 0)
        frame.btBg:SetColorTexture(1, 0.82, 0, 0.12)
        local edges = {}
        local function Edge(a, b, horizontal)
            local tex = frame:CreateTexture(nil, "OVERLAY")
            tex:SetColorTexture(1, 0.82, 0, 0.8)
            tex:SetPoint(a, 0, 0)
            tex:SetPoint(b, 0, 0)
            if horizontal then tex:SetHeight(1) else tex:SetWidth(1) end
            edges[#edges + 1] = tex
            return tex
        end
        frame.btBar = Edge("TOPLEFT", "BOTTOMLEFT", false) -- left edge
        Edge("TOPRIGHT", "BOTTOMRIGHT", false)
        Edge("TOPLEFT", "TOPRIGHT", true)
        Edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
        frame.btEdges = edges
        frame.btText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        frame.btText:SetPoint("RIGHT", -4, 0)
    end
    -- Tooltip: the game partly resets the hover scripts of the rows (reused rows); therefore hook into the
    -- row's method (OnEnter/OnLeave from the mixin) and additionally the script, duplicates are caught.
    if not rawget(frame, "btHooked") then
        frame.btHooked = true
        local onEnter, onLeave = rawget(frame, "OnEnter"), rawget(frame, "OnLeave")
        local function Enter(self) RecipeRowEnter(self) end -- do not take further arguments (e.g. motion) as owner
        local function Leave(self) RecipeRowLeave(self) end
        if hooksecurefunc and type(onEnter) == "function" then pcall(hooksecurefunc, frame, "OnEnter", Enter) end
        if hooksecurefunc and type(onLeave) == "function" then pcall(hooksecurefunc, frame, "OnLeave", Leave) end
        frame:HookScript("OnEnter", Enter)
        frame:HookScript("OnLeave", Leave)
        EnsureHoverWatcher()
    end
    profHook.rows = profHook.rows + 1
    local entry = type(info) == "table" and BT.RouteRecipeInfo(info.name, RecipeOutput(info.recipeID)) or nil
    if entry and not entry.current then entry = nil end -- mark only the current recommendation
    frame.btEntry = entry
    if entry then
        profHook.marked = profHook.marked + 1
        frame.btText:SetText("|cffffd100" .. BT.Format(entry.open) .. "×|r")
        for _, edge in ipairs(frame.btEdges) do edge:Show() end
        frame.btBg:Show()
        frame.btText:Show()
        watched[frame] = true
    else
        watched[frame] = nil
        for _, edge in ipairs(frame.btEdges) do edge:Hide() end
        frame.btBg:Hide()
        frame.btText:Hide()
    end
end

local function RecipeScrollBox()
    local page = type(ProfessionsFrame) == "table" and ProfessionsFrame.CraftingPage
    local list = type(page) == "table" and page.RecipeList
    local box = type(list) == "table" and list.ScrollBox
    return type(box) == "table" and box or nil
end

-- Re-mark all visible rows (e.g. after a new route).
function BT.RefreshProfessionMarks()
    local box = RecipeScrollBox()
    if not (box and box.ForEachFrame and box.IsVisible and box:IsVisible()) then return end
    pcall(box.ForEachFrame, box, function(frame)
        local node = frame.GetElementData and frame:GetElementData()
        pcall(DecorateRecipeRow, frame, node)
    end)
end

local function HookProfessions()
    if profHook.hooked then return true end
    local box = RecipeScrollBox()
    if not (box and ScrollUtil and ScrollUtil.AddInitializedFrameCallback) then return false end
    local ok = pcall(ScrollUtil.AddInitializedFrameCallback, box, function(_, frame, node)
        local done, err = pcall(DecorateRecipeRow, frame, node)
        if not done then profHook.error = tostring(err) end
    end, profHook, true)
    profHook.hooked = ok
    return ok
end

-- Tab at the profession window (like ATT): several addons share the side bar ProfessionsFrameTabSideBar
-- (ATT creates it; whoever comes first creates it). Click docks the BerufeTracker window to the right of the profession window,
-- shows the route and expands the open profession; a second click or closing the profession window releases it.
local profTab, docked, dockSaved
local function OpenProfessionKey()
    if C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo then
        local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
        if ok and type(info) == "table" then
            local id = Plain(info.professionID)
            if id and BT.SKILL_LINES[id] then return BT.SKILL_LINES[id] end
            local name = Plain(info.professionName)
            if type(name) == "string" and BT.PROF_BY_NAME[name:lower()] then return BT.PROF_BY_NAME[name:lower()] end
        end
    end
    if GetTradeSkillLine then
        local ok, name = pcall(GetTradeSkillLine)
        name = ok and Plain(name)
        if type(name) == "string" then return BT.PROF_BY_NAME[name:lower()] end
    end
end
local function ATTLoaded()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return loaded ~= nil and select(2, pcall(loaded, "AllTheThings")) == true
end
-- BerufeTracker creates the shared bar right away on opening (ATT reuses an existing bar, that is
-- intended; ATT often creates its tab only when a profession is clicked - then our tab moves down).
local attGiveUp = true
local function SideBar()
    if not ProfessionsFrame then return nil end
    -- With ATT: ATT builds the bar itself on first opening (aligning the Forever profession icons to it);
    -- if it is created beforehand, the ATT tab does not appear. So wait until ATT has created it.
    if not _G.ProfessionsFrameTabSideBar and ATTLoaded() and not attGiveUp then return nil end
    if not _G.ProfessionsFrameTabSideBar then
        local bar = CreateFrame("Frame", nil, ProfessionsFrame)
        bar:SetWidth(1)
        bar:SetPoint("TOPLEFT", ProfessionsFrame, "TOPRIGHT")
        bar:SetPoint("BOTTOMLEFT", ProfessionsFrame, "BOTTOMRIGHT")
        bar.Tabs, bar.selTab = {}, 0
        _G.ProfessionsFrameTabSideBar = bar
    end
    local bar = _G.ProfessionsFrameTabSideBar
    bar.Tabs = bar.Tabs or {}
    return bar
end
local function TabIndex(bar)
    for i, t in ipairs(bar.Tabs) do if t == profTab then return i end end
end
local function SetDocked(on)
    local bar = SideBar()
    if not (bar and profTab and window) or (docked or false) == on then return end
    docked = on
    if profTab.SetChecked then pcall(profTab.SetChecked, profTab, on) end
    if on then
        -- close other tabs of the bar (e.g. ATT), as the shared bar intends
        local mine = TabIndex(bar)
        for i, other in ipairs(bar.Tabs) do
            if bar.selTab == i and other ~= profTab then
                local script = other:GetScript("OnMouseUp")
                if script then pcall(script, other) end
            end
        end
        bar.selTab = mine or 0
        dockSaved = {}
        local points = window.GetNumPoints and window:GetNumPoints()
        for i = 1, (type(points) == "number" and points or 0) do dockSaved[i] = { window:GetPoint(i) } end
        window:ClearAllPoints()
        window:SetPoint("TOPLEFT", ProfessionsFrame, "TOPRIGHT", 0, 0)
        tab = ROUTE
        local key = OpenProfessionKey()
        if key then expanded[key] = true end
        window:Show()
        BT.RefreshUI()
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", window, "TOPRIGHT")
        bar:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT")
    else
        if bar.selTab == TabIndex(bar) then bar.selTab = 0 end
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", ProfessionsFrame, "TOPRIGHT")
        bar:SetPoint("BOTTOMLEFT", ProfessionsFrame, "BOTTOMRIGHT")
        window:Hide()
        if dockSaved and #dockSaved > 0 then
            window:ClearAllPoints()
            for _, point in ipairs(dockSaved) do window:SetPoint(unpack(point)) end
        end
        dockSaved = nil
    end
end
BT.SetProfessionsDocked = SetDocked

-- position of a frame (nil if the game does not return a number)
local function Edge(frame, method)
    local fn = type(frame) == "table" and frame[method]
    if type(fn) ~= "function" then return nil end
    local ok, value = pcall(fn, frame)
    return ok and type(value) == "number" and value or nil
end

-- Below the lowest visible tab of the bar (WoW Forever profession icons, ATT ...)
local function PlaceProfTab()
    local bar = SideBar()
    if not (bar and profTab) then return end
    local candidates = {}
    for _, n in ipairs({ "Overview", 1, 2, 3, 4, 5, 6, 7 }) do
        local f = ProfessionsFrame["Professions" .. n .. "Tab"]
        if type(f) == "table" then candidates[#candidates + 1] = f end
    end
    for _, other in ipairs(bar.Tabs) do if other ~= profTab and type(other) == "table" then candidates[#candidates + 1] = other end end
    -- WoW Forever: free slots = hidden profession icons. ATT always takes the first free slot (even if its
    -- tab is created later); other addon tabs of the bar one more each. We take the slot after that.
    local free = {}
    for _, n in ipairs({ "Overview", 1, 2, 3, 4, 5, 6, 7 }) do
        local f = ProfessionsFrame["Professions" .. n .. "Tab"]
        if type(f) == "table" and f.IsShown and not f:IsShown() then free[#free + 1] = f end
    end
    local others = 0
    for _, other in ipairs(bar.Tabs) do if other ~= profTab and type(other) == "table" then others = others + 1 end end
    -- only actually existing tabs occupy slots (if ATT's tab comes later, the watcher moves us)
    local reserved = others
    local slot = free[reserved + 1]
    if slot then
        profTab:ClearAllPoints()
        profTab:SetPoint("TOPLEFT", slot)
        return
    end
    local lowest, gap = nil, 4
    local t1, t2 = ProfessionsFrame.Professions1Tab, ProfessionsFrame.Professions2Tab
    if Edge(t1, "GetBottom") and Edge(t2, "GetTop") then gap = math.max(0, math.min(20, Edge(t1, "GetBottom") - Edge(t2, "GetTop"))) end
    for _, f in ipairs(candidates) do
        local bottom = f.IsShown and f:IsShown() and Edge(f, "GetBottom")
        if bottom and (not lowest or bottom < Edge(lowest, "GetBottom")) then lowest = f end
    end
    profTab:ClearAllPoints()
    if lowest then
        profTab:SetPoint("TOPLEFT", lowest, "BOTTOMLEFT", 0, -gap)
    else
        profTab:SetPoint("TOPLEFT", bar, "TOPRIGHT", -2, -52)
    end
end

-- secure the entry in the bar and update the position (see watcher in CreateProfTab)
function BT.SetProfessionsTabGiveUp(v) attGiveUp = v end -- for tests
function BT.KeepProfessionsTab()
    local current = SideBar()
    if not (current and profTab) then return end
    if not TabIndex(current) then
        current.Tabs[#current.Tabs + 1] = profTab
        if profTab:GetParent() ~= current then profTab:SetParent(current) end
    end
    PlaceProfTab()
end

local function CreateProfTab()
    if profTab then
        -- bar newly created (e.g. by another addon): register there
        local bar = SideBar()
        if bar and not TabIndex(bar) then
            bar.Tabs[#bar.Tabs + 1] = profTab
            profTab:SetParent(bar)
            PlaceProfTab()
        end
        return true
    end
    local bar = SideBar()
    if not bar then return false end
    local ok, frame = pcall(CreateFrame, "Frame", "BerufeTracker_ProfessionsTab", bar, "QuestLogTabButtonTemplate")
    if not ok or not frame then
        frame = CreateFrame("Button", "BerufeTracker_ProfessionsTab", bar)
        frame:SetSize(32, 32)
        frame.Icon = frame:CreateTexture(nil, "ARTWORK")
        frame.Icon:SetPoint("CENTER")
    end
    profTab = frame
    profTab.tooltipText = "BerufeTracker"
    if profTab.Icon then
        profTab.Icon:SetTexture("Interface\\Icons\\Trade_BlackSmithing")
        profTab.Icon:SetSize(24, 24)
        if profTab.Icon.SetTexCoord then profTab.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    end
    local function Toggle() SetDocked(not docked) end
    if profTab.SetCustomOnMouseUpHandler then
        profTab:SetCustomOnMouseUpHandler(Toggle)
    else
        profTab:SetScript("OnMouseUp", Toggle)
    end
    if not profTab.SetCustomOnMouseUpHandler or not profTab:GetScript("OnEnter") then
        profTab:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine("BerufeTracker")
            GameTooltip:AddLine(L["Route dieses Berufs neben dem Berufsfenster"], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        profTab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    if profTab.SetChecked then pcall(profTab.SetChecked, profTab, false) end
    bar.Tabs[#bar.Tabs + 1] = profTab
    ProfessionsFrame:HookScript("OnShow", PlaceProfTab)
    -- ATT sometimes creates its tab only after opening and writes it hard into slot 1 of the bar (overwriting
    -- another entry there): as long as the profession window is open, re-register every 0.5 s and move below the
    -- lowest other tab so nothing overlaps
    local keeper = CreateFrame("Frame", nil, ProfessionsFrame)
    local wait = 0
    keeper:SetScript("OnUpdate", function(_, delta)
        wait = wait + (delta or 0)
        if wait < 0.5 then return end
        wait = 0
        pcall(BT.KeepProfessionsTab)
    end)
    ProfessionsFrame:HookScript("OnHide", function() SetDocked(false) end)
    window:HookScript("OnHide", function() if docked then SetDocked(false) end end)
    PlaceProfTab()
    return true
end
BT.CreateProfessionsTab = CreateProfTab

-- create the tab as soon as the bar exists (with ATT only after it is built): on opening and again shortly after
local retryHooked
local function TryProfTab()
    if not ProfessionsFrame then return end
    pcall(CreateProfTab)
    if not retryHooked and ProfessionsFrame.HookScript then
        retryHooked = true
        ProfessionsFrame:HookScript("OnShow", function()
            if profTab then return end
            pcall(CreateProfTab)
            if C_Timer and C_Timer.After then
                for _, delay in ipairs({ 0.2, 1 }) do C_Timer.After(delay, function() if not profTab then pcall(CreateProfTab) end end) end
            end
        end)
    end
end

function BT.InitProfessionsHook()
    TryProfTab()
    if HookProfessions() and profTab then return end
    -- The profession window is loaded on demand only
    local loader = CreateFrame("Frame")
    loader:RegisterEvent("ADDON_LOADED")
    loader:RegisterEvent("TRADE_SKILL_SHOW")
    loader:SetScript("OnEvent", function(self)
        TryProfTab()
        if HookProfessions() and profTab then
            self:UnregisterAllEvents()
            BT.RefreshProfessionMarks()
        end
    end)
end

function BT.PrintProfessionDebug()
    local tag = "|cffffcc00BerufeTracker:|r "
    print(tag .. "Berufsfenster gefunden: " .. tostring(RecipeScrollBox() ~= nil) .. ", Haken gesetzt: " .. tostring(profHook.hooked))
    print(tag .. "Zeilen geprüft: " .. profHook.rows .. ", markiert: " .. profHook.marked .. (profHook.error and (", Fehler: " .. profHook.error) or ""))
    local nWatched = 0
    for _ in pairs(watched) do nWatched = nWatched + 1 end
    print(tag .. "Wächter: " .. tostring(watcher ~= nil) .. ", Prüfungen: " .. (profHook.ticks or 0) .. ", markierte Zeilen: " .. nWatched
        .. ", Maus über Zeile: " .. (profHook.over or 0) .. ", MouseIsOver: " .. tostring(MouseIsOver ~= nil))
    print(tag .. "Hover erkannt: " .. (profHook.enter or 0) .. ", Tooltip gezeigt: " .. (profHook.shown or 0))
    local count = 0
    for _ in pairs(BT.RouteRecipeIndex()) do count = count + 1 end
    print(tag .. "Offene Routen-Rezepte (Namen und Item-IDs): " .. count)
    local bar = _G.ProfessionsFrameTabSideBar
    local others = {}
    for i, other in ipairs(bar and bar.Tabs or {}) do
        if other ~= profTab then others[#others + 1] = i .. (other.IsShown and other:IsShown() and "" or " (versteckt)") end
    end
    print(tag .. "Seitenleiste: " .. tostring(bar ~= nil) .. ", ATT geladen: " .. tostring(ATTLoaded()) .. ", unser Reiter: "
        .. tostring(profTab ~= nil) .. (bar and profTab and (" auf Platz " .. (TabIndex(bar) or "-")) or "")
        .. ", andere Reiter: " .. (#others > 0 and table.concat(others, ", ") or "keine"))
end

function BT.InitUI()
    CreateWindow()
    CreateMinimapButton()
    CreateWaypointLabel()
    HookWaypointTooltip()
    HookItemTooltips()
    HookChatBoxes()
    BT.InitProfessionsHook()
    EnsureMapLabel()
    if not mapLabel then -- the world map is partly loaded on demand only
        local loader = CreateFrame("Frame")
        loader:RegisterEvent("ADDON_LOADED")
        loader:SetScript("OnEvent", function(self, _, name)
            if name == "Blizzard_WorldMap" then
                EnsureMapLabel()
                self:UnregisterAllEvents()
            end
        end)
    end
    C_Timer.After(2, BT.ShowWaypointLabel) -- after a reload the waypoint is known only somewhat later
end
