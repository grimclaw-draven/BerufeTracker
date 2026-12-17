-- BerufeTracker - highlight nearby ores and herbs
--
-- Own implementation via the game's "Soft Targeting": the game continuously picks the nearest object nearby
-- as interaction target (unit "softinteract") and can give it a nameplate. If this object
-- is a herb or an ore vein from our data, a glow is attached to the nameplate:
--   * bright in the color of the type (herb green, ore orange) if you still need the material or gathering
--     still gives you skill points,
--   * faint and gray otherwise (or if your skill is not high enough yet).
--
-- Skinning: corpses are units with protected name/GUID. Detected via the cursor icon the
-- game would show for the target (SetUnitCursorTexture: "Skin" or "UnableSkin" = skill too low).
-- Sound (opt.nodeSound, default off, independent of the glow): quiet hint as soon as an object nearby
-- can be gathered by you (skill high enough), once per object.
-- On by default as soon as the logged-in character has Herbalism, Mining or Skinning (opt.nodeGlow nil = automatic,
-- true/false = chosen by the player). No addon sees objects farther away: the game only reveals the one soft target
-- at close range (about 15 m).
-- Changed game settings are saved beforehand and restored when switching off.
-- Cooperation: if an addon runs that changes the same settings (PÄNIK Gildentools, ForeverLootSparkles,
-- Lueur), this module sets the same values too, but saves and restores nothing (the other addon
-- does that). The nameplate is then checked against the actual value, because the other addon may close it for
-- herbs/ores if it shows nothing there itself. In instances and in combat it is off.
local _, BT = ...

local CONFLICTS = { "PaenikGildentools", "ForeverLootSparkles", "Lueur" }
local CVARS = {
    SoftTargetInteract = "3",            -- always pick an interaction target
    SoftTargetInteractRange = "40",      -- the game itself limits to the nameplate view distance
    SoftTargetInteractArc = "2",         -- all around, not only in front
    SoftTargetInteractOnlyInRange = "0", -- also objects out of range
}
local PLATE = "SoftTargetNameplateInteract" -- nameplate only while a herb/ore is targeted
local UNIT = "softinteract"
local STAR = "Interface\\Cooldown\\star4"
local COLORS = { herbalism = { 0.45, 1, 0.45 }, mining = { 1, 0.62, 0.25 }, skinning = { 1, 0.85, 0.6 } }
local SOUND = 3175 -- SOUNDKIT.MAP_PING: short, quiet ping

local function Plain(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end
local function Safe(fn, ...)
    if not fn then return nil end
    local ok, r = pcall(fn, ...)
    if ok then return Plain(r) end
end

local function GetCV(name)
    if C_CVar and C_CVar.GetCVar then return Safe(C_CVar.GetCVar, name) end
    return Safe(GetCVar, name)
end
local function SetCV(name, value)
    local current = GetCV(name)
    if current == nil or current == value then return end
    if C_CVar and C_CVar.SetCVar then pcall(C_CVar.SetCVar, name, value) elseif SetCVar then pcall(SetCVar, name, value) end
end

-- Is an addon running that does the same? Then this module stays completely off.
function BT.NodeGlowConflict()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not loaded then return nil end
    for _, name in ipairs(CONFLICTS) do
        local ok, yes = pcall(loaded, name)
        if ok and yes then return name end
    end
end

local function InInstance()
    if not IsInInstance then return false end
    local inside, kind = IsInInstance()
    return inside and kind ~= "none"
end
local function InCombat() return InCombatLockdown ~= nil and InCombatLockdown() end

local function HasGatherProf()
    local rec = BT.db and BT.me and BT.db.chars[BT.me]
    local skills = rec and rec.skills
    return skills ~= nil and ((skills.herbalism or 0) > 0 or (skills.mining or 0) > 0 or (skills.skinning or 0) > 0)
end

function BT.NodeSoundOn()
    return BT.db ~= nil and BT.db.opt.nodeSound == true
end

-- On? Chosen by the player, otherwise automatic with Herbalism/Mining.
function BT.NodeGlowOn()
    local opt = BT.db and BT.db.opt
    if not opt then return false end
    if opt.nodeGlow ~= nil then return opt.nodeGlow == true end
    return HasGatherProf()
end

local function Wanted()
    return (BT.NodeGlowOn() or BT.NodeSoundOn()) and not InInstance()
end
local function Coop() return BT.NodeGlowConflict() ~= nil end

-- Save/set settings or revert them (only possible out of combat)
local function Apply()
    if Coop() then -- the other addon saves and restores
        for name, value in pairs(CVARS) do SetCV(name, value) end
        return
    end
    local saved = BT.db.opt.glowSaved or {}
    BT.db.opt.glowSaved = saved
    for name, value in pairs(CVARS) do
        if saved[name] == nil then saved[name] = GetCV(name) or false end
        SetCV(name, value)
    end
    if saved[PLATE] == nil then saved[PLATE] = GetCV(PLATE) or false end
end

local function Restore()
    local saved = BT.db and BT.db.opt.glowSaved
    if not saved then return end
    for name, value in pairs(saved) do
        if value ~= false then SetCV(name, value) end
    end
    BT.db.opt.glowSaved = nil
end

-- Glow: large pulsing shine, two counter-rotating stars, a vertical light beam, a
-- horizontal flash and sparkling small stars circling the object
local SPARKS = 8
local fx, anchor
local function CreateEffect()
    fx = CreateFrame("Frame")
    fx:SetSize(1, 1)
    fx:Hide()
    local function Layer(w, h, alpha)
        local tex = fx:CreateTexture(nil, "OVERLAY")
        tex:SetTexture(STAR)
        tex:SetBlendMode("ADD")
        tex:SetSize(w, h)
        tex:SetPoint("CENTER")
        tex.base = alpha
        return tex
    end
    fx.glow, fx.outer, fx.inner = Layer(170, 170, 0.45), Layer(110, 110, 0.9), Layer(64, 64, 0.85)
    fx.beam = Layer(26, 220, 0.55)
    fx.flare = Layer(150, 18, 0.5)
    fx.sparks = {}
    for i = 1, SPARKS do
        local spark = Layer(22, 22, 1)
        spark.phase = (i - 1) / SPARKS * 2 * math.pi
        spark.speed = 0.6 + (i % 3) * 0.25
        spark.radius = 38 + (i % 4) * 12
        fx.sparks[i] = spark
    end
    fx.t = 0
    fx:SetScript("OnUpdate", function(self, elapsed)
        self.t = self.t + math.min(elapsed or 0, 0.1)
        local t, c, level = self.t, self.color, self.level or 1
        local pulse = 0.7 + 0.3 * math.sin(t * 3)
        local grow = 1 + 0.12 * math.sin(t * 3)
        self.glow:SetSize(170 * grow, 170 * grow)
        self.glow:SetVertexColor(c[1], c[2], c[3], self.glow.base * level * pulse)
        self.outer:SetVertexColor(c[1], c[2], c[3], self.outer.base * level)
        self.outer:SetRotation(t * 0.8)
        self.inner:SetVertexColor(1, 1, 1, self.inner.base * level * pulse)
        self.inner:SetRotation(-t * 1.3)
        self.beam:SetVertexColor(c[1], c[2], c[3], self.beam.base * level * (0.6 + 0.4 * math.sin(t * 2)))
        self.flare:SetVertexColor(1, 1, 1, self.flare.base * level * pulse)
        for _, spark in ipairs(self.sparks) do
            local a = spark.phase + t * spark.speed
            spark:ClearAllPoints()
            spark:SetPoint("CENTER", self, "CENTER", math.cos(a) * spark.radius,
                math.sin(a) * spark.radius * 0.6 + 10 * math.sin(t * 2 + spark.phase))
            local twinkle = math.max(0, math.sin(t * 4 + spark.phase * 3))
            spark:SetVertexColor(1, 1, 0.9, level * twinkle)
            spark:SetRotation(a * 2)
        end
    end)
end

local function HideEffect()
    if not anchor then return end
    fx:Hide()
    fx:ClearAllPoints()
    fx:SetParent(nil)
    anchor = nil
end

local function ShowEffect(plate, color, level)
    if not fx then CreateEffect() end
    if anchor ~= plate then
        fx:SetParent(plate)
        fx:ClearAllPoints()
        fx:SetPoint("CENTER", plate, "CENTER", 0, -42)
        if fx.SetIgnoreParentAlpha then fx:SetIgnoreParentAlpha(true) end
        anchor = plate
    end
    fx.color, fx.level = color, level
    fx:Show()
end

local plateOpen
local function SetPlate(open)
    if InCombat() then return end
    if Coop() then
        -- only open, never close (the other addon may need it for its objects); check the actual value
        if open and GetCV(PLATE) ~= "1" then SetCV(PLATE, "1") end
        return
    end
    if plateOpen == open then return end
    plateOpen = open
    SetCV(PLATE, open and "1" or "0")
end

-- What is the object from BerufeTracker's point of view? Type (herbalism/mining) and whether it is worthwhile.
local function Judge(name)
    local list = BT.ItemsOfNode and BT.ItemsOfNode(name)
    if not list then return nil end
    local req, kind
    for _, entry in ipairs(list) do
        for profKey, map in pairs(BT.GATHER_REQ or {}) do
            if map[entry.key] and (not req or map[entry.key] > req) then req, kind = map[entry.key], profKey end
        end
    end
    if not kind then return nil end
    -- only if the logged-in character (who does the gathering) has learned this gathering profession
    local rec = BT.me and BT.db.chars[BT.me]
    local skill = rec and rec.skills and rec.skills[kind]
    if not skill or skill <= 0 then return nil end
    local useful = false
    for _, entry in ipairs(list) do
        local res = BT.result and BT.result[entry.key]
        if res and (res.missing or 0) > 0 then useful = true end
    end
    if skill >= req and skill < req + 100 then useful = true end -- still gives skill points
    if skill < req then useful = false end                     -- not gatherable yet
    return kind, useful, skill >= req
end

-- Skinnable corpse? Via the target's cursor icon (name/GUID of mobs are protected in WoW Forever).
local probe, skinIDs
local function SkinCursor(unit)
    if not SetUnitCursorTexture then return nil end
    if not probe then
        probe = UIParent:CreateTexture(nil, "BACKGROUND")
        probe:Hide()
        skinIDs = {}
        if GetFileIDFromPath then
            for _, file in ipairs({ "Skin", "UnableSkin" }) do
                local id = Safe(GetFileIDFromPath, "Interface\\Cursor\\" .. file)
                if id then skinIDs[id] = file end
            end
        end
    end
    local ok, set = pcall(SetUnitCursorTexture, probe, unit, nil, true)
    if not ok or Plain(set) == false then return nil end
    local tex = Plain(probe:GetTexture())
    local name = type(tex) == "number" and skinIDs[tex] or (type(tex) == "string" and tex)
    if type(name) ~= "string" and probe.GetAtlas then name = Plain(probe:GetAtlas()) end
    if type(name) ~= "string" then return nil end
    name = name:lower()
    if not name:find("skin", 1, true) then return nil end
    return name:find("unable", 1, true) and "unable" or "able"
end
BT.SkinCursor = SkinCursor

-- Skinnable corpse: cursor "Skin"; if the corpse still has loot, the game shows the loot cursor instead -
-- then via the mob ID and the loot data (skinning loot) and the level (is the skill high enough?)
local function NpcOf(unit)
    local guid = Safe(UnitGUID, unit)
    return type(guid) == "string" and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
end
local function CorpseSkin(unit, skill)
    local cursor = SkinCursor(unit)
    if cursor then return cursor end
    local npc = NpcOf(unit)
    local drops = npc and BT.MOB_DROPS and BT.MOB_DROPS[npc]
    local skinnable = false
    for _, d in ipairs(drops or {}) do if d[5] then skinnable = true end end
    if not skinnable then return nil end
    local level = Safe(UnitLevel, unit)
    if type(level) == "number" and level > 0 and BT.SkinReq and skill and skill < BT.SkinReq(level) then return "unable" end
    return "able"
end
BT.CorpseSkin = CorpseSkin

-- Another addon (PÄNIK: "Draußen NPCs als Interaktionsziel überspringen") pauses target selection as soon as
-- a unit is selected outdoors - also a corpse. If it is a skinnable corpse and the character has Skinning, the
-- selection is switched back on at the same moment; living NPCs stay untouched. PÄNIK does not pause a second
-- time during its pause, so there is no back and forth.
local restoring = false
local function KeepCorpseTarget(name, value)
    if restoring or name ~= "SoftTargetInteract" or tostring(value) ~= "0" then return end
    if not (BT.db and BT.NodeGlowConflict() and BT.NodeGlowOn() and not InCombat() and not InInstance()) then return end
    local rec = BT.me and BT.db.chars[BT.me]
    if not (rec and rec.skills and (rec.skills.skinning or 0) > 0) then return end
    if Safe(UnitIsDead, UNIT) ~= true or not CorpseSkin(UNIT, rec.skills.skinning) then return end
    restoring = true
    SetCV("SoftTargetInteract", CVARS.SoftTargetInteract)
    restoring = false
    BT.glowDebug.kept = (BT.glowDebug.kept or 0) + 1
end
local hookedCVar, hookedGlobal
local function EnsureCVarHook()
    if not hooksecurefunc then return end
    if hookedCVar ~= C_CVar and C_CVar and C_CVar.SetCVar then hooksecurefunc(C_CVar, "SetCVar", KeepCorpseTarget) hookedCVar = C_CVar end
    if not hookedGlobal and SetCVar then hooksecurefunc("SetCVar", KeepCorpseTarget) hookedGlobal = true end
end

local function JudgeCorpse()
    local rec = BT.me and BT.db.chars[BT.me]
    local skill = rec and rec.skills and rec.skills.skinning
    if not skill or skill <= 0 then return nil end -- without Skinning do not highlight corpses
    if Safe(UnitIsDead, UNIT) ~= true then return nil end
    local cursor = CorpseSkin(UNIT, skill)
    if not cursor then return nil end
    return "skinning", cursor == "able", cursor == "able"
end

-- Sound: once per object if it is gatherable; object = type + name (GUID is protected for corpses)
local lastSoundKey, lastSoundAt = nil, 0
local function MaybeSound(key)
    if not key then lastSoundKey = nil return end
    if not BT.NodeSoundOn() or key == lastSoundKey then return end
    local now = GetTime and GetTime() or 0
    lastSoundKey = key
    if now - lastSoundAt < 1.5 then return end -- not several times in quick succession
    lastSoundAt = now
    if PlaySound then pcall(PlaySound, SOUND, "SFX") end
    BT.glowDebug.sounds = (BT.glowDebug.sounds or 0) + 1
end

BT.glowDebug = { checks = 0, shown = 0 }
local function Evaluate()
    if not Wanted() or InCombat() then HideEffect() return end
    BT.glowDebug.checks = BT.glowDebug.checks + 1
    -- the other addon may have reset its values (everything switched off there)
    -- "0" = the other addon is currently pausing target selection (PÄNIK: "Draußen NPCs als Interaktionsziel
    -- überspringen", also affects corpses): do not fight it, otherwise both keep toggling back and forth
    local interact = GetCV("SoftTargetInteract")
    if Coop() and interact ~= CVARS.SoftTargetInteract and interact ~= "0" then Apply() end
    local kind, useful, gatherable, name
    if Safe(UnitIsGameObject, UNIT) == true then
        name = Safe(UnitName, UNIT)
        if type(name) == "string" then kind, useful, gatherable = Judge(name) end
    elseif Safe(UnitExists, UNIT) == true then
        kind, useful, gatherable = JudgeCorpse()
        name = kind and "corpse"
    end
    BT.glowDebug.last = name
    if kind and kind ~= "skinning" and BT.NoteNodeSeen then BT.NoteNodeSeen(name) end
    MaybeSound(gatherable and (kind .. ":" .. tostring(name)) or nil)
    local glow = BT.NodeGlowOn()
    SetPlate(glow and kind ~= nil)
    local plate = glow and kind and C_NamePlate and Safe(C_NamePlate.GetNamePlateForUnit, UNIT)
    if not plate then HideEffect() return end
    ShowEffect(plate, useful and COLORS[kind] or { 0.6, 0.6, 0.6 }, useful and 1 or 0.35)
    BT.glowDebug.shown = BT.glowDebug.shown + 1
end

BT.EvaluateNodeGlow = Evaluate

local ticker, pending
local function Update()
    if InCombat() then pending = true return end
    pending = false
    if Wanted() then
        EnsureCVarHook()
        Apply()
        plateOpen = nil
        if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(0.15, Evaluate) end
    else
        if ticker then ticker:Cancel() ticker = nil end
        HideEffect()
        -- with another sparkle addon touch nothing at all (it manages the same settings);
        -- otherwise restore our own saved values
        if not BT.NodeGlowConflict() then Restore() end
        plateOpen = nil
    end
end
BT.UpdateNodeGlow = Update

function BT.SetNodeGlow(on)
    BT.db.opt.nodeGlow = on and true or false
    Update()
end

function BT.SetNodeSound(on)
    BT.db.opt.nodeSound = on and true or nil
    Update()
    if on and PlaySound then pcall(PlaySound, SOUND, "SFX") end -- for a test listen
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "PLAYER_SOFT_INTERACT_CHANGED", "SKILL_LINES_CHANGED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
    if not BT.db then return end
    if event == "PLAYER_REGEN_DISABLED" then
        SetPlate(false)
        HideEffect()
    elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
        if ticker then Evaluate() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        plateOpen = nil
        if pending then Update() end
    elseif event == "SKILL_LINES_CHANGED" then
        -- a newly learned gathering profession switches the glow on automatically (Core.lua reads skills first)
        if C_Timer and C_Timer.After then C_Timer.After(1, function() if (ticker ~= nil) ~= Wanted() then Update() end end) end
    elseif event == "PLAYER_LOGIN" then
        -- account settings may be loaded after login: set again shortly afterwards
        if C_Timer and C_Timer.After then
            C_Timer.After(2, Update)
            C_Timer.After(8, Update)
        end
    else
        Update()
    end
end)

-- Diagnostics: /berufe glitzern debug
function BT.PrintNodeGlowDebug()
    local tag = "|cffffcc00BerufeTracker:|r "
    print(tag .. "Erze/Kräuter hervorheben: " .. tostring(BT.NodeGlowOn()) .. " (Einstellung " .. tostring(BT.db.opt.nodeGlow)
        .. "), zusammen mit: " .. tostring(BT.NodeGlowConflict()) .. ", aktiv: " .. tostring(ticker ~= nil)
        .. ", Plakette: " .. tostring(GetCV(PLATE)))
    print(tag .. "Ton: " .. tostring(BT.NodeSoundOn()) .. ", gespielt: " .. (BT.glowDebug.sounds or 0)
        .. ", Leichen-Pause aufgehoben: " .. (BT.glowDebug.kept or 0)
        .. ", Häuten-Symbol am Ziel: " .. tostring(SkinCursor(UNIT)))
    -- what the game reveals about the current target (for corpses that are not recognized)
    local raw = "-"
    if probe then
        local tex = probe:GetTexture()
        raw = tostring(Plain(tex)) .. (probe.GetAtlas and (" / " .. tostring(Plain(probe:GetAtlas()))) or "")
    end
    print(tag .. "Ziel: tot " .. tostring(Safe(UnitIsDead, UNIT)) .. ", Objekt " .. tostring(Safe(UnitIsGameObject, UNIT))
        .. ", Gegner-ID " .. tostring(NpcOf(UNIT)) .. ", Stufe " .. tostring(Safe(UnitLevel, UNIT)) .. ", Zeiger " .. raw
        .. ", häutbar " .. tostring(CorpseSkin(UNIT, 300)))
    print(tag .. "Prüfungen: " .. BT.glowDebug.checks .. ", Leuchten gezeigt: " .. BT.glowDebug.shown
        .. ", zuletzt: " .. tostring(BT.glowDebug.last))
end
