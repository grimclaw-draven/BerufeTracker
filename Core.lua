-- BerufeTracker: scans bags/bank/mail of all characters and computes the open material demand.
local _, BT = ...
local L = BT.L
local LD = BT.LD or {}
local DE = BT.LOCALE == "deDE"

-- Items are identified by ID (same in every language); the name is only a fallback.
BT.NAME = {}
BT.ITEM_BY_ID = {}
for key, item in pairs(BT.ITEMS) do
    BT.NAME[item.de] = key
    BT.NAME[item.en] = key
    if item.id then
        BT.ITEM_BY_ID[item.id] = key
        local own = LD.i and LD.i[item.id]
        if own then BT.NAME[own] = key end
    end
end
BT.PROF_BY_NAME = {}
BT.PROF_BY_KEY = {}

local function Normalize(text) return (text:lower():gsub("[%p%s]", "")) end

-- Never take over protected values (secret values in WoW Forever): they cannot be saved, and on
-- logout the whole table is dropped (bags, skills, recipes, scan timestamps).
local function Plain(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end
BT.Plain = Plain

-- Name of an item in the game language: the game itself, else QuestieDB, else English.
local function GameItemName(id)
    if not id or DE then return nil end
    local get = (C_Item and C_Item.GetItemNameByID) or (GetItemInfo and function(i) return (GetItemInfo(i)) end)
    if not get then return nil end
    local ok, name = pcall(get, id)
    if ok and type(name) == "string" and name ~= "" and not (issecretvalue and issecretvalue(name)) then return name end
    return nil
end

function BT.ItemName(key)
    local item = BT.ITEMS[key]
    if not item then return key end
    if DE then return item.de end
    return GameItemName(item.id) or (LD.i and LD.i[item.id]) or item.en
end

function BT.ProfTitle(prof)
    if DE then return prof.title end
    local names = BT.PROF_NAMES and BT.PROF_NAMES[prof.key]
    return (names and (names[BT.LOCALE] or names.enUS)) or prof.names[2] or prof.title
end

function BT.StepName(step)
    if DE then return step.n end
    if step.lump then return L["Einkaufsliste"] end
    local id = step.item or (BT.STEP_ITEM and BT.STEP_ITEM[step.en])
    local name = GameItemName(id) or (LD.s and LD.s[step.en])
    if not name and step.spell and C_Spell and C_Spell.GetSpellName then
        local ok, own = pcall(C_Spell.GetSpellName, step.spell)
        if ok and type(own) == "string" and own ~= "" and not (issecretvalue and issecretvalue(own)) then name = own end
    end
    return name or step.en
end

function BT.RecipeItemName(rc)
    if DE then return rc.de end
    local id = BT.RC_ITEM and BT.RC_ITEM[rc.en]
    return GameItemName(id) or (LD.r and LD.r[rc.en]) or rc.en
end

-- ID of a recipe item (own recipes: rc.id, guide steps: via Costs.lua)
function BT.RecipeItemID(rc)
    if not rc then return nil end
    if rc.id then return rc.id end
    local data = rc.slug and BT.COSTS and BT.COSTS.recipe and BT.COSTS.recipe[rc.slug]
    return data and data.id
end

local function ZoneName(m)
    if BT.MapName then return BT.MapName(m) end
    return tostring(m)
end

-- Source from RecipeVendors.lua: nearest vendor, quests with quest giver, drops/world drop.
-- Multiple sources one below the other (one line per source).
function BT.RecipeSourceText(id)
    if not id then return nil end
    local parts = {}
    local vendors = BT.RECIPE_VENDORS and BT.RECIPE_VENDORS[id]
    if vendors then
        local list = BT.NearestNpcs({ npcs = vendors })
        if list[1] then
            local text = L["Händler: %s (%s)"]:format(BT.NpcName(list[1].npc), BT.NpcPlace(list[1]))
            if #list > 1 then text = text .. " " .. L["und %d weitere"]:format(#list - 1) end
            parts[#parts + 1] = text
        else
            parts[#parts + 1] = L["Händler nur bei der anderen Fraktion"]
        end
    end
    for index, quest in ipairs(BT.RECIPE_QUESTS and BT.RECIPE_QUESTS[id] or {}) do
        if index > 2 then break end
        local name = DE and quest.de or quest.n
        if not name then
            -- Quest name unknown: only the quest giver
            if quest.g then parts[#parts + 1] = L["Quest bei %s (%s)"]:format(BT.NpcName(quest.g), ZoneName(quest.g.m)) end
        elseif quest.g then
            parts[#parts + 1] = L["Quest: %s (bei %s, %s)"]:format(name, BT.NpcName(quest.g), ZoneName(quest.g.m))
        else
            parts[#parts + 1] = L["Quest: %s"]:format(name)
        end
    end
    local drops = BT.RECIPE_DROPS and BT.RECIPE_DROPS[id]
    if drops then
        local zones = {}
        for _, m in ipairs(drops.z or {}) do zones[#zones + 1] = ZoneName(m) end
        local where = #zones > 0 and (" (" .. table.concat(zones, ", ") .. ")") or ""
        if drops.w then
            parts[#parts + 1] = #zones > 0 and L["Weltdrop, häufig in %s"]:format(table.concat(zones, ", ")) or L["Weltdrop"]
        elseif drops.mobs and #drops.mobs > 0 then
            local names = {}
            for index, mob in ipairs(drops.mobs) do
                if index <= 3 then names[#names + 1] = BT.NpcName(mob) end
            end
            local more = #drops.mobs > 3 and (" " .. L["und %d weitere"]:format(#drops.mobs - 3)) or ""
            parts[#parts + 1] = L["Drop: %s"]:format(table.concat(names, ", ") .. more) .. where
        else
            parts[#parts + 1] = L["Drop"] .. where
        end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, "\n")
end

-- Source of a recipe item: first from the source data (nearest vendor, quest, drop), else the guide text
-- (German from the data, else English, for which there is a template).
function BT.RecipeWhere(rc)
    local known = BT.RecipeSourceText(BT.RecipeItemID(rc))
    if known then return known end
    if not rc.where then return nil end
    if DE then return rc.where end
    local en = BT.RECIPE_WHERE_EN and BT.RECIPE_WHERE_EN[rc.slug]
    if en then return en end
    local vendor = rc.where:match("^Händler: (.-) %(Wowhead%)$")
    if vendor then return L["Händler: %s (Wowhead)"]:format(vendor) end
    return rc.where
end

function BT.NpcName(npc)
    if DE then return npc.de or npc.n end
    if npc.obj then return (LD.o and LD.o[npc.id]) or npc.n end -- quest giver object (e.g. wanted poster)
    return (npc.id and LD.n and LD.n[npc.id]) or npc.n
end

-- Mob from the source data: the data holds the German name, the ID leads to the game language.
function BT.MobName(id, deName)
    if DE then return deName end
    return (LD.n and LD.n[id]) or (BT.LD_EN and BT.LD_EN.n[id]) or deName
end

function BT.NodeName(node)
    if DE then return node.n end
    return (node.id and ((LD.o and LD.o[node.id]) or (BT.LD_EN and BT.LD_EN.o[node.id]))) or node.n
end

-- Sort key following German convention: umlauts like base letters, ß like ss, case-insensitive.
-- Other accents (French, Spanish, Portuguese, Italian) likewise map to the base letters.
local FOLD = { ["ä"] = "a", ["ö"] = "o", ["ü"] = "u", ["Ä"] = "a", ["Ö"] = "o", ["Ü"] = "u", ["ß"] = "ss" }
for base, letters in pairs({ a = "àáâãåÀÁÂÃÅ", c = "çÇ", e = "èéêëÈÉÊË", i = "ìíîïÌÍÎÏ", n = "ñÑ", o = "òóôõÒÓÔÕ", u = "ùúûÙÚÛ", y = "ýÿÝ" }) do
    for letter in letters:gmatch("\195[\128-\191]") do FOLD[letter] = base end
end
function BT.SortKey(text)
    return (text:gsub("\195[\128-\191]", FOLD)):lower()
end

-- Compare alphabetically; with equal keys the original text decides.
function BT.Before(a, b)
    local ka, kb = BT.SortKey(a), BT.SortKey(b)
    if ka ~= kb then return ka < kb end
    return a < b
end

-- Professions everywhere alphabetical by their name in the game language.
table.sort(BT.PROFS, function(a, b) return BT.Before(BT.ProfTitle(a), BT.ProfTitle(b)) end)

-- Game recipe names by lowercase English name: foreign guides sometimes spell a recipe differently from the game
-- ("Double-Stitched" vs "Double-stitched"); all lookups (template, item, costs, translations) use step.en.
local GAME_RECIPE = {}
for _, list in pairs(BT.ALLREC or {}) do
    for _, rec in ipairs(list) do
        if rec.en then GAME_RECIPE[rec.en:lower()] = GAME_RECIPE[rec.en:lower()] or rec end
    end
end

for _, prof in ipairs(BT.PROFS) do
    BT.PROF_BY_KEY[prof.key] = prof
    for _, name in ipairs(prof.names) do BT.PROF_BY_NAME[name:lower()] = prof.key end
    for _, name in pairs(BT.PROF_NAMES and BT.PROF_NAMES[prof.key] or {}) do BT.PROF_BY_NAME[name:lower()] = prof.key end
    local allSteps = { prof.steps }
    for _, guide in ipairs(prof.alts or {}) do allSteps[#allSteps + 1] = guide.steps end
    for _, steps in ipairs(allSteps) do for _, step in ipairs(steps) do
        -- Spelling as in the game; the German name only where the guide's differs in spelling or is untranslated
        -- (the guide's numbers stay untouched).
        local game = step.en and GAME_RECIPE[step.en:lower()]
        if game then
            local guideName = step.en
            step.en = game.en
            if game.de and (step.n == guideName or Normalize(step.n) == Normalize(game.de)) then step.n = game.de end
        end
        -- Names under which the client may report this recipe (recipe, result or recipe item name).
        step.aliases = { Normalize(step.n), Normalize(step.en) }
        local own = LD.s and LD.s[step.en]
        if own then step.aliases[#step.aliases + 1] = Normalize(own) end
        local made = BT.STEP_ITEM and BT.STEP_ITEM[step.en]
        if made then step.aliases[#step.aliases + 1] = "#" .. made end -- crafted item, language-neutral
        if step.rc then
            BT.NAME[step.rc.de] = step.rc.slug
            BT.NAME[step.rc.en] = step.rc.slug
            local rcOwn = LD.r and LD.r[step.rc.en]
            if rcOwn then BT.NAME[rcOwn] = step.rc.slug end
            local rcId = BT.RC_ITEM and BT.RC_ITEM[step.rc.en]
            if rcId then BT.ITEM_BY_ID[rcId] = step.rc.slug end
            for _, name in ipairs({ step.rc.de, step.rc.en, rcOwn }) do
                step.aliases[#step.aliases + 1] = Normalize((name:gsub("^[^:]+:%s*", "")))
            end
        end
    end end
end

-- Order: each item comes only after all its consumers have been computed.
local ORDER = {}
do
    local seen, post = {}, {}
    local function visit(key)
        if seen[key] then return end
        seen[key] = true
        local recipe = BT.RECIPES[key]
        if recipe then for reagent in pairs(recipe.reag) do visit(reagent) end end
        post[#post + 1] = key
    end
    for key in pairs(BT.ITEMS) do visit(key) end
    for i = #post, 1, -1 do ORDER[#ORDER + 1] = post[i] end
end

local DB
local SECTIONS = { "bags", "bank", "mail" }
local BAG_SECTIONS = { "bags" }

-- Which stock counts (Settings tab, opt.stockScope): nil = all characters of the own faction,
-- "char" = only the current character (bags, bank, mail), "bags" = only their bags.
-- Current character = the one selected in the filter, else the logged-in one.
function BT.StockChar()
    if not (DB and DB.opt.stockScope) then return nil end
    return BT.FocusChar() or BT.me
end
BT.totals, BT.byChar, BT.result, BT.imported = {}, {}, {}, {}

local function NumBags() return NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 end
local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

function BT.Format(n)
    local s, out = tostring(math.floor(n + 0.5)), ""
    while #s > 3 do
        out = "." .. s:sub(-3) .. out
        s = s:sub(1, -4)
    end
    return s .. out
end

local function PlayerId()
    local name, surname = UnitFullName("player")
    if surname and surname ~= "" then return name .. " " .. surname end
    return name
end

-- Fill in missing subtables of a character (older entries damaged on save).
local function RepairRecord(rec)
    for _, field in ipairs({ "bags", "bank", "mail", "ts" }) do
        if type(rec[field]) ~= "table" then rec[field] = {} end
    end
    return rec
end

local function Record()
    local rec = DB.chars[BT.me]
    if not rec then
        rec = { skills = {} }
        DB.chars[BT.me] = rec
    end
    RepairRecord(rec)
    local _, class = UnitClass("player")
    rec.class = Plain(class) or rec.class
    rec.faction = Plain(UnitFactionGroup("player")) or rec.faction
    -- for the Characters tab: level, gold, guild (readable values only)
    if UnitLevel then
        local level = Plain(UnitLevel("player"))
        if type(level) == "number" and level > 0 then rec.level = level end
    end
    if GetMoney then
        local money = Plain(GetMoney())
        if type(money) == "number" then rec.money = money end
    end
    if IsInGuild and GetGuildInfo then
        local inGuild = Plain(IsInGuild())
        if inGuild == false then rec.guild = nil
        elseif inGuild then
            local guild = Plain((GetGuildInfo("player")))
            if type(guild) == "string" and guild ~= "" then rec.guild = guild end
        end
    end
    return rec
end

-- Item detection works by name; the mapping ID -> item is remembered.
local function KeyFromLink(id, link)
    if id and BT.ITEM_BY_ID[id] then return BT.ITEM_BY_ID[id] end
    if id and DB.idmap[id] ~= nil then return DB.idmap[id] or nil end
    local name = link and link:match("%[(.-)%]")
    if not name then return nil end
    local key = BT.NAME[name]
    if id then DB.idmap[id] = key or false end
    return key
end

-- All tracked items have an ID; unknown IDs are no longer looked up by name.
-- (The name lookup caused an endless loop of query, GET_ITEM_INFO_RECEIVED
-- and recalculation for items not yet loaded -> permanent lag.)
local function KeyFromID(id)
    if BT.ITEM_BY_ID[id] then return BT.ITEM_BY_ID[id] end
    local known = DB.idmap[id]
    if known ~= nil then return known or nil end
    local name = GetInfo(id)
    if not name then return nil end -- not loaded yet: do not request again, no re-import
    local key = BT.NAME[name]
    DB.idmap[id] = key or false
    return key
end

local function ScanContainers(list)
    local out = {}
    for _, bag in ipairs(list) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info then
                local id, link, count = Plain(info.itemID), Plain(info.hyperlink), Plain(info.stackCount)
                local key = (id or link) and KeyFromLink(id, link)
                if key then out[key] = (out[key] or 0) + (tonumber(count) or 1) end
            end
        end
    end
    return out
end

local function BagList()
    local list = {}
    for bag = 0, NumBags() do list[#list + 1] = bag end
    return list
end

local function BankList()
    local list, seen = {}, {}
    local function add(bag)
        if bag and not seen[bag] then
            seen[bag] = true
            list[#list + 1] = bag
        end
    end
    add(BANK_CONTAINER)
    local slots = NUM_BANKBAGSLOTS
    if not slots and Constants and Constants.InventoryConstants then
        slots = Constants.InventoryConstants.NumCharacterBankSlots
    end
    for bag = NumBags() + 1, NumBags() + (slots or 0) do add(bag) end
    if REAGENTBANK_CONTAINER and IsReagentBankUnlocked and IsReagentBankUnlocked() then add(REAGENTBANK_CONTAINER) end
    if C_Bank and C_Bank.FetchPurchasedBankTabData then
        local ok, tabs = pcall(C_Bank.FetchPurchasedBankTabData, 0)
        if ok and type(tabs) == "table" then
            for _, tab in ipairs(tabs) do add(tab.ID) end
        end
    end
    return list
end

-- for bank and mailbox (BankMail.lua)
BT.ItemKeyFromLink, BT.BagContainers, BT.BankContainers = function(id, link) return KeyFromLink(id, link) end, BagList, BankList

local function ScanBags()
    local rec = Record()
    rec.bags = ScanContainers(BagList())
    rec.ts.bags = Plain(time())
end

local function ScanBank()
    if not BT.bankOpen then return end
    local rec = Record()
    rec.bank = ScanContainers(BankList())
    rec.ts.bank = Plain(time())
end

local function ScanMail()
    if not (GetInboxNumItems and GetInboxItem) then return end
    local rec, out = Record(), {}
    for index = 1, GetInboxNumItems() do
        for attachment = 1, ATTACHMENTS_MAX_RECEIVE or 12 do
            local name, itemID, _, count = GetInboxItem(index, attachment)
            name, itemID, count = Plain(name), Plain(itemID), Plain(count)
            local key = (itemID and KeyFromID(itemID)) or (name and BT.NAME[name])
            if key then out[key] = (out[key] or 0) + (tonumber(count) or 1) end
        end
    end
    rec.mail = out
    rec.ts.mail = Plain(time())
end

local function ScanSkills()
    local found, caps = {}, {}
    local function note(name, rank, maxRank, skillLine)
        name, rank, maxRank, skillLine = Plain(name), Plain(rank), Plain(maxRank), Plain(skillLine)
        local key = (skillLine and BT.SKILL_LINES[skillLine]) or (type(name) == "string" and BT.PROF_BY_NAME[name:lower()])
        if key and tonumber(rank) then found[key] = math.max(found[key] or 0, tonumber(rank)) end
        if key and tonumber(maxRank) then caps[key] = math.max(caps[key] or 0, tonumber(maxRank)) end
    end
    if GetProfessions and GetProfessionInfo then
        local ok, a, b, c, d, e, f = pcall(GetProfessions)
        if ok then
            for _, index in pairs({ a, b, c, d, e, f }) do
                local ok2, name, _, rank, maxRank, _, _, skillLine = pcall(GetProfessionInfo, index)
                if ok2 then note(name, rank, maxRank, skillLine) end
            end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() or 0 do
            local name, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
            if not isHeader then note(name, rank, maxRank) end
        end
    end
    if next(found) then
        local rec = Record()
        rec.skills, rec.caps = found, caps
    end
end

local function NoteRecipe(rec, recipeID, name)
    rec.known = rec.known or {}
    name, recipeID = Plain(name), Plain(recipeID)
    if not recipeID then return end
    if type(name) == "string" then rec.known[Normalize(name)] = true end
    local ui = C_TradeSkillUI
    if ui.GetRecipeSchematic then
        local ok, schematic = pcall(ui.GetRecipeSchematic, recipeID, false)
        local outputID = ok and schematic and Plain(schematic.outputItemID)
        if outputID then rec.known["#" .. outputID] = true end
        local output = outputID and Plain((GetInfo(outputID)))
        if type(output) == "string" then rec.known[Normalize(output)] = true end
    end
end

-- Learned recipes are only certain once the character's profession window has been open.
local function ScanRecipes()
    local ui = C_TradeSkillUI
    if not (ui and ui.IsTradeSkillReady and ui.GetAllRecipeIDs and ui.GetRecipeInfo and ui.IsTradeSkillReady()) then return end
    for _, foreign in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsNPCCrafting" }) do
        if ui[foreign] and ui[foreign]() then return end
    end
    local rec = Record()
    -- query only newly learned recipes in detail (otherwise every craft triggered a query per recipe)
    rec.knownIDs = rec.knownIDs or {}
    for _, recipeID in ipairs(ui.GetAllRecipeIDs() or {}) do
        recipeID = Plain(recipeID)
        if recipeID and not rec.knownIDs[recipeID] then
            local info = ui.GetRecipeInfo(recipeID)
            if info and Plain(info.learned) then
                NoteRecipe(rec, recipeID, info.name)
                rec.knownIDs[recipeID] = true
            end
        end
    end
end

-- Bagnon (BagBrother) often already knows all characters; this fills gaps until a char has been scanned itself.
local function AddCacheItems(section, items)
    for _, entry in pairs(items) do
        if type(entry) == "string" then
            local id = tonumber(entry:match("^(%d+)"))
            local key = id and KeyFromID(id)
            if key then
                section[key] = (section[key] or 0) + (tonumber(entry:match(";(%d+)$")) or 1)
            end
        end
    end
end

function BT.ImportBagnon()
    BT.pendingNames = false
    local out, root = {}, type(BrotherBags) == "table" and BrotherBags.forever
    if type(root) == "table" then
        for id, cache in pairs(root) do
            if type(cache) == "table" then
                local faction = (cache.faction == true and "Alliance") or (cache.faction == false and "Horde") or nil
                local guild = type(cache.guild) == "table" and cache.guild[1] or nil
                local rec = { bags = {}, bank = {}, mail = {}, class = cache.class, faction = faction,
                    level = tonumber(cache.level), money = tonumber(cache.money), guild = type(guild) == "string" and guild or nil }
                for bag, data in pairs(cache) do
                    if type(bag) == "number" and bag ~= -2 and type(data) == "table" and type(data.items) == "table" then
                        AddCacheItems((bag >= 0 and bag <= NumBags()) and rec.bags or rec.bank, data.items)
                    end
                end
                if type(cache.mail) == "table" then AddCacheItems(rec.mail, cache.mail) end
                out[id] = rec
            end
        end
    end
    BT.imported = out
end

function BT.CharIds()
    local seen, list = {}, {}
    for _, tbl in ipairs({ DB.chars, BT.imported }) do
        for id in pairs(tbl) do
            if not seen[id] then
                seen[id] = true
                list[#list + 1] = id
            end
        end
    end
    table.sort(list)
    return list
end

-- Faction of a guild bank: own entry (Bagnon), else that of a known character of this guild.
function BT.BankFaction(id)
    local faction = BT.CharFaction(id)
    if faction then return faction end
    local guild = id:sub(1, -2)
    for _, other in ipairs(BT.CharIds()) do
        if not BT.IsGuild(other) and BT.CharInfo(other).guild == guild then
            faction = BT.CharFaction(other)
            if faction then return faction end
        end
    end
    return nil
end

-- Does the character (or guild bank) belong to the logged-in character's faction? Unknown counts.
local function InMyFaction(id)
    if not BT.IsGuild(id) then return BT.SameFaction(id) end
    local mine = UnitFactionGroup("player")
    if mine ~= "Alliance" and mine ~= "Horde" then return true end
    local theirs = BT.BankFaction(id)
    return theirs == nil or theirs == mine
end
BT.InMyFaction = InMyFaction

-- Order in the Characters tab: own faction first (active character, then the others by level
-- descending, then their guild banks in the order of their guild's characters), then the other faction
-- the same way. Second return value: number of entries of the own faction.
function BT.CharOrder()
    local groups = { { chars = {}, banks = {} }, { chars = {}, banks = {} } }
    for _, id in ipairs(BT.CharIds()) do
        local group = groups[InMyFaction(id) and 1 or 2]
        if BT.IsGuild(id) then group.banks[#group.banks + 1] = id elseif id ~= BT.me then group.chars[#group.chars + 1] = id end
    end
    local result, mineCount = {}, 0
    for index, group in ipairs(groups) do
        local chars = group.chars
        local level = {}
        for _, id in ipairs(chars) do level[id] = tonumber(BT.CharInfo(id).level) or -1 end
        table.sort(chars, function(a, b)
            if level[a] ~= level[b] then return level[a] > level[b] end
            return BT.Before(a, b)
        end)
        if index == 1 and (DB.chars[BT.me] or BT.imported[BT.me]) then table.insert(chars, 1, BT.me) end
        local rank = {}
        for position, id in ipairs(chars) do
            local guild = BT.CharInfo(id).guild
            if guild and not rank[guild] then rank[guild] = position end
        end
        table.sort(group.banks, function(a, b)
            local ra, rb = rank[a:sub(1, -2)] or math.huge, rank[b:sub(1, -2)] or math.huge
            if ra ~= rb then return ra < rb end
            return a < b
        end)
        for _, id in ipairs(chars) do result[#result + 1] = id end
        for _, id in ipairs(group.banks) do result[#result + 1] = id end
        if index == 1 then mineCount = #result end
    end
    return result, mineCount
end

-- Level, gold, guild, class of a character: own login takes precedence, else Bagnon.
function BT.CharInfo(id)
    local own, imported = DB.chars[id] or {}, (BT.imported and BT.imported[id]) or {}
    return {
        level = own.level or imported.level,
        money = own.money or imported.money,
        guild = own.guild or imported.guild,
        class = own.class or imported.class,
    }
end

-- Source of a container area: own scan takes precedence, else Bagnon cache.
function BT.Source(id, section)
    local own = DB.chars[id]
    if own and type(own.ts) == "table" and own.ts[section] then return own[section] or {}, "own", own.ts[section] end
    local imported = BT.imported[id]
    if imported then return imported[section], "bagnon" end
    return nil
end

-- Faction of a character (own login takes precedence, else Bagnon); nil = unknown.
function BT.CharFaction(id)
    local own = DB.chars[id]
    if own and own.faction then return own.faction end
    local imported = BT.imported and BT.imported[id]
    return imported and imported.faction or nil
end

-- Does the character belong to the active character's faction? Unknown counts.
-- Materials cannot be mailed to the other faction, so only the own one counts.
function BT.SameFaction(id)
    local mine = UnitFactionGroup("player")
    if mine ~= "Alliance" and mine ~= "Horde" then return true end
    local theirs = BT.CharFaction(id)
    return theirs == nil or theirs == mine
end

-- Bagnon stores guild banks as "Name*"; they only count when explicitly enabled.
function BT.IsGuild(id) return id:sub(-1) == "*" end

function BT.IsIgnored(id)
    local ignored = DB.opt.ignored[id]
    if ignored == nil then return BT.IsGuild(id) end
    return ignored
end

-- Character selected in the filter; nil for "Alle Charaktere", "Gelernte Berufe (bester Charakter)", "Alle Berufe (auch ungelernte)".
-- Effective filter: "me" = the currently logged-in character (default), else the stored value.
function BT.MatFilter()
    local filter = DB and DB.opt.matFilter
    if filter == "me" then return (BT.me and DB.chars[BT.me]) and BT.me or nil end
    return filter
end

function BT.FocusChar()
    local filter = DB and BT.MatFilter()
    if filter and filter ~= "once" and filter ~= "learned" and DB.chars[filter] then return filter end
    return nil
end

-- The logged-in character counts first for collective filters, if they have learned the profession and are not hidden.
-- Returns their skill and id, else nil.
local function OwnSkill(profKey)
    local me = BT.me
    local rec = me and DB.chars[me]
    local rank = rec and rec.skills and rec.skills[profKey]
    if rank and not BT.IsIgnored(me) then return rank, me end
    return nil
end

-- Skill for route and guides: manual value, else the selected character, else the logged-in character if they have
-- learned the profession, else the best character.
function BT.Skill(profKey)
    local override = DB.opt.skill[profKey]
    if override then return override, "manuell" end
    local focus = BT.FocusChar()
    if focus then
        local skills = DB.chars[focus].skills
        return (skills and skills[profKey]) or 0, focus
    end
    local own, ownId = OwnSkill(profKey)
    if own then return own, ownId end
    local best, who = 0, nil
    for id, rec in pairs(DB.chars) do
        local rank = not BT.IsIgnored(id) and rec.skills and rec.skills[profKey]
        if rank and rank > best then best, who = rank, id end
    end
    return best, who
end

function BT.IsCurrentProf(profKey)
    local rec = DB.chars[BT.FocusChar() or BT.me]
    return rec ~= nil and rec.skills ~= nil and rec.skills[profKey] ~= nil
end

-- State of a recipe: "known" (learned), "owned" (recipe item present) or "missing".
-- With profKey, "learned" only counts for the character whose skill determines the route, if they have the profession (a
-- recipe another character knows gives them no skill points); if they do not, all characters count. A recipe item in any bag still counts (tradeable).
local ownerCache, ownerStamp = {}, nil
function BT.RecipeStatus(step, profKey)
    local only
    if profKey then
        -- cache the route character per profession (asked very often during calculations)
        local stamp = tostring(BT.solveStamp) .. "|" .. tostring(DB.opt.matFilter) .. "|" .. tostring(BT.me)
        if ownerStamp ~= stamp then ownerCache, ownerStamp = {}, stamp end
        local cached = ownerCache[profKey]
        if cached == nil then
            -- only if this character has the profession; otherwise the recipes of all characters count
            local _, who = BT.Skill(profKey)
            local rec = who and DB.chars[who]
            cached = (rec and rec.skills and rec.skills[profKey]) and who or false
            ownerCache[profKey] = cached
        end
        only = cached or nil
    end
    for id, rec in pairs(DB.chars) do
        if rec.known and not BT.IsIgnored(id) and (not only or id == only) then
            for _, alias in ipairs(step.aliases) do
                if rec.known[alias] then return "known", id end
            end
        end
    end
    local owners = step.rc and BT.byChar[step.rc.slug]
    if owners then
        local best, who = 0, nil
        for id, count in pairs(owners) do
            if count > best then best, who = count, id end
        end
        if who then return "owned", who end
    end
    return "missing"
end

-- All characters who have learned a profession, highest skill first.
function BT.ProfChars(profKey)
    local list = {}
    for id, rec in pairs(DB.chars) do
        local rank = not BT.IsIgnored(id) and rec.skills and rec.skills[profKey]
        if rank then list[#list + 1] = { id = id, rank = rank } end
    end
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.id < b.id
    end)
    return list
end

-- Trainers: the active character decides if they have the profession, else the one with the highest skill.
local function ProfessionOwner(profKey)
    local focus = BT.FocusChar()
    if focus then return DB.chars[focus] end
    -- a manual skill override makes BT.Skill return "manuell" instead of a character, so ask OwnSkill first
    local _, own = OwnSkill(profKey)
    if own then return DB.chars[own] end
    local _, who = BT.Skill(profKey)
    return who and DB.chars[who] or nil
end

function BT.RankLearned(profKey, rank)
    local rec = ProfessionOwner(profKey)
    if rec == nil then return false end
    if rank.skill == 0 and rec.skills and rec.skills[profKey] then return true end -- Apprentice: profession is learned
    return rec.caps ~= nil and (rec.caps[profKey] or 0) >= rank.cap
end

function BT.RankDue(profKey, rank)
    if rank.skill == 0 then return true end -- Apprentice always works
    local rec = ProfessionOwner(profKey)
    return rec ~= nil and rec.skills ~= nil and (rec.skills[profKey] or 0) >= rank.skill
end

-- "Geselle (75-150)"
function BT.RankLabel(rank)
    return L[rank.name] .. " (" .. (rank.from or 1) .. "-" .. rank.cap .. ")"
end

local worldCache = {}
local function ToWorld(mapID, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, continent, position = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if ok and continent and position then return continent, position.x, position.y end
    return nil
end

local function NpcWorld(npc)
    local key = npc.m .. ":" .. npc.x .. ":" .. npc.y
    local cached = worldCache[key]
    if cached == nil then
        local continent, wx, wy = ToWorld(npc.m, npc.x / 100, npc.y / 100)
        cached = continent and { continent, wx, wy } or false
        worldCache[key] = cached
    end
    if cached then return cached[1], cached[2], cached[3] end
    return nil
end

local function PlayerWorld()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local mapID = C_Map.GetBestMapForUnit("player")
    local position = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    if not position then return nil end
    return ToWorld(mapID, position.x, position.y)
end

-- Trainers of the own faction, nearest first; those without distance (other continent) after them.
function BT.NearestNpcs(rank)
    local faction = UnitFactionGroup("player")
    local letter = (faction == "Alliance" and "A") or (faction == "Horde" and "H") or nil
    local continent, px, py = PlayerWorld()
    local list = {}
    for _, npc in ipairs(rank.npcs) do
        if not letter or npc.f:find(letter, 1, true) then
            local entry = { npc = npc, located = continent ~= nil }
            if continent and npc.m and npc.x and npc.y then -- without x/y (location unknown): no distance
                local c, x, y = NpcWorld(npc)
                if c == continent then entry.distance = math.sqrt((x - px) ^ 2 + (y - py) ^ 2) end
            end
            list[#list + 1] = entry
        end
    end
    table.sort(list, function(a, b)
        if a.distance and b.distance then return a.distance < b.distance end
        if a.distance or b.distance then return a.distance ~= nil end
        return BT.Before(BT.NpcName(a.npc), BT.NpcName(b.npc))
    end)
    return list
end

function BT.NpcPlace(entry)
    local npc = entry.npc
    local zone = npc.where and L[npc.where]
    if not zone and C_Map and C_Map.GetMapInfo then
        local info = C_Map.GetMapInfo(npc.m)
        zone = info and info.name
    end
    return zone or "?"
end

-- The active waypoint with description; nil as soon as it was removed or replaced in game.
function BT.ActiveWaypoint()
    local wp = DB.opt.waypoint
    if not wp then return nil end
    if C_Map and C_Map.HasUserWaypoint and C_Map.GetUserWaypoint then
        local point = C_Map.HasUserWaypoint() and C_Map.GetUserWaypoint()
        if not point then
            DB.opt.waypoint = nil
            return nil
        end
        local c1, x1, y1 = ToWorld(wp.m, wp.x / 100, wp.y / 100)
        local c2, x2, y2 = ToWorld(point.uiMapID, point.position.x, point.position.y)
        if c1 and c2 and (c1 ~= c2 or (x1 - x2) ^ 2 + (y1 - y2) ^ 2 > 25) then
            DB.opt.waypoint = nil
            return nil
        end
    end
    local continent, px, py = PlayerWorld()
    local c, x, y = ToWorld(wp.m, wp.x / 100, wp.y / 100)
    if not (continent and c == continent) then return wp, nil, nil end
    local distance = math.sqrt((x - px) ^ 2 + (y - py) ^ 2)
    -- World coordinates: x points north, y west; facing and rotation run counterclockwise.
    local angle
    if GetPlayerFacing then
        local ok, facing = pcall(GetPlayerFacing)
        if ok and not (issecretvalue and issecretvalue(facing)) and type(facing) == "number" then
            angle = math.atan2(y - py, x - px) - facing
        end
    end
    return wp, distance, angle
end


-- If you talk to the waypoint's target, it has served its purpose.
local function ClearWaypointOnInteraction()
    local wp = DB and BT.ActiveWaypoint()
    if not wp then return end
    local guid = UnitGUID and Plain(UnitGUID("npc"))
    local npcID = type(guid) == "string" and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
    local name = UnitName and Plain(UnitName("npc"))
    local same
    if npcID and wp.id then same = npcID == wp.id else same = name ~= nil and (name == wp.name or name == wp.en) end
    if not same then return end
    DB.opt.waypoint = nil
    if C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
end
BT.ClearWaypointOnInteraction = ClearWaypointOnInteraction

-- Sets the map marker on a trainer; if that fails, the data goes to chat.
function BT.SetWaypoint(entry, note)
    local npc, place = entry.npc, BT.NpcPlace(entry)
    local name = BT.NpcName(npc)
    local tag = "|cffffcc00BerufeTracker:|r "
    local suffix = note and (" - " .. note) or ""
    if not (npc.m and npc.x and npc.y) then -- without coordinates: only name the NPC and zone
        print(tag .. name .. ": " .. place .. " " .. L["(keine Koordinaten für eine Markierung)"] .. suffix)
        return false
    end
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        local allowed = true
        if C_Map.CanSetUserWaypointOnMap then
            local ok, result = pcall(C_Map.CanSetUserWaypointOnMap, npc.m)
            allowed = ok and result == true
        end
        local previous = DB.opt.waypoint
        DB.opt.waypoint = { id = npc.id, name = name, en = npc.n, note = note, place = place, m = npc.m, x = npc.x, y = npc.y }
        if allowed and pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(npc.m, npc.x / 100, npc.y / 100)) then
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
            end
            if PlaySound and SOUNDKIT and SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_ON then
                PlaySound(SOUNDKIT.UI_MAP_WAYPOINT_SUPER_TRACK_ON)
            end
            print(tag .. L["Wegpunkt gesetzt: %s"]:format(name .. ", " .. place) .. suffix)
            if BT.ShowWaypointLabel then BT.ShowWaypointLabel() end
            return true
        end
        DB.opt.waypoint = previous
    end
    print(tag .. name .. ", " .. place .. string.format(": %.1f, %.1f", npc.x, npc.y) .. suffix)
    return false
end

-- Waypoint from a list (trainers, vendors ..., nearest first): first click the first, each further click
-- on the same list the next, after the last the first again. Clicking something else in between
-- or a removed waypoint starts over from the beginning.
local cycle = { key = nil, index = 0 }
-- countFormat: e.g. L["Lehrer %d von %d"] - appended to the note so it is clear there are more
function BT.CycleWaypoint(key, list, note, countFormat)
    if not list or #list == 0 then return false end
    local wp = DB.opt.waypoint
    local index = 1
    if cycle.key == key and wp and list[cycle.index] and wp.id == list[cycle.index].npc.id and BT.ActiveWaypoint() then
        index = cycle.index % #list + 1
    end
    cycle.key, cycle.index = key, index
    local suffix = #list > 1 and (" (" .. (countFormat or "%d/%d"):format(index, #list) .. ")") or ""
    local ok = BT.SetWaypoint(list[index], (note or "") .. suffix)
    -- Open the map at the target (as for gathering zones); via C_Map.OpenWorldMap, not possible in combat
    local m = list[index].npc and list[index].npc.m
    if ok and m and C_Map and C_Map.OpenWorldMap and not (InCombatLockdown and InCombatLockdown()) then
        pcall(C_Map.OpenWorldMap, m)
    end
    return ok
end

-- raw = only the guides from the data, without the own "Günstigster Weg" (building blocks for it).
function BT.GuideList(prof, raw)
    local list = { { key = "metabot", title = "Metabot", url = "https://metabot.gg/en/wow-forever/professions", steps = prof.steps } }
    for _, guide in ipairs(prof.alts or {}) do list[#list + 1] = guide end
    local own = not raw and BT.CheapestGuide and BT.CheapestGuide(prof)
    if own then list[#list + 1] = own end
    local all = not raw and BT.AllRecipesGuide and BT.AllRecipesGuide(prof)
    if all then list[#list + 1] = all end
    local fast = not raw and BT.FastestGuide and BT.FastestGuide(prof)
    if fast then list[#list + 1] = fast end
    return list
end

function BT.ActiveGuide(prof)
    local list, pick = BT.GuideList(prof), DB.opt.guide[prof.key] or DB.opt.guideAll
    for _, guide in ipairs(list) do
        if guide.key == pick then return guide end
    end
    return list[1]
end

function BT.GuideSteps(prof) return BT.ActiveGuide(prof).steps end

BT.ALL_GUIDES = {
    { key = "metabot", title = "Metabot" }, { key = "rankedboost", title = "RankedBoost" }, { key = "wowhead", title = "Wowhead" },
    { key = "wowtbc", title = "wowtbc.gg" }, { key = "goldgoblin", title = "GoldGoblin" }, { key = "wowprofessions", title = "wow-professions" },
    { key = "cheapest", title = L["Günstigster Guide-Weg"] }, { key = "allrecipes", title = L["Günstigster berechneter Weg"] },
    { key = "fastest", title = L["Schnellster berechneter Weg"] },
}

function BT.GlobalGuideTitle()
    for _, guide in ipairs(BT.ALL_GUIDES) do
        if guide.key == DB.opt.guideAll then return guide.title end
    end
    return BT.ALL_GUIDES[1].title
end

function BT.SetGuide(prof, key) DB.opt.guide[prof.key] = key end

-- Sets one guide for all professions and clears the individual selection.
function BT.SetAllGuides(key)
    DB.opt.guideAll = key
    wipe(DB.opt.guide)
end

function BT.FilterChars()
    local list = {}
    for id, rec in pairs(DB.chars) do
        if next(rec.skills or {}) and not BT.IsIgnored(id) and BT.SameFaction(id) then list[#list + 1] = id end
    end
    table.sort(list)
    return list
end

-- Skill of a profession for the material list: manual value, else the logged-in character if they learned it,
-- else the highest among the own faction's characters.
local function BestSkill(profKey)
    local override = DB.opt.skill[profKey]
    if override then return override, "manuell" end
    local own, ownId = OwnSkill(profKey)
    if own then return own, ownId end
    local best, who = 0, nil
    for id, rec in pairs(DB.chars) do
        local rank = not BT.IsIgnored(id) and BT.SameFaction(id) and rec.skills and rec.skills[profKey]
        if rank and rank > best then best, who = rank, id end
    end
    return best, who
end

-- Skills with which a profession enters the material list (one per character); empty = excluded by the filter.
-- Filter: nil = all professions of all characters of the own faction, each with their own skill;
-- "once" = each profession once with the best character, unlearned too; "learned" = learned professions once;
-- otherwise a single character.
local function FilteredSkills(profKey)
    if DB.opt.noGather and BT.PROF_BY_KEY[profKey].gather then return {} end
    local filter = BT.MatFilter()
    if filter == "once" then return { (BestSkill(profKey)) } end
    if filter == "learned" then
        local skill, who = BestSkill(profKey)
        return who and { skill } or {}
    end
    if filter then
        local rec = DB.chars[filter]
        local skill = rec and rec.skills and rec.skills[profKey]
        return skill and { skill } or {}
    end
    local list = {}
    for _, id in ipairs(BT.CharIds()) do
        local rec = DB.chars[id]
        local skill = rec and rec.skills and rec.skills[profKey]
        if skill and not BT.IsIgnored(id) and BT.SameFaction(id) then list[#list + 1] = skill end
    end
    return list
end

-- Share of a shopping list that is still open at this skill.
local function LumpShare(step, skill)
    if skill >= step.t then return 0 end
    if skill <= step.f then return 1 end
    return (step.t - skill) / (step.t - step.f)
end

-- Remaining crafts: estimated by recipe color and chance per skill point (BT.StepCrafts), computed the same for
-- every guide. BT.useGuideCounts (tests only) uses the guide's number instead.
local function RemainingCrafts(step, skill)
    -- a try with leftover stock (own computed ways): open as long as the skill has not moved on
    if step.try then return skill <= step.f and step.c or 0 end
    if skill >= step.t then return 0 end
    if BT.StepCrafts and not BT.useGuideCounts then
        local sum = 0
        for s = math.max(skill, step.f), step.t - 1 do sum = sum + BT.StepCrafts(step, s) end
        return math.ceil(sum - 1e-9)
    end
    if skill <= step.f then return step.c end
    return math.ceil(step.c * (step.t - skill) / (step.t - step.f))
end
BT.RemainingCrafts = RemainingCrafts

-- Has any character of the own faction (not hidden) learned the profession?
function BT.LearnedByAnyone(profKey)
    for id, rec in pairs(DB.chars) do
        if rec.skills and rec.skills[profKey] and not BT.IsIgnored(id) and BT.SameFaction(id) then return true end
    end
    return false
end

-- Does the profession count under the current filter (as in the material list)?
BT.FilteredSkills = function(profKey) return FilteredSkills(profKey) end

function BT.ProfCounted(profKey)
    return not DB.opt.off[profKey] and #FilteredSkills(profKey) > 0
end

function BT.StepRemaining(step, profKey)
    return RemainingCrafts(step, (BT.Skill(profKey)))
end

-- Signature of all inputs of the own guides: if it does not change, the computed result stays valid.
local function InputSignature(totals)
    local faction = UnitFactionGroup and UnitFactionGroup("player")
    -- settings: if they change, recompute immediately
    local ctx = { tostring(DB.opt.matFilter), tostring(BT.me), tostring(DB.opt.noGather), tostring(faction),
        "stock" .. tostring(DB.opt.stockScope) }
    for key, value in pairs(DB.opt.skill) do ctx[#ctx + 1] = "s" .. key .. value end
    for key in pairs(DB.opt.off) do ctx[#ctx + 1] = "o" .. key end
    table.sort(ctx, function(a, b) return tostring(a) < tostring(b) end)
    BT.inputCtx = table.concat(ctx, ";")
    -- data: stock, prices, skills, learned recipes (recomputed the next time the window opens)
    local parts = { BT.inputCtx }
    local keys = {}
    for key, count in pairs(totals) do if count > 0 then keys[#keys + 1] = key end end
    table.sort(keys)
    for _, key in ipairs(keys) do parts[#parts + 1] = key .. "=" .. totals[key] end
    local prices = 0
    for _, entry in pairs(DB.prices) do
        prices = (prices + (entry.ah or 0) * 3 + (entry.vendor or 0) * 7 + (entry.vendorLim and 11 or 0)) % 1000000007
    end
    parts[#parts + 1] = "p" .. prices
    local ids = {}
    for id in pairs(DB.chars) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local rec, known = DB.chars[id], 0
        for _ in pairs(rec.known or {}) do known = known + 1 end
        local skills = {}
        for key, rank in pairs(rec.skills or {}) do skills[#skills + 1] = key .. rank end
        table.sort(skills)
        parts[#parts + 1] = id .. (BT.IsIgnored(id) and "!" or "") .. tostring(rec.faction) .. known .. table.concat(skills, ",")
    end
    return table.concat(parts, ";")
end

-- Demand for all materials: skillsFor(profession) = list of skills with which the profession counts; totals = stock.
-- Result per material: need (required), have, missing, crafts (craft intermediate yourself), byProf, buy.
local function Demand(skillsFor, totals)
    local demand, supply, share = {}, {}, {}
    local function AddShare(key, profKey, amount)
        share[key] = share[key] or {}
        share[key][profKey] = (share[key][profKey] or 0) + amount
    end

    for _, prof in ipairs(BT.PROFS) do
        if not DB.opt.off[prof.key] then
            local skills = skillsFor(prof.key)
            for _, step in ipairs(BT.GuideSteps(prof)) do
                for _, filtered in ipairs(skills) do
                    if step.lump then
                        local part = LumpShare(step, filtered)
                        if part > 0 then
                            for _, reagent in ipairs(step.r) do
                                local amount = math.ceil(reagent[2] * part)
                                demand[reagent[1]] = (demand[reagent[1]] or 0) + amount
                                AddShare(reagent[1], prof.key, amount)
                            end
                        end
                    else
                        local c = RemainingCrafts(step, filtered)
                        if c > 0 then
                            for _, reagent in ipairs(step.r) do
                                demand[reagent[1]] = (demand[reagent[1]] or 0) + c * reagent[2]
                                AddShare(reagent[1], prof.key, c * reagent[2])
                            end
                            if step.out then supply[step.out] = (supply[step.out] or 0) + c * step.mk end
                        end
                    end
                end
            end
        end
    end
    local result, needTotal, haveTotal = {}, 0, 0
    for _, key in ipairs(ORDER) do
        local wanted = demand[key] or 0
        local need = math.max(0, wanted - (supply[key] or 0))
        local have = totals[key] or 0
        local missing = math.max(0, need - have)
        local recipe, crafts = BT.RECIPES[key], 0
        -- Distribute demand proportionally to the professions, also through intermediates.
        local byProf = {}
        if need > 0 then
            for profKey, amount in pairs(share[key] or {}) do byProf[profKey] = amount * need / wanted end
        end
        -- Buy or craft: intermediate cheaper in the AH than crafting it? Own raw materials count as free.
        local buy = false
        if recipe and missing > 0 then
            local price, unit = BT.Price(key), 0
            for reagent, amount in pairs(recipe.reag) do
                if unit and (totals[reagent] or 0) < 1 then
                    local p = BT.Price(reagent)
                    unit = p and (unit + p * amount) or nil
                end
            end
            buy = price ~= nil and unit ~= nil and price < unit / recipe.makes
        end
        if recipe and missing > 0 and not buy then
            crafts = math.ceil(missing / recipe.makes)
            for reagent, amount in pairs(recipe.reag) do
                local total = crafts * amount
                demand[reagent] = (demand[reagent] or 0) + total
                for profKey, part in pairs(byProf) do AddShare(reagent, profKey, total * part / need) end
            end
        end
        result[key] = { need = need, have = have, missing = missing, crafts = crafts, byProf = byProf, buy = buy or nil }
        if not recipe then
            needTotal = needTotal + need
            haveTotal = haveTotal + math.min(have, need)
        end
    end
    return result, needTotal, haveTotal
end

-- Demand of a single character with their own professions and skills, covered only by their own
-- stock (bags, bank, mail), independent of filter and stock selection. For bank and mailbox.
function BT.CharNeed(id)
    local rec = DB.chars[id]
    local stock = {}
    for _, section in ipairs(SECTIONS) do
        for key, count in pairs(BT.Source(id, section) or {}) do stock[key] = (stock[key] or 0) + count end
    end
    if not (rec and rec.skills and next(rec.skills)) then return {}, stock end
    local result = Demand(function(profKey)
        if DB.opt.noGather and BT.PROF_BY_KEY[profKey].gather then return {} end
        local skill = rec.skills[profKey]
        return skill and { skill } or {}
    end, stock)
    return result, stock
end

function BT.Solve()
    local totals, byChar = {}, {}
    local only = BT.StockChar()
    local sections = DB.opt.stockScope == "bags" and BAG_SECTIONS or SECTIONS
    for _, id in ipairs(BT.CharIds()) do
        if (not only or id == only) and not BT.IsIgnored(id) and BT.SameFaction(id) then
            for _, section in ipairs(sections) do
                local src = BT.Source(id, section)
                for key, count in pairs(src or {}) do
                    totals[key] = (totals[key] or 0) + count
                    byChar[key] = byChar[key] or {}
                    byChar[key][id] = (byChar[key][id] or 0) + count
                end
            end
        end
    end

    -- provide stock right away: the own guides compute with it
    BT.totals, BT.byChar = totals, byChar
    BT.solveStamp = (BT.solveStamp or 0) + 1
    BT.inputSig = InputSignature(totals)

    -- remaining crafts per profession (route, at the skill from BT.Skill)
    for _, prof in ipairs(BT.PROFS) do
        local crafts = 0
        if not DB.opt.off[prof.key] then
            local skill = (BT.Skill(prof.key))
            for _, step in ipairs(BT.GuideSteps(prof)) do
                if not step.lump then crafts = crafts + RemainingCrafts(step, skill) end
            end
        end
        prof.remaining = crafts
    end
    local result, needTotal, haveTotal = Demand(FilteredSkills, totals)
    BT.totals, BT.byChar, BT.result = totals, byChar, result
    BT.needTotal, BT.haveTotal = needTotal, haveTotal
    local cost, unpriced = 0, 0
    for key, res in pairs(result) do
        local part = BT.CraftShare(res)
        if (not BT.RECIPES[key] or res.buy) and res.missing > 0 and part > 0 then
            local price = BT.Price(key)
            if price then cost = cost + price * res.missing * part else unpriced = unpriced + 1 end
        end
    end
    BT.cost, BT.unpriced = cost, unpriced
end

-- Share of a material attributed to crafting professions: gathering professions (mining, herbalism ...)
-- do not count towards costs, you gather their material yourself.
function BT.CraftShare(res)
    local total, craft = 0, 0
    for profKey, amount in pairs(res.byProf or {}) do
        total = total + amount
        local prof = BT.PROF_BY_KEY[profKey]
        if not (prof and prof.gather) then craft = craft + amount end
    end
    if total <= 0 then return 1 end
    return craft / total
end

-- Purchase cost of a material in the material list (without the gathering professions' share).
-- Readable duration: "1 h 5 min", "12 min", "45 s"
function BT.Duration(seconds)
    seconds = math.floor((seconds or 0) + 0.5)
    if seconds >= 3600 then return L["%d h %d min"]:format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)) end
    if seconds >= 60 then return L["%d min"]:format(math.floor(seconds / 60 + 0.5)) end
    return L["%d s"]:format(seconds)
end

function BT.ItemCost(key)
    local res = BT.result and BT.result[key]
    if not res or res.missing <= 0 or (BT.RECIPES[key] and not res.buy) then return 0 end
    local price = BT.Price(key)
    return price and price * res.missing * BT.CraftShare(res) or 0
end

function BT.Update()
    BT.Solve()
    if BT.RefreshUI then BT.RefreshUI() end
    if BT.RefreshProfessionMarks then BT.RefreshProfessionMarks() end
    if BT.RefreshStockPanels then BT.RefreshStockPanels() end
    -- changed stock (e.g. when looting), skill or recipe: refresh computed routes shortly after in the background
    if BT.SchedulePlanRefresh then BT.SchedulePlanRefresh() end
end

local queued = {}
local function Queue(task)
    queued[task] = true
    if queued.running then return end
    queued.running = true
    C_Timer.After(0.4, function()
        queued.running = nil
        if queued.bags then ScanBags() end
        if queued.bank then ScanBank() end
        if queued.mail then ScanMail() end
        if queued.skills then ScanSkills() end
        if queued.recipes then ScanRecipes() end
        if queued.import then BT.ImportBagnon() end
        wipe(queued)
        BT.Update()
    end)
end

local frame = CreateFrame("Frame")
local handlers = {}

function handlers.PLAYER_LOGIN()
    BerufeTrackerDB = BerufeTrackerDB or {}
    DB = BerufeTrackerDB
    DB.chars = DB.chars or {}
    DB.opt = DB.opt or {}
    DB.opt.off = DB.opt.off or {}
    DB.opt.ignored = DB.opt.ignored or {}
    DB.opt.skill = DB.opt.skill or {}
    DB.opt.matCollapsed = DB.opt.matCollapsed or {}
    DB.opt.guide = DB.opt.guide or {}
    DB.prices = DB.prices or {}
    -- default filter: current character (only if nothing has ever been selected)
    if not DB.opt.filterDefaulted then
        DB.opt.filterDefaulted = true
        if DB.opt.matFilter == nil then DB.opt.matFilter = "me" end
    end
    if DB.dataVersion ~= BT.DATA_VERSION then
        DB.idmap = {}
        DB.dataVersion = BT.DATA_VERSION
    end
    DB.idmap = DB.idmap or {}
    for _, rec in pairs(DB.chars) do if type(rec) == "table" then RepairRecord(rec) end end
    BT.db = DB
    BT.me = PlayerId()
    for id, skills in pairs(BT.SEED_SKILLS or {}) do
        local rec = DB.chars[id]
        if not rec then
            rec = { bags = {}, bank = {}, mail = {}, ts = {} }
            DB.chars[id] = rec
        end
        if not next(rec.skills or {}) then rec.skills = skills end
        rec.caps = rec.caps or (BT.SEED_CAPS and BT.SEED_CAPS[id])
    end
    Record()
    BT.ImportBagnon()
    if BT.InitUI then BT.InitUI() end
    for _, event in ipairs({ "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED",
        "MAIL_SHOW", "MAIL_INBOX_UPDATE", "SKILL_LINES_CHANGED", "GET_ITEM_INFO_RECEIVED" }) do
        frame:RegisterEvent(event)
    end
    for _, event in ipairs({ "PLAYERREAGENTBANKSLOTS_CHANGED", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE",
        "TRADE_SKILL_DATA_SOURCE_CHANGED", "NEW_RECIPE_LEARNED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
        "GOSSIP_SHOW", "TRAINER_SHOW", "MERCHANT_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
        pcall(frame.RegisterEvent, frame, event)
    end
    Queue("bags")
    Queue("skills")
end

function handlers.BAG_UPDATE_DELAYED()
    Queue("bags")
    if BT.bankOpen then Queue("bank") end
end

function handlers.BANKFRAME_OPENED()
    BT.bankOpen = true
    Queue("bank")
end

function handlers.BANKFRAME_CLOSED() BT.bankOpen = false end
function handlers.PLAYERBANKSLOTS_CHANGED() Queue("bank") end
function handlers.PLAYERREAGENTBANKSLOTS_CHANGED() Queue("bank") end
function handlers.MAIL_SHOW() Queue("mail") end
function handlers.MAIL_INBOX_UPDATE() Queue("mail") end
function handlers.SKILL_LINES_CHANGED() Queue("skills") end
for _, event in ipairs({ "GOSSIP_SHOW", "TRAINER_SHOW", "MERCHANT_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
    handlers[event] = function() BT.ClearWaypointOnInteraction() end
end
function handlers.ZONE_CHANGED_NEW_AREA() Queue("position") end
function handlers.ZONE_CHANGED() Queue("position") end
function handlers.TRADE_SKILL_SHOW() Queue("recipes") end
function handlers.TRADE_SKILL_LIST_UPDATE() Queue("recipes") end
function handlers.TRADE_SKILL_DATA_SOURCE_CHANGED() Queue("recipes") end
function handlers.NEW_RECIPE_LEARNED(recipeID)
    local ui = C_TradeSkillUI
    local ok, info = pcall(ui.GetRecipeInfo, recipeID)
    if ok and info then NoteRecipe(Record(), recipeID, info.name) end
    Queue("recipes")
end
function handlers.GET_ITEM_INFO_RECEIVED()
    if BT.pendingNames then Queue("import") end
end

frame:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
frame:RegisterEvent("PLAYER_LOGIN")

SLASH_BERUFETRACKER1 = "/berufe"
SLASH_BERUFETRACKER2 = "/btrack"
SlashCmdList.BERUFETRACKER = function(input)
    local cmd, arg1, arg2 = strsplit(" ", strtrim(input or ""), 3)
    cmd = (cmd or ""):lower()
    if cmd == "chatdebug" then
        BT.PrintChatDebug()
    elseif cmd == "mobdebug" then
        BT.PrintMobDebug()
    elseif cmd == "sammeldebug" then
        BT.PrintGatherDebug(arg1)
    elseif cmd == "profdebug" then
        BT.PrintProfessionDebug()
    elseif cmd == "glitzern" or cmd == "glow" then
        if arg1 == "debug" then BT.PrintNodeGlowDebug() return end
        if arg1 == "ton" or arg1 == "sound" then
            BT.SetNodeSound(not BT.NodeSoundOn())
            print("|cffffcc00BerufeTracker:|r " .. L["Ton"] .. ": " .. (BT.NodeSoundOn() and L["an"] or L["aus"]))
            if BT.RefreshUI then BT.RefreshUI() end
            return
        end
        BT.SetNodeGlow(not BT.NodeGlowOn())
        print("|cffffcc00BerufeTracker:|r " .. L["Sammelbares hervorheben"] .. ": " .. (BT.NodeGlowOn() and L["an"] or L["aus"]))
        if BT.RefreshUI then BT.RefreshUI() end
    elseif cmd == "scan" then
        BT.StartScan()
    elseif cmd == "skill" and arg1 then
        local key = BT.PROF_BY_NAME[arg1:lower()] or (BT.PROF_BY_KEY[arg1:lower()] and arg1:lower())
        if not key then
            print("|cffffcc00BerufeTracker:|r " .. L["Beruf unbekannt: %s"]:format(arg1))
            return
        end
        DB.opt.skill[key] = tonumber(arg2)
        print("|cffffcc00BerufeTracker:|r " .. BT.ProfTitle(BT.PROF_BY_KEY[key]) .. ": " .. (arg2 and tonumber(arg2) and L["Skill auf %s gesetzt"]:format(arg2) or L["wieder automatisch"]))
        BT.Update()
    else
        BT.Toggle()
    end
end
