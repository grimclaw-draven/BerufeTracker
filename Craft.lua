-- BerufeTracker - craft by click
--
-- Click on a route step or a craftable material:
--   * Recipe learned (logged-in character): open the profession window, select the recipe, enter the amount (at most
--     as many as can be crafted right now; at least 1)
--   * Recipe missing: waypoint to the nearest vendor of the recipe item (BT.RECIPE_VENDORS from RecipeVendors.lua) or to
--     the trainer of the matching rank; each further click to the next one
-- Everything guarded: the profession window belongs to a load-on-demand Blizzard addon and differs between game
-- versions; whatever is missing is skipped.
local _, BT = ...
local L = BT.L

local function Plain(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

local SKILL_LINE = {}
for id, key in pairs(BT.SKILL_LINES or {}) do SKILL_LINE[key] = id end

-- Mining smelting is not part of BT.ALLREC (gathering professions are left out of the computed guides), so clicks on
-- bars need their own templates. Spell, output item and colors from the Forever game data (SkillLineAbility 186);
-- l = learnable from (Classic trainer levels, Forever-only bars: their yellow level), y = yellow, g = gray.
-- auto = learned automatically with Mining.
local SMELTING = {
    { en = "Copper Bar", spell = 2657, item = 2840, l = 1, y = 25, g = 70, auto = true },
    { en = "Tin Bar", spell = 3304, item = 3576, l = 65, y = 65, g = 75 },
    { en = "Bronze Bar", spell = 2659, item = 2841, l = 65, y = 65, g = 115 },
    { en = "Silver Bar", spell = 2658, item = 2842, l = 75, y = 100, g = 125 },
    { en = "Iron Bar", spell = 3307, item = 3575, l = 125, y = 130, g = 140 },
    { en = "Gold Bar", spell = 3308, item = 3577, l = 155, y = 170, g = 185 },
    { en = "Steel Bar", spell = 3569, item = 3859, l = 165, y = 165, g = 165 },
    { en = "Mithril Bar", spell = 10097, item = 3860, l = 175, y = 175, g = 175 },
    { en = "Truesilver Bar", spell = 10098, item = 6037, l = 230, y = 230, g = 230 },
    { en = "Dark Iron Bar", spell = 14891, item = 11371, l = 230, y = 230, g = 230 },
    { en = "Thorium Bar", spell = 16153, item = 12359, l = 250, y = 250, g = 250 },
    { en = "Azerothium Bar", spell = 1249637, item = 249726, l = 275, y = 275, g = 275 },
    { en = "Elementium Bar", spell = 22967, item = 17771, l = 300, y = 310, g = 320 },
    { en = "Heavy Thorium Bar", spell = 1306126, item = 251291, l = 300, y = 300, g = 315 },
    { en = "Obsidian-Infused Thorium Bar", spell = 1213638, item = 234003, l = 315, y = 315, g = 330 },
}
for _, tpl in ipairs(SMELTING) do
    tpl.smelt = true
    tpl.aliases = { "#" .. tpl.item, (tpl.en:lower():gsub("[%p%s]", "")) }
end
BT.SMELTING = SMELTING

-- Recipes no data source names a teacher for, taken by hand from Wowhead's "Taught by" tab (Forever section,
-- checked 2026-12-17). Strange Child has no fixed position (Wowhead: Eastern Kingdoms), so no waypoint for it.
local DISCOLORED_TEACHERS = {
    { id = 1937, n = "Apothecary Renferrel", de = "Apotheker Renferrel", f = "H", m = 1421, x = 42.8, y = 40.9 },
    { n = "Strange Child", de = "Seltsames Kind", f = "AH", m = 13, nowhere = true },
}
BT.RECIPE_TEACHERS = {
    ["Lesser Discolored Healing Potion"] = DISCOLORED_TEACHERS,
    ["Discolored Healing Potion"] = DISCOLORED_TEACHERS,
    ["Greater Discolored Healing Potion"] = DISCOLORED_TEACHERS,
    ["Superior Discolored Healing Potion"] = DISCOLORED_TEACHERS,
}

-- "Apotheker Renferrel (Silberwald), Seltsames Kind (Östliche Königreiche)" for the own faction
function BT.RecipeTeacherText(en)
    local teachers = BT.RECIPE_TEACHERS[en]
    if not teachers then return nil end
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    local letter = (faction == "Alliance" and "A") or (faction == "Horde" and "H") or nil
    local parts = {}
    for _, npc in ipairs(teachers) do
        if not letter or npc.f:find(letter, 1, true) then
            local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(npc.m)
            local zone = info and Plain(info.name)
            local where = zone and (npc.nowhere and L["%s, kein fester Ort"]:format(zone) or zone)
            parts[#parts + 1] = BT.NpcName(npc) .. (where and (" (" .. where .. ")") or "")
        end
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

-- Find the template (BT.RECIPE_TEMPLATES, for Mining BT.SMELTING) for a route step or a material
local function TemplateFor(profKey, step, itemKey)
    local itemID = itemKey and BT.ITEMS[itemKey] and BT.ITEMS[itemKey].id
    local stepItem
    for _, alias in ipairs(step and step.aliases or {}) do
        local id = type(alias) == "string" and tonumber(alias:match("^#(%d+)$"))
        if id then stepItem = id end
    end
    local function Search(prof)
        local list = prof == "mining" and SMELTING or (BT.RECIPE_TEMPLATES or {})[prof] or {}
        for _, tpl in ipairs(list) do
            if step and (tpl.en == step.en or (stepItem and tpl.item == stepItem)) then return tpl end
            if itemID and tpl.item == itemID then return tpl end
        end
    end
    if profKey then
        local tpl = Search(profKey)
        if tpl then return tpl, profKey end
        return nil
    end
    for prof in pairs(BT.RECIPE_TEMPLATES or {}) do
        local tpl = Search(prof)
        if tpl then return tpl, prof end
    end
    -- bars: only smelting makes them (materials list has no profession context)
    local tpl = Search("mining")
    if tpl then return tpl, "mining" end
end
BT.CraftTemplateFor = TemplateFor

local function KnownByMe(tpl)
    local rec = BT.me and BT.db.chars[BT.me]
    local known = rec and rec.known
    if not known then return false end
    for _, alias in ipairs(tpl.aliases or {}) do
        if known[alias] then return true end
    end
    return false
end

-- Profession window: select the recipe and enter the amount. A freshly opened window finishes building its recipe list
-- only afterwards and resets the selection while doing so (in game: only the second click selected). Therefore the
-- selection is repeated until it is correct several times in a row (or, without a way to check, for 1.5 s).
local pending, ticker

-- which recipe is currently selected in the profession window? (nil if the window does not tell)
local function SelectedRecipeID(page)
    local form = type(page.SchematicForm) == "table" and page.SchematicForm
    if form and type(form.GetRecipeInfo) == "function" then
        local ok, info = pcall(form.GetRecipeInfo, form)
        if ok and type(info) == "table" and info.recipeID then return Plain(info.recipeID) end
    end
    local list = type(page.RecipeList) == "table" and page.RecipeList
    local behavior = list and type(list.selectionBehavior) == "table" and list.selectionBehavior
    if behavior and type(behavior.GetFirstSelectedElementData) == "function" then
        local ok, node = pcall(behavior.GetFirstSelectedElementData, behavior)
        if ok and type(node) == "table" and type(node.GetData) == "function" then
            local ok2, data = pcall(node.GetData, node)
            local info = ok2 and type(data) == "table" and data.recipeInfo
            if type(info) == "table" and info.recipeID then return Plain(info.recipeID) end
        end
    end
    return nil
end

local function SetAmount(page, info)
    local count = pending.count or 1
    local available = tonumber(Plain(info.numAvailable))
    if available and available < count then count = math.max(1, available) end
    local box = type(page.CreateMultipleInputBox) == "table" and page.CreateMultipleInputBox
    if box and type(box.SetValue) == "function" then pcall(box.SetValue, box, count) end
    return count
end

local function TrySelect()
    if not pending then return true end
    local now = GetTime and GetTime() or 0
    if now > pending.untilT then pending = nil return true end
    local frame = _G.ProfessionsFrame
    if type(frame) ~= "table" or not (frame.IsShown and frame:IsShown()) then return false end
    if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo) then pending = nil return true end
    local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, pending.spell)
    if not ok or type(info) ~= "table" then return false end
    local page = type(frame.CraftingPage) == "table" and frame.CraftingPage
    if not page then return false end
    local current = SelectedRecipeID(page)
    if current ~= nil and current == pending.spell then
        -- Selection correct: enter the amount; done once it is correct several times in a row
        local count = SetAmount(page, info)
        pending.stable = (pending.stable or 0) + 1
        if pending.stable >= 3 then
            BT.craftDebug = { spell = pending.spell, count = count, verified = true }
            pending = nil
            return true
        end
        return false
    end
    pending.stable = 0
    local list = type(page.RecipeList) == "table" and page.RecipeList
    local selected = false
    if list and type(list.SelectRecipe) == "function" then selected = pcall(list.SelectRecipe, list, info, true) end
    if not selected and type(page.SelectRecipe) == "function" then selected = pcall(page.SelectRecipe, page, info) end
    if not selected then return false end
    local count = SetAmount(page, info)
    pending.firstAt = pending.firstAt or now
    -- if the window does not reveal the selection, simply keep reselecting for 1.5 s
    if current == nil and now - pending.firstAt >= 1.5 then
        BT.craftDebug = { spell = pending.spell, count = count, verified = false }
        pending = nil
        return true
    end
    return false
end

BT.CraftTick = function() return TrySelect() end -- for tests

local function OpenProfession(profKey)
    local line = SKILL_LINE[profKey]
    if not line then return end
    local current
    if C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo then
        local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
        current = ok and type(info) == "table" and Plain(info.professionID)
    end
    local frame = _G.ProfessionsFrame
    local shown = type(frame) == "table" and frame.IsShown and frame:IsShown()
    if shown and current == line then return end
    if C_TradeSkillUI and C_TradeSkillUI.OpenTradeSkill then pcall(C_TradeSkillUI.OpenTradeSkill, line) end
end

function BT.OpenCraft(profKey, spell, count)
    if InCombatLockdown and InCombatLockdown() then
        print("|cffffcc00BerufeTracker:|r " .. L["Im Kampf lässt sich das Berufsfenster nicht öffnen."])
        return false
    end
    pending = { spell = spell, count = math.max(1, math.floor(count or 1)), untilT = (GetTime and GetTime() or 0) + 6 }
    OpenProfession(profKey)
    if TrySelect() then return true end
    if ticker then ticker:Cancel() end
    if C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(0.2, function(self)
            if TrySelect() then self:Cancel() ticker = nil end
        end, 30)
    end
    return true
end

-- Rank whose trainer teaches a recipe from skill `skill`
local function RankFor(profKey, skill)
    local ranks = BT.TRAINERS and BT.TRAINERS[profKey]
    if not ranks then return nil end
    for _, rank in ipairs(ranks) do
        if (skill or 1) < rank.cap and not rank.how then return rank end
    end
    return ranks[1]
end

-- Chance of a skill point when crafting (Classic): below learnable not possible (nil), certain up to yellow,
-- falling from yellow to gray (gray - skill) / (gray - yellow), 0 from gray. Template fields: l learnable, y yellow, g gray.
function BT.CraftChance(tpl, skill)
    if not (tpl and tpl.y and tpl.g and skill) then return nil end
    if tpl.l and skill < tpl.l then return nil end
    if skill < tpl.y then return 1 end
    if skill >= tpl.g then return 0 end
    return (tpl.g - skill) / (tpl.g - tpl.y)
end

-- Tooltip line: "Schneiderei (91): jetzt ca. 67 % Chance auf einen Skillpunkt" in skill color
function BT.CraftChanceLine(tip, tpl, prof)
    local rec = BT.me and BT.db.chars[BT.me]
    local skill = rec and rec.skills and rec.skills[prof]
    if not (tpl and skill and skill > 0 and tpl.y and tpl.g) then return false end
    local title = BT.ProfTitle(BT.PROF_BY_KEY[prof]) .. " (" .. skill .. ")"
    local chance = BT.CraftChance(tpl, skill)
    if chance == nil then
        tip:AddLine(L["%s: herstellbar ab Skill %d"]:format(title, tpl.l or 1), 1, 0.25, 0.25)
    elseif chance <= 0 then
        tip:AddLine(L["%s: grau, keine Skillpunkte mehr"]:format(title), 0.5, 0.5, 0.5)
    else
        local green = math.floor((tpl.y + tpl.g) / 2)
        local r, gcol, b = 1, 0.5, 0.25 -- orange
        if skill >= green then r, gcol, b = 0.25, 0.75, 0.25 elseif skill >= tpl.y then r, gcol, b = 1, 1, 0 end
        tip:AddLine(title .. ": " .. L["jetzt ca. %d %% Chance auf einen Skillpunkt"]:format(math.floor(chance * 100 + 0.5)), r, gcol, b)
    end
    return true
end

-- Main function for clicks: craft or lead to the recipe. Returns true if something happened.
function BT.CraftOrFindRecipe(profKey, step, itemKey, count)
    local tpl, prof = TemplateFor(profKey, step, itemKey)
    if not tpl then return false end
    local tag = "|cffffcc00BerufeTracker:|r "
    local rec = BT.me and BT.db.chars[BT.me]
    local hasProf = rec and rec.skills and (rec.skills[prof] or 0) > 0
    -- smelting: the recipe scan only knows what the Mining window has shown once; Copper comes with Mining,
    -- the others count as learned once the skill allows them (opening the window does no harm otherwise)
    local smeltOk = tpl.smelt and hasProf and (tpl.auto or (rec.skills[prof] or 0) >= (tpl.l or 1))
    if (KnownByMe(tpl) or smeltOk) and hasProf then
        return BT.OpenCraft(prof, tpl.spell, count)
    end
    local name = BT.StepName and step and BT.StepName(step) or (BT.ItemName and itemKey and BT.ItemName(itemKey)) or tpl.en
    if not hasProf then
        print(tag .. L["Dieser Charakter hat %s nicht gelernt."]:format(BT.ProfTitle(BT.PROF_BY_KEY[prof])))
        return true
    end
    if tpl.rc then
        local vendors = BT.RECIPE_VENDORS and BT.RECIPE_VENDORS[tpl.rc.id]
        local list = vendors and BT.NearestNpcs({ npcs = vendors }) or {}
        if #list > 0 then
            BT.CycleWaypoint("recipe:" .. tpl.rc.id, list, L["Rezept kaufen: %s"]:format(name), L["Händler %d von %d"])
            return true
        end
        -- no vendors (or only for the other faction): quest givers, then dropping enemies
        local givers = {}
        for _, quest in ipairs(BT.RECIPE_QUESTS and BT.RECIPE_QUESTS[tpl.rc.id] or {}) do
            if quest.g then givers[#givers + 1] = quest.g end
        end
        list = #givers > 0 and BT.NearestNpcs({ npcs = givers }) or {}
        if #list > 0 then
            BT.CycleWaypoint("recipequest:" .. tpl.rc.id, list, L["Rezept über Quest: %s"]:format(name), L["Questgeber %d von %d"])
            return true
        end
        local drops = BT.RECIPE_DROPS and BT.RECIPE_DROPS[tpl.rc.id]
        list = drops and drops.mobs and BT.NearestNpcs({ npcs = drops.mobs }) or {}
        if #list > 0 then
            BT.CycleWaypoint("recipedrop:" .. tpl.rc.id, list, L["Rezept-Drop: %s"]:format(name), L["Gegner %d von %d"])
            return true
        end
        local where = BT.RecipeWhere and BT.RecipeWhere(step and step.rc or tpl.rc)
        print(tag .. L["Rezept fehlt: %s"]:format(name) .. (where and (" - " .. (where:gsub("\n", "; "))) or (" - " .. L["kein Händler bekannt"])))
        return true
    end
    if tpl.src == "U" then
        local teachers = BT.RECIPE_TEACHERS[tpl.en]
        local located = {}
        for _, npc in ipairs(teachers or {}) do
            if npc.x then located[#located + 1] = npc end
        end
        local list = #located > 0 and BT.NearestNpcs({ npcs = located }) or {}
        if #list > 0 then
            BT.CycleWaypoint("teacher:" .. tpl.en, list, L["Rezept lernen: %s"]:format(name), L["Lehrer %d von %d"])
        end
        local who = BT.RecipeTeacherText(tpl.en)
        print(tag .. L["Rezept fehlt: %s"]:format(name) .. " - " .. (who and L["Gelehrt von: %s"]:format(who) or L["Quelle unbekannt"]))
        return true
    end
    local rank = RankFor(prof, tpl.l)
    local list = rank and BT.NearestNpcs(rank) or {}
    if #list > 0 then
        BT.CycleWaypoint("trainer:" .. prof .. ":" .. rank.name, list, L["Rezept lernen: %s"]:format(name), L["Lehrer %d von %d"])
        return true
    end
    print(tag .. L["Rezept fehlt: %s"]:format(name))
    return true
end
