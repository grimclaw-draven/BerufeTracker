-- BerufeTracker - gathering areas: where are Herbalism, Mining, Skinning and Fishing worthwhile for the current skill?
--
-- Data from GatherData.lua (spawn points per map, skinnable mobs, Fishing minimum skill). Rating per map:
--   Herbs/ores: sum over all gathering nodes (number of spawn points x chance of a skill point) per area
--   Skinning:   the same with the skinnable mobs (minimum skill from the mob level)
--   Fishing:    chance to catch anything at all (Fishing skill points do not depend on the area)
-- The skill range "from-to" of a map is the range in which it is at least half as good as at its best
-- point: shows when switching is worthwhile. Ranked by value at the current skill and proximity.
-- A click on a Herbalism/Mining area opens its map and shows the matching spawn points and a route through
-- them on the world map and minimap (BT.db.opt.gatherMap); right-click toggles the display. Skinning and
-- Fishing areas only open the map.
local _, BT = ...
local L = BT.L

local function Plain(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

-- Chance of a skill point when gathering (as in the gathering tooltip): orange/yellow certain, green falling, gray nothing
local function Chance(skill, req)
    local green, gray = req + 50, req + 100
    if skill < req or skill >= gray then return 0 end
    if skill < green then return 1 end
    return math.max(0.2, (gray - skill) / (gray - green))
end
BT.GatherSkillChance = Chance

-- Skinning (Classic): up to level 10 from skill 1, up to 20 (level-10)x10, above that level x 5
local function SkinReq(level)
    if level <= 10 then return 1 end
    if level <= 20 then return (level - 10) * 10 end
    return level * 5
end
BT.SkinReq = SkinReq

-- Fishing: from the minimum skill you catch something, from about +95 every time
local function FishChance(skill, base)
    if skill < base then return 0 end
    return math.min(1, (skill - base + 5) / 100)
end

local function Decode(s)
    local pts = {}
    for i = 1, #s - 5, 6 do
        pts[#pts + 1] = { tonumber(s:sub(i, i + 2)) / 1000, tonumber(s:sub(i + 3, i + 5)) / 1000 }
    end
    return pts
end

-- Per profession and map: list of node types { req, count, node, points (built on demand) }
local byMap = {}
local function MapNodes(prof)
    if byMap[prof] then return byMap[prof] end
    local out = {}
    if prof == "skinning" then
        for m, list in pairs(BT.SKIN_ZONES or {}) do
            local kinds = {}
            for _, e in ipairs(list) do
                local lo, hi, count, x, y, npc = e[1], e[2], e[3], e[4], e[5], e[6]
                kinds[#kinds + 1] = { req = SkinReq(math.floor((lo + hi) / 2)), count = count, lo = lo, hi = hi, npc = npc,
                    points = { { x / 100, y / 100 } } }
            end
            out[m] = kinds
        end
    elseif prof == "fishing" then
        for m, base in pairs(BT.FISH_ZONES or {}) do out[m] = { { req = base, count = 1, fish = true } } end
    else
        local learned = BT.db and BT.db.learnedNodes or {}
        for _, node in ipairs((BT.GATHER_NODES or {})[prof] or {}) do
            local seenMaps = {}
            for m, s in pairs(node.maps) do
                local kinds = out[m] or {}
                out[m] = kinds
                local extra = learned[m] and learned[m][node.n] or {}
                kinds[#kinds + 1] = { req = node.req, count = #s / 6 + #extra, node = node, raw = s, m = m }
                seenMaps[m] = true
            end
            -- self-gathered spots on maps for which the data does not know this node
            for m, byName in pairs(learned) do
                local extra = byName[node.n]
                if extra and #extra > 0 and not seenMaps[m] then
                    local kinds = out[m] or {}
                    out[m] = kinds
                    kinds[#kinds + 1] = { req = node.req, count = #extra, node = node, raw = "", m = m }
                end
            end
        end
    end
    byMap[prof] = out
    return out
end

local function Points(kind)
    if not kind.points and kind.raw then
        kind.points = Decode(kind.raw)
        -- plus the self-gathered spots (BT.db.learnedNodes[map][node] = { {x, y}, ... })
        local learned = kind.m and kind.node and BT.db and BT.db.learnedNodes
        local extra = learned and learned[kind.m] and learned[kind.m][kind.node.n]
        for _, p in ipairs(extra or {}) do kind.points[#kind.points + 1] = { p[1], p[2] } end
    end
    return kind.points or {}
end

-- Learn by itself: when gathering (loot window of a node) remember the spot where the player stands. Which
-- node it is comes from the last hovered/targeted object (tooltip or soft target, at most 10 s old).
local lastNode
function BT.NoteNodeSeen(name)
    if type(name) ~= "string" or name == "" then return end
    lastNode = { name = name, at = GetTime and GetTime() or 0 }
end
local nodeByName
local function NodeFromName(name)
    if not nodeByName then
        nodeByName = {}
        for prof, list in pairs(BT.GATHER_NODES or {}) do
            for _, node in ipairs(list) do
                nodeByName[node.n] = { node = node, prof = prof }
                for _, id in ipairs(node.ids or {}) do
                    local localized = BT.NodeName and BT.NodeName({ n = node.n, id = id })
                    if localized then nodeByName[localized] = { node = node, prof = prof } end
                end
            end
        end
    end
    return nodeByName[name]
end
function BT.LearnNodeHere()
    if not lastNode or ((GetTime and GetTime() or 0) - lastNode.at) > 10 then return false end
    local found = NodeFromName(lastNode.name)
    if not found then return false end
    local m, x, y = BT.GatherPlayerMap()
    if not (m and x and y) or x <= 0 or y <= 0 or x >= 1 or y >= 1 then return false end
    lastNode = nil
    -- already known (data or learned, within 1 % of the map)? Then do nothing
    for _, kind in ipairs(MapNodes(found.prof)[m] or {}) do
        if kind.node == found.node then
            for _, p in ipairs(Points(kind)) do
                local dx, dy = p[1] - x, p[2] - y
                if dx * dx + dy * dy < 0.0001 then return false end
            end
        end
    end
    BT.db.learnedNodes = BT.db.learnedNodes or {}
    local byMapLearned = BT.db.learnedNodes[m] or {}
    BT.db.learnedNodes[m] = byMapLearned
    local list = byMapLearned[found.node.n] or {}
    byMapLearned[found.node.n] = list
    list[#list + 1] = { math.floor(x * 1000 + 0.5) / 1000, math.floor(y * 1000 + 0.5) / 1000 }
    byMap[found.prof] = nil -- rebuild the nodes
    if BT.GatherRebuild then BT.GatherRebuild() end
    return true
end

local function KindChance(_prof, kind, skill)
    if kind.fish then return FishChance(skill, kind.req) end
    return Chance(skill, kind.req)
end

-- World coordinates (yards) and area of a map; without map functions (tests) nothing
local rectCache = {}
local function ToWorld(m, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(x, y))
    if ok and continent and pos then return continent, pos.x, pos.y end
end
local function MapRect(m)
    local r = rectCache[m]
    if r == nil then
        local c, x1, y1 = ToWorld(m, 0, 0)
        local _, x2, y2 = ToWorld(m, 1, 1)
        r = c and x2 and { continent = c, w = math.abs(y2 - y1), h = math.abs(x2 - x1) } or nil
        if r and (r.w < 1 or r.h < 1) then r = nil end
        rectCache[m] = r -- do not cache failures: try again later (map data loaded)
    end
    return r
end
local function PlayerMap()
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local m = Plain(C_Map.GetBestMapForUnit("player"))
    local pos = m and C_Map.GetPlayerMapPosition(m, "player")
    if not pos then return m end
    local x, y = Plain(pos.x), Plain(pos.y)
    if not (x and y) then return m end
    return m, x, y
end
BT.GatherPlayerMap = PlayerMap
local function PlayerWorld()
    local m, x, y = PlayerMap()
    if not x then return nil end
    return ToWorld(m, x, y)
end

local function Value(prof, kinds, skill)
    local v = 0
    for _, kind in ipairs(kinds) do v = v + kind.count * KindChance(prof, kind, skill) end
    return v
end

-- Skill range in which the map is at least half as good as at its best point
local rangeCache = {}
local function Range(prof, m, kinds)
    local key = prof .. ":" .. m
    local r = rangeCache[key]
    if r then return r[1], r[2] end
    local best, values = 0, {}
    for s = 1, 300 do
        values[s] = Value(prof, kinds, s)
        if values[s] > best then best = values[s] end
    end
    local lo, hi
    for s = 1, 300 do
        if best > 0 and values[s] >= best * 0.5 then
            lo = lo or s
            hi = s
        end
    end
    rangeCache[key] = { lo or 1, hi or 300 }
    return lo or 1, hi or 300
end

-- Capital cities: hardly anything to gather there, but the small area would give a high density
local CITIES = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
local MIN_COUNT = 15 -- fewer matching spawn points/animals: not a gathering area
local NEAR_SCALE, OTHER_CONTINENT = 3000, 30000 -- yards (other continent: ship/zeppelin and paths)
local GATHER_PROFS = { "herbalism", "mining", "skinning", "fishing" }

function BT.MapName(m)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
    local name = info and Plain(info.name)
    return name or L["Karte %d"]:format(m)
end

-- The best areas for a profession at skill skill (at most limit), with range, count, distance.
function BT.GatherZones(prof, skill, limit)
    skill = math.max(1, skill or 1)
    local continent, px, py = PlayerWorld()
    local here = PlayerMap()
    local list, areas = {}, {}
    for m, kinds in pairs(MapNodes(prof)) do
        local value = Value(prof, kinds, skill)
        -- only zones (no dungeons/city submaps), if the game reports the map type
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
        local mapType = info and Plain(info.mapType)
        if (mapType and mapType ~= 3) or CITIES[m] then value = 0 end
        local entry
        if value > 0 then
            entry = { m = m, value = value, kinds = kinds }
            entry.lo, entry.hi = Range(prof, m, kinds)
            local count = 0
            for _, kind in ipairs(kinds) do
                if KindChance(prof, kind, skill) > 0 then count = count + kind.count end
            end
            entry.count = count
            if prof ~= "fishing" and count < MIN_COUNT then entry = nil end
        end
        if entry then
            local rect = MapRect(m)
            entry.rect = rect
            if rect then areas[#areas + 1] = rect.w * rect.h / 1e6 end
            if continent and rect and rect.continent == continent then
                local _, cx, cy = ToWorld(m, 0.5, 0.5)
                if cx then entry.distance = math.sqrt((cx - px) ^ 2 + (cy - py) ^ 2) end
            end
            list[#list + 1] = entry
        end
    end
    -- Density per square kilometer (yards roughly as meters). If a map's size is missing (e.g. on another
    -- continent), the average size of the known maps counts - never the raw count (otherwise such maps would
    -- be rated many times better)
    table.sort(areas)
    local typical = areas[math.max(1, math.floor((#areas + 1) / 2))] or 1
    for _, entry in ipairs(list) do
        local value = entry.value
        entry.area = entry.rect and entry.rect.w * entry.rect.h / 1e6 or typical
        entry.density = value / entry.area
        do
            -- Proximity: gently falling (neighboring area ~4.5 km = 0.4); other continent like a 30 km trip (≈ 0.09)
            local near = (entry.m == here and 1) or (1 / (1 + (entry.distance or OTHER_CONTINENT) / NEAR_SCALE))
            entry.near = near
            if prof == "fishing" then
                -- Fishing: skill points do not depend on the area. Wanted is the most demanding area in which you
                -- still catch reliably (better fish, misses cost time: chance cubed), plus proximity;
                -- otherwise the starting areas (minimum skill -70) would always be on top
                local base = entry.kinds[1].req
                entry.score = value ^ 3 * (1 + (base + 70) / 100) * near
            else
                entry.score = entry.density * near
                -- if the skill is outside the map's good range, there are better ones: move back;
                -- within the range it counts how long it stays worthwhile (switch soon at the end of the range)
                if skill < entry.lo or skill > entry.hi then
                    entry.score = entry.score * 0.3
                else
                    -- only slightly: the falling chance is already in the value (otherwise counted twice)
                    entry.score = entry.score * (0.7 + 0.3 * (entry.hi - skill) / math.max(1, entry.hi - entry.lo))
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.m < b.m
    end)
    while limit and #list > limit do list[#list] = nil end
    return list
end

-- Diagnostics: /berufe sammeldebug [profession]
function BT.PrintGatherDebug(arg)
    local tag = "|cffffcc00BerufeTracker:|r "
    local m, x, y = PlayerMap()
    print(tag .. "Karte " .. tostring(m) .. " (" .. tostring(m and BT.MapName(m)) .. "), Position " .. tostring(x and string.format("%.3f, %.3f", x, y)))
    local rect = m and MapRect(m)
    print(tag .. "Kartengröße: " .. (rect and string.format("%.0f x %.0f, Kontinent %s", rect.w, rect.h, tostring(rect.continent)) or "unbekannt"))
    local learnedCount, learnedHere = 0, 0
    for lm, byName in pairs(BT.db.learnedNodes or {}) do
        for _, list in pairs(byName) do
            learnedCount = learnedCount + #list
            if lm == m then learnedHere = learnedHere + #list end
        end
    end
    print(tag .. "Selbst gelernte Fundstellen: " .. learnedCount .. " (hier " .. learnedHere .. ")")
    local profs = arg and BT.PROF_BY_KEY[arg] and { arg } or GATHER_PROFS
    local rec = BT.me and BT.db.chars[BT.me]
    for _, prof in ipairs(profs) do
        local skill = rec and rec.skills and rec.skills[prof]
        if skill and skill > 0 then
            print(tag .. BT.ProfTitle(BT.PROF_BY_KEY[prof]) .. " " .. skill .. ":")
            for i, e in ipairs(BT.GatherZones(prof, skill, 6)) do
                print(string.format("  %d. %s (%d) Wert %.0f, Anzahl %d, Fläche %s, Dichte %.1f, Entfernung %s, Nähe %.2f, Bereich %d-%d, Punkte %.1f",
                    i, BT.MapName(e.m), e.m, e.value, e.count, e.rect and string.format("%.1f", e.area) or ("~" .. string.format("%.1f", e.area)),
                    e.density, e.distance and string.format("%.0f", e.distance) or "-", e.near or 0, e.lo, e.hi, e.score))
            end
        end
    end
end

-- Skill color of a node/animal: red (not yet), orange, yellow, green, gray (no longer useful);
-- Fishing by catch chance. Color codes as in the profession window.
local COLOR_CODE = { red = "|cffff2020", orange = "|cffff8040", yellow = "|cffffff00", green = "|cff40bf40", gray = "|cff808080" }
BT.SKILL_COLOR = COLOR_CODE
local function KindColor(_prof, kind, skill)
    if kind.fish then
        local c = FishChance(skill, kind.req)
        return (c <= 0 and "red") or (c < 0.5 and "orange") or (c < 0.95 and "yellow") or "green"
    end
    if skill < kind.req then return "red" end
    if skill < kind.req + 25 then return "orange" end
    if skill < kind.req + 50 then return "yellow" end
    if skill < kind.req + 100 then return "green" end
    return "gray"
end
BT.GatherKindColor = KindColor

-- Color of an area: average of the gatherable nodes/animals (orange 3, yellow 2, green 1, weighted by
-- count; e.g. Darkshore at Skinning 72: 176 orange, 203 yellow, 264 green -> yellow); red only if
-- nothing works yet, gray if nothing is useful anymore
local COLOR_VALUE = { orange = 3, yellow = 2, green = 1 }
function BT.ZoneColor(prof, m, skill)
    local sum, count, red = 0, 0, 0
    for _, kind in ipairs(MapNodes(prof)[m] or {}) do
        local c = KindColor(prof, kind, skill)
        if COLOR_VALUE[c] then
            sum, count = sum + COLOR_VALUE[c] * kind.count, count + kind.count
        elseif c == "red" then
            red = red + kind.count
        end
    end
    if count == 0 then return red > 0 and "red" or "gray" end
    local avg = sum / count
    return (avg >= 2.5 and "orange") or (avg >= 1.5 and "yellow") or "green"
end

-- All gathering professions of a map with skill range (Fishing: from = catches something, to = catches every time)
function BT.ZoneGatherRanges(m)
    local out = {}
    for _, prof in ipairs(GATHER_PROFS) do
        local kinds = MapNodes(prof)[m]
        if kinds then
            local lo, hi
            if prof == "fishing" then
                lo, hi = math.max(1, kinds[1].req), math.max(1, kinds[1].req + 95)
            else
                lo, hi = Range(prof, m, kinds)
            end
            out[#out + 1] = { prof = prof, lo = lo, hi = hi }
        end
    end
    return out
end

-- Line below the zone name of the world map (when hovering a zone, also together with Leatrix Maps)
local function ZoneLine(m)
    local rec = BT.me and BT.db and BT.db.chars[BT.me]
    local skills = rec and rec.skills or {}
    local parts = {}
    for _, r in ipairs(BT.ZoneGatherRanges(m)) do
        local skill = skills[r.prof]
        -- only professions the logged-in character has learned
        if skill and skill > 0 then
            local color = COLOR_CODE[BT.ZoneColor(r.prof, m, skill)]
            parts[#parts + 1] = color .. BT.ProfTitle(BT.PROF_BY_KEY[r.prof]) .. " " .. r.lo .. "-" .. r.hi .. "|r"
        end
    end
    return table.concat(parts, "  ")
end
BT.ZoneGatherLine = ZoneLine

local zoneLabel
local function AreaLabel()
    for provider in pairs(WorldMapFrame.dataProviders or {}) do
        if type(provider) == "table" and provider.Label then return provider.Label end
    end
end
local function UpdateZoneLabel()
    local map = WorldMapFrame
    local label = AreaLabel()
    local m
    if label and label:IsShown() and map.IsCanvasMouseFocus and map:IsCanvasMouseFocus() then
        local shown = map:GetMapID()
        local x, y = map:GetNormalizedCursorPosition()
        local info = x and C_Map.GetMapInfoAtPosition and C_Map.GetMapInfoAtPosition(shown, x, y)
        if info and info.mapID and info.mapID ~= shown then
            m = info.mapID
        else
            local own = C_Map.GetMapInfo and C_Map.GetMapInfo(shown)
            if own and own.mapType == 3 then m = shown end
        end
    end
    local text = m and ZoneLine(m) or ""
    if text == "" then zoneLabel:Hide() return end
    zoneLabel.text:SetText(text)
    zoneLabel:ClearAllPoints()
    local desc = label.Description
    local below = (desc and desc:IsShown() and (desc:GetText() or "") ~= "" and desc) or label.Name or label
    zoneLabel:SetPoint("TOP", below, "BOTTOM", 0, -2)
    zoneLabel:SetSize(zoneLabel.text:GetStringWidth() + 4, zoneLabel.text:GetStringHeight() + 2)
    zoneLabel:Show()
end
local function EnsureZoneLabel()
    if zoneLabel or not (WorldMapFrame and WorldMapFrame.ScrollContainer and C_Map) then return end
    zoneLabel = CreateFrame("Frame", nil, WorldMapFrame.ScrollContainer)
    zoneLabel:SetFrameStrata("HIGH")
    zoneLabel.text = zoneLabel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    zoneLabel.text:SetPoint("CENTER")
    zoneLabel.text:SetShadowOffset(1, -1)
    zoneLabel:Hide()
    local watch = CreateFrame("Frame", nil, WorldMapFrame)
    local wait = 0
    watch:SetScript("OnUpdate", function(_, delta)
        wait = wait + (delta or 0)
        if wait < 0.05 then return end
        wait = 0
        local ok = pcall(UpdateZoneLabel)
        if not ok then zoneLabel:Hide() end
    end)
end
BT.EnsureZoneLabel = EnsureZoneLabel

-- Color selection for spawn points and route (checkboxes on the world map): "Alle" or single skill colors
local function ColorFilter()
    local opt = BT.db and BT.db.opt.gatherColors
    if not opt or opt.all ~= false then return nil end -- all
    return opt
end

-- Spawn points of an area with skill color, filtered by the color selection (no selection: all colors)
local function GatherPointsOf(prof, m, skill, filter)
    local out = {}
    local off = BT.db and BT.db.opt.gatherNodeOff
    for _, kind in ipairs(MapNodes(prof)[m] or {}) do
        if not kind.fish and not (off and kind.node and off[kind.node.n]) then
            local color = KindColor(prof, kind, skill)
            if not filter or filter[color] then
                local chance = KindChance(prof, kind, skill)
                for _, p in ipairs(Points(kind)) do out[#out + 1] = { p[1], p[2], color = color, chance = chance, kind = kind } end
            end
        end
    end
    return out
end
-- for the recommendation: only what is still useful at the skill
local function UsefulPoints(prof, m, skill)
    return GatherPointsOf(prof, m, skill, { orange = true, yellow = true, green = true })
end
BT.GatherPoints = UsefulPoints
BT.GatherPointsOf = GatherPointsOf

-- Densest spot: the point with the most (chance-weighted) neighbors within 6 % of the map;
-- gray/red points count only a little (otherwise they would be equal)
local function Weight(p) return p.chance > 0 and p.chance or 0.05 end
local function Densest(points)
    local best, bestScore = nil, -1
    for i = 1, #points do
        local a, score = points[i], 0
        for j = 1, #points do
            local b = points[j]
            local dx, dy = a[1] - b[1], a[2] - b[2]
            if dx * dx + dy * dy < 0.0036 then score = score + Weight(b) end
        end
        if score > bestScore then best, bestScore = a, score end
    end
    return best
end
BT.GatherDensest = Densest

-- Route: nearest neighbor from the densest spot, then 2-opt (resolve crossings) and Or-opt (move single
-- points to a better place), each until nothing improves any more. Distances in the real
-- proportions of the map (width/height in yards, otherwise the route would be distorted).
local function Tour(points, start, aspect)
    local n = #points
    if n < 3 then return points end
    local ax = aspect or 1 -- width/height of the map
    local X, Y = {}, {}
    local used, order = {}, {}
    local cur = 1
    for i = 1, n do
        X[i], Y[i] = points[i][1] * ax, points[i][2]
        if points[i] == start then cur = i end
    end
    used[cur] = true
    order[1] = cur
    for _ = 2, n do
        local bi, bd
        for i = 1, n do
            if not used[i] then
                local dx, dy = X[i] - X[cur], Y[i] - Y[cur]
                local d = dx * dx + dy * dy
                if not bd or d < bd then bi, bd = i, d end
            end
        end
        used[bi] = true
        cur = bi
        order[#order + 1] = cur
    end
    local sqrt = math.sqrt
    local function D(a, b) local dx, dy = X[a] - X[b], Y[a] - Y[b] return sqrt(dx * dx + dy * dy) end
    if n <= 900 then
        for _ = 1, 80 do
            local improved = false
            -- 2-opt: swap edges (i,i+1) and (k,k+1) if shorter
            for i = 1, n - 2 do
                local a, b = order[i], order[i + 1]
                local dab = D(a, b)
                for k = i + 2, (i == 1) and (n - 1) or n do
                    local c, d = order[k], order[k % n + 1]
                    if D(a, c) + D(b, d) < dab + D(c, d) - 1e-12 then
                        local l, r = i + 1, k
                        while l < r do order[l], order[r] = order[r], order[l]; l, r = l + 1, r - 1 end
                        improved = true
                        b = order[i + 1]
                        dab = D(a, b)
                    end
                end
            end
            -- Or-opt: take out one point and put it between two others if shorter
            for i = 1, n do
                local prev, p, nxt = order[(i - 2) % n + 1], order[i], order[i % n + 1]
                local gain = D(prev, p) + D(p, nxt) - D(prev, nxt)
                local bestJ, bestCost
                for j = 1, n do
                    local u, v = order[j], order[j % n + 1]
                    if u ~= p and v ~= p then
                        local cost = D(u, p) + D(p, v) - D(u, v)
                        if cost < gain - 1e-12 and (not bestCost or cost < bestCost) then bestJ, bestCost = j, cost end
                    end
                end
                if bestJ then
                    local target = order[bestJ]
                    table.remove(order, i)
                    for j = 1, #order do
                        if order[j] == target then table.insert(order, j + 1, p) break end
                    end
                    improved = true
                end
            end
            if not improved then break end
        end
    end
    local out = {}
    for i, idx in ipairs(order) do out[i] = points[idx] end
    return out
end
BT.GatherTour = Tour

-- Active gathering professions on the map (several at once possible). Only Herbalism and Mining are ever drawn
-- (world map, minimap) or offered in the selection panel; this list is the single source of truth for that.
-- Skinning and Fishing zones in the route only open the map.
-- opt.gatherProfs = { [profession] = true } (nil = display off); opt.gatherMap = last clicked area.
local OVERLAY_PROFS = { "herbalism", "mining" }
local OVERLAY_SET = {}
for _, prof in ipairs(OVERLAY_PROFS) do OVERLAY_SET[prof] = true end
local ActiveProfs
-- the display counts as on only if at least one drawable profession is selected
local function OverlayOn()
    return #ActiveProfs() > 0
end
-- Drops entries of professions that are no longer drawn (old saved variables: skinning) so no stale state remains
local function Sanitize()
    local opt = BT.db and BT.db.opt
    if not opt then return end
    if type(opt.gatherProfs) == "table" then
        for prof in pairs(opt.gatherProfs) do
            if not OVERLAY_SET[prof] then opt.gatherProfs[prof] = nil end
        end
        if not next(opt.gatherProfs) then opt.gatherProfs, opt.gatherMap = nil, nil end
    else
        opt.gatherProfs = nil
    end
    if type(opt.gatherMap) == "table" and not OVERLAY_SET[opt.gatherMap.prof] then opt.gatherMap = nil end
end
BT.GatherSanitize = Sanitize
function ActiveProfs()
    local opt = BT.db and BT.db.opt
    local out = {}
    if not opt then return out end
    local set = opt.gatherProfs
    if not set and opt.gatherMap and opt.gatherMap.prof then set = { [opt.gatherMap.prof] = true } end
    for _, prof in ipairs(OVERLAY_PROFS) do if set and set[prof] then out[#out + 1] = prof end end
    return out
end
BT.GatherActiveProfs = ActiveProfs
BT.GatherOverlayOn = OverlayOn
-- for callers that only want to know whether anything is shown at all
local function Current()
    return OverlayOn() and (BT.db.opt.gatherMap or {}) or nil -- {} when only the panel selection is active
end

-- Points for the route: only what gives skill points (orange/yellow/green), unless only red/gray is selected;
-- also without outliers (nearest neighbor more than three times as far as usual and over 6 % of the map) - they remain
-- visible as points but do not force a long detour (e.g. single islands)
local function RoutePoints(points, aspect)
    local useful = {}
    for _, p in ipairs(points) do
        if p.color == "orange" or p.color == "yellow" or p.color == "green" then useful[#useful + 1] = p end
    end
    local base = #useful > 0 and useful or points
    -- each spawn point only once: several ore types often share the same spot (the game rolls the ore);
    -- duplicate points make the route needlessly long and the route search slow
    local seen, unique = {}, {}
    for _, p in ipairs(base) do
        local key = math.floor(p[1] * 1000 + 0.5) * 1000 + math.floor(p[2] * 1000 + 0.5)
        if not seen[key] then seen[key] = true unique[#unique + 1] = p end
    end
    base = unique
    local n = #base
    if n < 6 then return base end
    local ax = aspect or 1
    local nearest = {}
    for i = 1, n do
        local best
        for j = 1, n do
            if i ~= j then
                local dx, dy = (base[i][1] - base[j][1]) * ax, base[i][2] - base[j][2]
                local d = dx * dx + dy * dy
                if not best or d < best then best = d end
            end
        end
        nearest[i] = math.sqrt(best or 0)
    end
    local sorted = {}
    for i = 1, n do sorted[i] = nearest[i] end
    table.sort(sorted)
    local limit = math.max(sorted[math.floor(n / 2) + 1] * 3, 0.06 * ax)
    local out = {}
    for i = 1, n do if nearest[i] <= limit then out[#out + 1] = base[i] end end
    return #out >= 3 and out or base
end
BT.GatherRoutePoints = RoutePoints

-- One single route through all points (on request no separate routes per group); as a list so that drawing
-- and cache stay the same
local function Tours(points, aspect)
    if #points < 3 then return {} end
    return { Tour(points, Densest(points), aspect) }
end
BT.GatherTours = Tours

-- Spawn points and route per map: if a gathering area is active, every zone map (and the minimap of the zone
-- you are in) shows the points and route for the same profession at the current skill, not only the clicked area
local cache, cacheVersion = {}, 0
local DRAW_RANK = { gray = 1, red = 2, green = 3, yellow = 4, orange = 5 } -- drawn later = on top
local function LiveSkill(prof)
    local rec = BT.me and BT.db.chars[BT.me]
    local skill = rec and rec.skills and rec.skills[prof]
    local sel = BT.db.opt.gatherMap
    return (skill and skill > 0) and skill or (sel and sel.prof == prof and sel.skill) or 1
end
local function BuildFor(m, prof)
    prof = prof or ActiveProfs()[1]
    if not (prof and OVERLAY_SET[prof] and m and MapNodes(prof)[m]) then return nil end
    local skill = LiveSkill(prof)
    local f = ColorFilter()
    local fkey = f and table.concat({ f.gray and "g" or "", f.green and "G" or "", f.yellow and "y" or "", f.orange and "o" or "", f.red and "r" or "" }) or "all"
    -- deselected materials belong to the key (even if they were changed without a rebuild)
    local offNames = {}
    for name in pairs(BT.db.opt.gatherNodeOff or {}) do offNames[#offNames + 1] = name end
    table.sort(offNames)
    local key = prof .. ":" .. m .. ":" .. skill .. ":" .. fkey .. ":" .. cacheVersion .. ":" .. table.concat(offNames, ",")
    local c = cache[prof .. ":" .. m]
    if c and c.key == key then return c end
    local pts = GatherPointsOf(prof, m, skill, f)
    -- several ore types share the same spots (the game rolls the ore when it spawns): draw the most useful
    -- color last, so it lies on top (before, red tin covered orange copper on every shared spot)
    for i, p in ipairs(pts) do p.order = i end
    table.sort(pts, function(a, b)
        local ra, rb = DRAW_RANK[a.color] or 0, DRAW_RANK[b.color] or 0
        if ra ~= rb then return ra < rb end
        return a.order < b.order
    end)
    c = { points = pts, key = key, prof = prof }
    local rect = MapRect(m)
    local aspect = rect and rect.w / rect.h or 1.5
    local route = RoutePoints(pts, aspect)
    c.tours = Tours(route, aspect)
    c.tour = c.tours[1] -- largest group
    cache[prof .. ":" .. m] = c
    return c
end
BT.GatherOverlayFor = BuildFor

-- Combined route (Herbalism + Mining together, if both are active and opt.gatherCombine is not off):
-- one route through the route points of all active professions with a route
local comboCache = {}
local function CombineOn()
    local opt = BT.db and BT.db.opt
    if not opt or opt.gatherCombine == false then return false end
    return #ActiveProfs() >= 2
end
BT.GatherCombineOn = CombineOn
local function CombinedTour(m, builds)
    local keys = {}
    for _, b in ipairs(builds) do keys[#keys + 1] = b.key end
    if #keys < 2 then return nil end
    local key = table.concat(keys, "|")
    local c = comboCache[m]
    if c and c.key == key then return c.tours end
    local rect = MapRect(m)
    local aspect = rect and rect.w / rect.h or 1.5
    local all = {}
    for _, b in ipairs(builds) do
        for _, p in ipairs(b.points) do all[#all + 1] = p end
    end
    local route = RoutePoints(all, aspect)
    local tours = Tours(route, aspect)
    comboCache[m] = { key = key, tours = tours }
    return tours
end
BT.GatherCombinedTour = CombinedTour
local function Rebuild()
    for k in pairs(cache) do cache[k] = nil end
    cacheVersion = cacheVersion + 1
end
BT.GatherRebuild = function()
    Rebuild()
    for k in pairs(comboCache) do comboCache[k] = nil end
    if BT.RefreshGatherOverlay then BT.RefreshGatherOverlay() end
end

-- Dense spots of an area: the densest, then the densest outside 12 % around the previous ones (at most 5)
local function Spots(points, max)
    local rest, spots = {}, {}
    for i, p in ipairs(points) do rest[i] = p end
    while #rest > 0 and #spots < (max or 5) do
        local s = Densest(rest)
        spots[#spots + 1] = s
        local keep = {}
        for _, p in ipairs(rest) do
            local dx, dy = p[1] - s[1], p[2] - s[2]
            if dx * dx + dy * dy >= 0.0144 then keep[#keep + 1] = p end
        end
        rest = keep
    end
    return spots
end
BT.GatherSpots = Spots

-- Click on an area: add the profession to the map and open the area's map (there you see all
-- spawn points and the route; a waypoint would be redundant). Professions that are not drawn (Skinning,
-- Fishing) only open the map and leave the current display untouched.
function BT.ShowGatherZone(prof, zone, skill)
    local opt = BT.db.opt
    if OVERLAY_SET[prof] then
        opt.gatherProfs = opt.gatherProfs or {}
        opt.gatherProfs[prof] = true
        opt.gatherMap = { prof = prof, m = zone.m, skill = skill }
        opt.gatherHidden, opt.gatherPanelHidden = nil, nil
        Rebuild()
    end
    if C_Map and C_Map.OpenWorldMap and not (InCombatLockdown and InCombatLockdown()) then pcall(C_Map.OpenWorldMap, zone.m) end
    if BT.RefreshGatherOverlay then BT.RefreshGatherOverlay() end
end

-- Display on/off (right-click on minimap button, map button or a gathering area): the selection (professions,
-- materials, colors) is kept, only points and routes on world map and minimap are hidden or shown;
-- hiding also collapses the selection panel on the map, showing expands it again
function BT.ToggleGatherDisplay()
    local opt = BT.db.opt
    if not OverlayOn() then return end -- nothing selected: nothing to show or hide
    if opt.gatherHidden then
        opt.gatherHidden, opt.gatherPanelHidden = nil, nil
        print("|cffffcc00BerufeTracker:|r " .. L["Fundpunkte und Rundwege eingeblendet"])
    else
        opt.gatherHidden, opt.gatherPanelHidden = true, true
        print("|cffffcc00BerufeTracker:|r " .. L["Fundpunkte und Rundwege ausgeblendet"])
    end
    if BT.RefreshGatherOverlay then BT.RefreshGatherOverlay() end
    if BT.RefreshUI then BT.RefreshUI() end
end

-- Right-click on an area: remove this profession from the map (without profession: display completely off)
function BT.HideGatherZone(prof)
    local opt = BT.db.opt
    if not OverlayOn() then return end
    if prof and opt.gatherProfs then
        opt.gatherProfs[prof] = nil
        if opt.gatherMap and opt.gatherMap.prof == prof then opt.gatherMap = nil end
        if not next(opt.gatherProfs) then opt.gatherProfs, opt.gatherMap = nil, nil end
    else
        opt.gatherProfs, opt.gatherMap = nil, nil
    end
    Rebuild()
    if BT.RefreshGatherOverlay then BT.RefreshGatherOverlay() end
    print("|cffffcc00BerufeTracker:|r " .. L["Sammelgebiet ausgeblendet"])
end

-- World map: points and route on the map canvas (also with OpenMap, then via world coordinates)
local COLORS = { orange = { 1, 0.5, 0.25 }, yellow = { 1, 1, 0 }, green = { 0.25, 0.85, 0.25 }, gray = { 0.6, 0.6, 0.6 },
    red = { 1, 0.15, 0.15 } }

-- Selection panel on the world map (bottom left, a bit higher: other addons' coordinate bars sit at the very bottom):
-- All, Gray, Green, Yellow, Orange, Red; "Alle" grays out the others
-- per profession its own line color and point shape (herbs square, ore diamond)
local PROF_STYLE = {
    herbalism = { line = { 0.55, 1, 0.55, 0.7 }, rotate = 0 },
    mining = { line = { 0.55, 0.8, 1, 0.75 }, rotate = math.pi / 4 },
}
local colorPanel
local PANEL_ORDER = { "all", "gray", "green", "yellow", "orange", "red" }
local PANEL_LABEL = { all = L["Alle"], gray = L["Grau"], green = L["Grün"], yellow = L["Gelb"], orange = L["Orange"], red = L["Rot"] }
local function ColorOptions()
    local opt = BT.db.opt
    opt.gatherColors = opt.gatherColors or { all = true, green = true, yellow = true, orange = true }
    return opt.gatherColors
end
-- Icons: professions and materials (material from the data; herbs without own data record fixed, otherwise profession icon)
local PROF_ICON = { herbalism = "Trade_Herbalism", mining = "Trade_Mining" }
local NODE_ICON = { ["Grabmoos"] = "INV_Misc_Herb_07", ["Winterbiss"] = "INV_Misc_Flower_03", ["Geisterpilz"] = "INV_Mushroom_08",
    ["Bergsilbersalbei"] = "INV_Misc_Herb_MountainSilverSage", ["Eiskappe"] = "INV_Misc_Herb_IceCap",
    ["Schwarzer Lotus"] = "INV_Misc_Herb_BlackLotus" }
local function IconPath(name) return "Interface\\Icons\\" .. name end
local function NodeIcon(node, prof)
    local item = node.item and BT.ITEMS and BT.ITEMS[node.item]
    if item and item.icon then return IconPath(item.icon) end
    -- no icon in the data (e.g. Gold Ore, Truesilver Ore): ask the game via the item ID
    if item and item.id then
        local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
        local ok, icon = pcall(get or function() end, item.id)
        icon = ok and Plain(icon)
        if icon then return icon end
    end
    return IconPath(NODE_ICON[node.n] or PROF_ICON[prof] or "INV_Misc_QuestionMark")
end
BT.GatherNodeIcon = NodeIcon
-- Short name for the selection: "Goldvorkommen" -> "Gold", "Kleines Thoriumvorkommen" -> "Kleines Thorium"
local function ShortNodeName(node)
    local name = BT.NodeName({ n = node.n, id = node.ids[1] })
    for _, suffix in ipairs({ "vorkommen", "ablagerung", " Vein", " Deposit", " Lode" }) do
        if #name > #suffix + 2 and name:sub(-#suffix) == suffix then
            name = name:sub(1, -#suffix - 1)
            break
        end
    end
    return name
end
BT.GatherShortNodeName = ShortNodeName

-- Checkbox with icon between box and name; the name is clickable too
local function AddIcon(box, size)
    box.icon = box:CreateTexture(nil, "ARTWORK")
    box.icon:SetSize(size, size)
    box.icon:SetPoint("LEFT", box, "RIGHT", 1, 0)
    box.label:ClearAllPoints()
    box.label:SetPoint("LEFT", box.icon, "RIGHT", 3, 0)
end

local function Learned(prof)
    local rec = BT.me and BT.db.chars[BT.me]
    return rec and rec.skills and (rec.skills[prof] or 0) > 0
end
local function NodeBox(i)
    local box = colorPanel.nodeBoxes[i]
    if box then return box end
    box = CreateFrame("CheckButton", nil, colorPanel, "UICheckButtonTemplate")
    box:SetSize(18, 18)
    box.label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    AddIcon(box, 16)
    -- fixed width: names that are too long are truncated instead of running into the neighboring column
    box.label:SetWidth(142)
    box.label:SetJustifyH("LEFT")
    if box.label.SetWordWrap then box.label:SetWordWrap(false) end
    if box.SetHitRectInsets then box:SetHitRectInsets(0, -160, 0, 0) end
    box:SetScript("OnClick", function(self)
        local opt = BT.db.opt
        opt.gatherNodeOff = opt.gatherNodeOff or {}
        opt.gatherNodeOff[self.nodeName] = (not self:GetChecked()) and true or nil
        if not next(opt.gatherNodeOff) then opt.gatherNodeOff = nil end
        Rebuild()
        if BT.RefreshGatherOverlay then BT.RefreshGatherOverlay() end
    end)
    colorPanel.nodeBoxes[i] = box
    return box
end

local COLUMN, PER_COLUMN = 182, 6
local PROF_Y, NODE_Y = -26, -52 -- spacing: heading -> professions -> materials
local function RefreshPanel()
    if not colorPanel then return end
    -- one column per gathering profession: at the top checkbox with icon and name, below it its materials (only when
    -- active; more than 6 -> another column). Professions without nodes on the map and unlearned ones: dimmed
    local active = {}
    for _, prof in ipairs(ActiveProfs()) do active[prof] = true end
    local m = colorPanel.map
    local off = BT.db.opt.gatherNodeOff or {}
    local x, maxRows, used = 4, 0, 0
    local starts = {} -- x start of each profession column (for the separators)
    for _, prof in ipairs(OVERLAY_PROFS) do
        local box = colorPanel.profBoxes[prof]
        local onMap = m and MapNodes(prof)[m] ~= nil
        local show = onMap or Learned(prof) or active[prof]
        box:SetShown(show and true or false)
        local c, k = PROF_STYLE[prof].line, Learned(prof) and 1 or 0.55
        box.label:SetTextColor(c[1] * k, c[2] * k, c[3] * k)
        if box.icon and box.icon.SetDesaturated then box.icon:SetDesaturated(not Learned(prof)) end
        if show then
            starts[#starts + 1] = x
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", colorPanel, "TOPLEFT", x, PROF_Y)
            box:SetChecked(active[prof] == true)
            local list, seen = {}, {}
            if active[prof] then
                for _, kind in ipairs((m and MapNodes(prof)[m]) or {}) do
                    if kind.node and not seen[kind.node.n] then
                        seen[kind.node.n] = true
                        list[#list + 1] = kind
                    end
                end
                table.sort(list, function(a, b)
                    if a.req ~= b.req then return a.req < b.req end
                    return a.node.n < b.node.n
                end)
            end
            for i, kind in ipairs(list) do
                used = used + 1
                local nb = NodeBox(used)
                nb.nodeName = kind.node.n
                local color = KindColor(prof, kind, LiveSkill(prof))
                nb.label:SetText(BT.SKILL_COLOR[color] .. ShortNodeName(kind.node) .. "|r")
                nb.icon:SetTexture(NodeIcon(kind.node, prof))
                nb:SetChecked(not off[kind.node.n])
                nb:ClearAllPoints()
                nb:SetPoint("TOPLEFT", colorPanel, "TOPLEFT", x + math.floor((i - 1) / PER_COLUMN) * COLUMN,
                    NODE_Y - ((i - 1) % PER_COLUMN) * 19)
                nb:Show()
            end
            maxRows = math.max(maxRows, math.min(#list, PER_COLUMN))
            x = x + math.max(1, math.ceil(#list / PER_COLUMN)) * COLUMN
        end
    end
    for i = used + 1, #colorPanel.nodeBoxes do colorPanel.nodeBoxes[i]:Hide() end
    -- combined route: only if at least two professions with a route are active (Herbalism + Mining)
    local routeProfs = #ActiveProfs()
    local combo = colorPanel.comboBox
    combo:SetShown(routeProfs >= 2)
    combo:ClearAllPoints()
    -- next to the color row at the bottom (after "Rot")
    combo:SetPoint("BOTTOMLEFT", colorPanel, "BOTTOMLEFT", 4 + #PANEL_ORDER * 72 + 12, 3)
    combo:SetChecked(BT.db.opt.gatherCombine ~= false)
    local bottomWidth = 4 + #PANEL_ORDER * 72 + (routeProfs >= 2 and 12 + 190 or 0)
    colorPanel:SetWidth(math.max(bottomWidth, x + 4))
    local height = -NODE_Y + 30 + maxRows * 19 + (maxRows > 0 and 4 or 0)
    colorPanel:SetHeight(height)
    -- vertical separators between the profession columns (from the profession checkbox to above the color row)
    for i = 2, #starts do
        local line = colorPanel.separators[i - 1]
        if not line then
            line = colorPanel:CreateTexture(nil, "ARTWORK")
            line:SetColorTexture(0.6, 0.6, 0.6, 0.5)
            line:SetWidth(1)
            colorPanel.separators[i - 1] = line
        end
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", colorPanel, "TOPLEFT", starts[i] - 5, PROF_Y + 2)
        line:SetHeight(height + PROF_Y - 2 - 28)
        line:Show()
    end
    for i = #starts, #colorPanel.separators do colorPanel.separators[i]:Hide() end
    local o = ColorOptions()
    for _, key in ipairs(PANEL_ORDER) do
        local box = colorPanel.boxes[key]
        if key == "all" then
            box:SetChecked(o.all ~= false)
        else
            box:SetChecked(o[key] == true)
            local on = o.all == false
            if box.SetEnabled then box:SetEnabled(on) end
            local c = COLORS[key]
            local k = on and 1 or 0.55
            box.label:SetTextColor(c[1] * k, c[2] * k, c[3] * k)
        end
    end
end
local function EnsurePanel()
    if colorPanel or not (WorldMapFrame and WorldMapFrame.ScrollContainer) then return end
    -- button to show/hide the panel (as in Questie/ATT), bottom left; the panel sits to its right
    local button = CreateFrame("Button", "BerufeTracker_MapButton", WorldMapFrame.ScrollContainer)
    button:SetSize(30, 30)
    button:SetPoint("BOTTOMLEFT", WorldMapFrame.ScrollContainer, "BOTTOMLEFT", 8, 34)
    button:SetFrameLevel((WorldMapFrame.ScrollContainer:GetFrameLevel() or 1) + 4001)
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetAllPoints()
    button.bg:SetColorTexture(0, 0, 0, 0.7)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 2, -2)
    button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    button.icon:SetTexture("Interface\\Icons\\Trade_BlackSmithing")
    if button.SetHighlightTexture then button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD") end
    if button.RegisterForClicks then button:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            BT.ToggleGatherDisplay() -- display on/off, selection is kept
            return
        end
        BT.db.opt.gatherPanelHidden = not BT.db.opt.gatherPanelHidden or nil
        if BT.RefreshGatherOverlay then BT.RefreshGatherOverlay() end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("BerufeTracker")
        GameTooltip:AddLine(L["Klick: Auswahl für Fundpunkte und Rundweg ein-/ausblenden"], 1, 1, 1, true)
        if OverlayOn() then
            GameTooltip:AddLine(L["Rechtsklick: Fundpunkte und Rundwege ein-/ausblenden"], 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:Hide()
    local f = CreateFrame("Frame", nil, WorldMapFrame.ScrollContainer)
    f.button = button
    f:SetSize(440, 68)
    f:SetPoint("BOTTOMLEFT", button, "BOTTOMRIGHT", 4, 0)
    f:SetFrameLevel((WorldMapFrame.ScrollContainer:GetFrameLevel() or 1) + 4000)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.7)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.title:SetPoint("TOPLEFT", 6, -6)
    f.title:SetText("BerufeTracker: " .. L["Fundpunkte und Rundweg"])
    -- row "Berufe"
    f.profBoxes = {}
    f.nodeBoxes = {}
    f.separators = {}
    for _, prof in ipairs(OVERLAY_PROFS) do
        local box = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        box:SetSize(20, 20)
        box.label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        box.label:SetPoint("LEFT", box, "RIGHT", 1, 0)
        box.label:SetText(BT.ProfTitle(BT.PROF_BY_KEY[prof]))
        AddIcon(box, 18)
        box.icon:SetTexture(IconPath(PROF_ICON[prof]))
        local c = PROF_STYLE[prof].line
        box.label:SetTextColor(c[1], c[2], c[3])
        if box.SetHitRectInsets then box:SetHitRectInsets(0, -(COLUMN - 26), 0, 0) end -- whole column width clickable
        box:SetScript("OnClick", function(self)
            local opt = BT.db.opt
            if not opt.gatherProfs then
                opt.gatherProfs = {}
                for _, p in ipairs(ActiveProfs()) do opt.gatherProfs[p] = true end
            end
            opt.gatherProfs[prof] = self:GetChecked() and true or nil
            opt.gatherHidden = nil
            Rebuild()
            RefreshPanel()
            if BT.RefreshGatherOverlay then BT.RefreshGatherOverlay() end
            if BT.RefreshUI then BT.RefreshUI() end
        end)
        f.profBoxes[prof] = box
    end
    f.comboBox = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.comboBox:SetSize(20, 20)
    f.comboBox.label = f.comboBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.comboBox.label:SetPoint("LEFT", f.comboBox, "RIGHT", 1, 0)
    f.comboBox.label:SetText(L["Gemeinsamer Rundweg"])
    f.comboBox.label:SetTextColor(1, 0.82, 0)
    if f.comboBox.SetHitRectInsets then f.comboBox:SetHitRectInsets(0, -140, 0, 0) end
    f.comboBox:SetScript("OnClick", function(self)
        -- Lua pitfall: "x and false or nil" always yields nil; hence explicitly
        if self:GetChecked() then BT.db.opt.gatherCombine = nil else BT.db.opt.gatherCombine = false end
        if BT.RefreshGatherOverlay then BT.RefreshGatherOverlay() end
    end)
    f.boxes = {}
    local x = 4
    for _, key in ipairs(PANEL_ORDER) do
        local box = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        box:SetSize(20, 20)
        box:SetPoint("BOTTOMLEFT", x, 3)
        box.label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        box.label:SetPoint("LEFT", box, "RIGHT", 1, 0)
        box.label:SetText(PANEL_LABEL[key])
        -- the name is clickable too: extend the checkbox's hit area over the label
        if box.SetHitRectInsets then box:SetHitRectInsets(0, -48, 0, 0) end
        box:SetScript("OnClick", function(self)
            local o = ColorOptions()
            if key == "all" then o.all = self:GetChecked() and true or false
            else o[key] = self:GetChecked() and true or false end
            RefreshPanel()
            Rebuild()
            if BT.RefreshGatherOverlay then BT.RefreshGatherOverlay() end
        end)
        f.boxes[key] = box
        -- fixed width per entry (the text width is often not known yet while the map is built)
        x = x + 72
    end
    f:SetWidth(math.max(x + 4, 484))
    f.comboBox:Hide()
    colorPanel = f
    f:Hide()
    RefreshPanel()
end
BT.GatherColorPanel = function() EnsurePanel() return colorPanel end
BT.GatherMapButton = function() EnsurePanel() return colorPanel and colorPanel.button end
BT.GatherRefreshPanel = function() RefreshPanel() end
local mapLayer, pinPool, linePool = nil, {}, {}
local drawn
local function CanvasPos(canvas, m, x, y, shownMap)
    local api = _G.OpenMapAPI
    if api and api.IsStitched and api.IsStitched() then
        local u, v = api.WorldFromMap(m, x, y)
        if not u then return nil end
        local cx, cy = api.MapFromWorld(shownMap, u, v)
        if not cx then return nil end
        return cx * canvas:GetWidth(), -cy * canvas:GetHeight()
    end
    if shownMap ~= m then return nil end
    return x * canvas:GetWidth(), -y * canvas:GetHeight()
end

local function HideWorld()
    for _, t in ipairs(pinPool) do t:Hide() end
    for _, l in ipairs(linePool) do l:Hide() end
    drawn = nil
end

local function DrawWorldMap()
    if not (WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame:IsShown()) then return end
    local canvas = WorldMapFrame:GetCanvas()
    local shown = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    EnsurePanel()
    if colorPanel then
        -- button on every map with herbs or ores (even if nothing is switched on yet),
        -- the panel next to it, unless it was hidden via the button
        local here = false
        for _, prof in ipairs(OVERLAY_PROFS) do
            if MapNodes(prof)[shown] then here = true end
        end
        colorPanel.button:SetShown(here)
        local showPanel = here and not BT.db.opt.gatherPanelHidden
        if showPanel and (not colorPanel:IsShown() or colorPanel.map ~= shown) then
            colorPanel.map = shown
            RefreshPanel()
        end
        colorPanel:SetShown(showPanel and true or false)
    end
    if not OverlayOn() or BT.db.opt.gatherHidden then
        HideWorld()
        return
    end
    local builds, keys = {}, {}
    for _, prof in ipairs(ActiveProfs()) do
        local b = BuildFor(shown, prof)
        if b then builds[#builds + 1] = b keys[#keys + 1] = b.key end
    end
    local stamp = table.concat(keys, "|") .. ":" .. tostring(CombineOn()) .. ":" .. tostring(shown) .. ":" .. canvas:GetWidth() .. ":" .. canvas:GetHeight()
    if stamp == drawn then return end
    drawn = stamp
    if not mapLayer then
        mapLayer = CreateFrame("Frame", nil, canvas)
        mapLayer:SetAllPoints(canvas)
    end
    -- above the map icons of other addons (Questie, ATT ...), which often show the same herbs/ores
    mapLayer:SetFrameLevel(math.min(9000, canvas:GetFrameLevel() + 3000))
    for _, tex in ipairs(pinPool) do tex:Hide() end
    for _, l in ipairs(linePool) do l:Hide() end
    local scale = math.max(6, canvas:GetWidth() / 220)
    local used, lines = 0, 0
    local combined = CombineOn() and CombinedTour(shown, builds) or nil
    local tours = {}
    for _, tour in ipairs(combined or {}) do tours[#tours + 1] = { tour = tour, line = { 1, 0.82, 0, 0.75 } } end
    for _, built in ipairs(builds) do
        local style = PROF_STYLE[built.prof] or PROF_STYLE.herbalism
        for _, p in ipairs(built.points) do
            local x, y = CanvasPos(canvas, shown, p[1], p[2], shown)
            if x then
                used = used + 1
                local tex = pinPool[used]
                if not tex then
                    tex = mapLayer:CreateTexture(nil, "OVERLAY")
                    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
                    pinPool[used] = tex
                end
                local c = COLORS[p.color]
                tex:SetVertexColor(c[1], c[2], c[3], 0.9)
                tex:SetSize(scale, scale)
                if tex.SetRotation then tex:SetRotation(style.rotate) end
                tex:ClearAllPoints()
                tex:SetPoint("CENTER", canvas, "TOPLEFT", x, y)
                tex:Show()
            end
        end
        if not combined then
            for _, tour in ipairs(built.tours or {}) do tours[#tours + 1] = { tour = tour, line = style.line } end
        end
    end
    for _, entry in ipairs(tours) do
        local tour, style = entry.tour, { line = entry.line }
        if tour and #tour > 1 and mapLayer.CreateLine then
            local n = #tour
            for i = 1, n do
                local a, b = tour[i], tour[i % n + 1]
                local x1, y1 = CanvasPos(canvas, shown, a[1], a[2], shown)
                local x2, y2 = CanvasPos(canvas, shown, b[1], b[2], shown)
                if x1 and x2 then
                    lines = lines + 1
                    local l = linePool[lines]
                    if not l then
                        l = mapLayer:CreateLine(nil, "ARTWORK")
                        linePool[lines] = l
                    end
                    l:SetColorTexture(style.line[1], style.line[2], style.line[3], style.line[4])
                    l:SetThickness(math.max(1.5, scale / 4))
                    l:SetStartPoint("TOPLEFT", canvas, x1, y1)
                    l:SetEndPoint("TOPLEFT", canvas, x2, y2)
                    l:Show()
                end
            end
        end
    end
end

-- Minimap: points within range (diameter in yards per zoom level as with HereBeDragons pins)
local OUTDOOR = { [0] = 466 + 2 / 3, [1] = 400, [2] = 333 + 1 / 3, [3] = 266 + 2 / 3, [4] = 200, [5] = 133 + 1 / 3 }
local INDOOR = { [0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50 }
local miniPool = {}
local function DrawMinimap()
    local sel = Current()
    local used = 0
    local m, px, py
    if sel and BT.db.opt.gatherHidden then sel = nil end
    if sel and Minimap and Minimap.GetZoom then m, px, py = PlayerMap() end
    for _, prof in ipairs(sel and ActiveProfs() or {}) do
        local built = BuildFor(m, prof)
        local rect = m and MapRect(m)
        local style = PROF_STYLE[prof]
        if built and px and rect then
            local zoom = Minimap:GetZoom()
            local indoor = GetCVar and tonumber(GetCVar("minimapZoom") or "") ~= zoom
            local diameter = (indoor and INDOOR or OUTDOOR)[zoom] or 466
            local radius = Minimap:GetWidth() / 2
            local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
            local facing = rotate and GetPlayerFacing and Plain(GetPlayerFacing()) or nil
            local sin, cos = facing and math.sin(facing), facing and math.cos(facing) -- once per frame, not per point
            for _, p in ipairs(built.points) do
                local dx = (p[1] - px) * rect.w
                local dy = (p[2] - py) * rect.h
                if facing then dx, dy = dx * cos - dy * sin, dx * sin + dy * cos end
                local ox, oy = dx / (diameter / 2) * radius, -dy / (diameter / 2) * radius
                if ox * ox + oy * oy < (radius - 4) ^ 2 then
                    used = used + 1
                    local t = miniPool[used]
                    if not t then
                        t = Minimap:CreateTexture(nil, "OVERLAY")
                        t:SetTexture("Interface\\Buttons\\WHITE8X8")
                        t:SetSize(5, 5)
                        miniPool[used] = t
                    end
                    local c = COLORS[p.color]
                    t:SetVertexColor(c[1], c[2], c[3], 0.95)
                    if t.SetRotation then t:SetRotation(style.rotate) end
                    t:ClearAllPoints()
                    t:SetPoint("CENTER", Minimap, "CENTER", ox, oy)
                    t:Show()
                end
            end
        end
    end
    for i = used + 1, #miniPool do miniPool[i]:Hide() end
end

function BT.RefreshGatherOverlay()
    drawn = nil
    pcall(DrawWorldMap)
    pcall(DrawMinimap)
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
pcall(loader.RegisterEvent, loader, "LOOT_OPENED")
loader:SetScript("OnEvent", function(_, event)
    if event == "LOOT_OPENED" then
        pcall(BT.LearnNodeHere)
        return
    end
    pcall(Sanitize)
    pcall(EnsureZoneLabel)
end)

local driver = CreateFrame("Frame")
local elapsed = 0
driver:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + (delta or 0)
    if elapsed < 0.2 then return end
    elapsed = 0
    if not Current() then
        if #miniPool > 0 and miniPool[1]:IsShown() then pcall(DrawMinimap) end
        pcall(DrawWorldMap) -- hides points, maintains map button and panel
        return
    end
    pcall(DrawWorldMap)
    pcall(DrawMinimap)
end)
