-- HorseSpotsTool (UE4SS Lua mod) for THPS 1+2 and THPS 3+4 (both games share these classes)
--
-- SHUFFLE BAG: in HORSE, every HORSE-eligible start on the level is used once before any start repeats.
--   How: the game picks randomly among starts whose GameModeFlags has the HORSE bit (1<<13) and reads the
--   flags at pick time. After each challenge's placement we clear the HORSE bit on the start just used; when
--   all are used we restore them (except the last one, held back for one pick so it can't repeat back-to-back).
--   Fail-safe: if anything can't be identified, nothing is changed and the game behaves as stock.
--
-- Keys (game window focused):
--   Ctrl+L : write all player starts in the current level to out/starts_<level>.csv
--   Ctrl+P : append the active skater's position/rotation (+ nearest start) to out/captures.csv
-- Automatic:
--   on each HORSE game start : out/starts_<level>.csv (so every level played gets recorded)
--   on each HORSE placement  : one line in out/horse_turns.csv
-- Files are written under ue4ss/Mods/HorseSpotsTool/out/ (relative to the game's Binaries\Win64).

local OUT = "ue4ss/Mods/HorseSpotsTool/out/"
local HORSE_MODE = 13 -- fallback; the real value is read from the game's ESubGameMode enum below
local HORSE_BIT = 1 << HORSE_MODE -- GameModeFlags bit (1<<mode) set = mode allowed
local SHUFFLE_BAG = true
local TRACE = false            -- detailed per-event trace to out/horse_events.csv (debug only)
local MAX_PLACE_DIST = 200     -- skater must be within this many cm of a start to count as "placed there"

-- TEST (debug only): per level, the ONLY starts that keep the HORSE bit, e.g. { Alcatraz = { AlcatrazPlayerStart12 = true } }
local TEST_ONLY_STARTS = {}

-- bag state: used/blocked are keyed by the start's full object path (unique even across streamed sub-levels)
local bag = { level = nil, used = {}, blocked = nil, last = nil }
local originalFlags = {} -- [startPath] = { level = ..., flags = <as loaded> }

-- ---------------------------------------------------------------- helpers
local function log(msg) print("[HorseSpotsTool] " .. msg .. "\n") end

local function safe(fn, ...)
    local args = { ... }
    local ok, e = pcall(function() fn(table.unpack(args)) end)
    if not ok then log("error: " .. tostring(e)) end
end

local function appendLine(path, line, header)
    local exists = io.open(path, "r")
    if exists then exists:close() end
    local f = io.open(path, "a")
    if not f then log("cannot open " .. path); return false end
    if not exists and header then f:write(header .. "\n") end
    f:write(line .. "\n"); f:close(); return true
end

-- look up ESubGameMode::Horse in the running game instead of trusting the constant
local function resolveHorseMode()
    local found
    local ok = pcall(function()
        StaticFindObject("/Script/Base.ESubGameMode"):ForEachName(function(name, value)
            if name:ToString():match("::Horse$") then found = value end
        end)
    end)
    if ok and math.type(found) == "integer" and found > 0 and found < 31 then
        HORSE_MODE = found; HORSE_BIT = 1 << found
        log("HORSE mode number read from game: " .. found)
    else
        log("could not read HORSE mode number; using " .. HORSE_MODE)
    end
end

-- "/Game/Environments/THPS4/Alcatraz/Alcatraz.Alcatraz:PersistentLevel.X" -> "Alcatraz"
local function packageLevel(obj)
    return obj:GetFullName():match("/Game/[^%.]+/([^/%.]+)%.[^:]+:PersistentLevel")
end

local function startName(s) return s:GetFullName():match("PersistentLevel%.([%w_]+)$") or s:GetFName():ToString() end

-- Searching for an object is slow, by class (FindAllOf) and by path (StaticFindObject) alike: about 22 ms each, more than
-- a whole frame. So: search once, keep the object, and check it before every use. IsValid is reliable for objects the game
-- has deleted (UE4SS keeps track of that), and comparing the name catches a new object that reuses the old one's place.
local kept = {}                        -- path -> { the object, its full name }
local function keep(path, o) kept[path] = { o, o:GetFullName() }; return o end
local function pathOf(o)
    local name = o:GetFullName()
    local path = name:match("^%S+%s+(.+)$") or name
    kept[path] = { o, name }
    return path
end
-- instant: only finds objects that went through pathOf or findByPath before, and still exist
local function byPath(path)
    local k = kept[path]
    if not k then return nil end
    if k[1]:IsValid() and k[1]:GetFullName() == k[2] then return k[1] end
    kept[path] = nil
    return nil
end
-- slow the first time: for classes, functions and default objects
local function findByPath(path)
    local o = byPath(path)
    if o then return o end
    local ok, found = pcall(StaticFindObject, path)
    if ok and found and found:IsValid() then return keep(path, found) end
    return nil
end
local paths = {}
local startPath = pathOf
local function remembered(key, search)
    local o = paths[key] and byPath(paths[key])
    if o then return o end
    o = search()
    paths[key] = o and pathOf(o) or nil
    return o
end

-- the live HORSE game mode (not the class default object), or nil when not in HORSE
local function searchGameMode()
    for _, gm in ipairs(FindAllOf("HorseGameMode") or {}) do
        if gm:IsValid() and not gm:GetFullName():find("Default__", 1, true) then return gm end
    end
    return nil
end

local function horseGameMode() return remembered("gamemode", searchGameMode) end

-- the map the HORSE game is running on (from the game mode, which lives in the persistent level)
local function currentLevel()
    local gm = horseGameMode()
    return gm and packageLevel(gm) or nil
end

local startPaths = nil                 -- paths of the placed starts; nil = search again
local function placedStarts()
    local out = {}
    if startPaths then
        for _, p in ipairs(startPaths) do
            local s = byPath(p)
            if s then table.insert(out, s) end
        end
        if #out > 0 then return out end
    end
    for _, s in ipairs(FindAllOf("PlayerStart") or {}) do
        if s:IsValid() and s:GetFullName():find(":PersistentLevel.", 1, true) then table.insert(out, s) end
    end
    startPaths = {}
    for _, s in ipairs(out) do table.insert(startPaths, startPath(s)) end
    return out
end

-- ---------------------------------------------------------------- flags
-- record original flags for any start we haven't seen yet (must run before we modify anything)
local function captureOriginals(level)
    for _, s in ipairs(placedStarts()) do
        local p = startPath(s)
        if originalFlags[p] == nil then
            local ok, flags = pcall(function() return s.GameModeFlags end)
            if ok and type(flags) == "number" then originalFlags[p] = { level = level, flags = flags, name = startName(s) } end
        end
    end
end

local function applyFlags()
    local level = currentLevel()
    if not level then return end                 -- not in a HORSE game: leave everything stock
    captureOriginals(level)
    local only = TEST_ONLY_STARTS[level]
    local changed = 0
    local starts = placedStarts()
    -- never leave the game without a HORSE start: if the bag would exclude every loaded one, ignore the bag
    local useBag = false
    if SHUFFLE_BAG and bag.level == level then
        for _, s in ipairs(starts) do
            local p = startPath(s)
            local o = originalFlags[p]
            if o and o.level == level and (o.flags & HORSE_BIT) ~= 0 and (not only or only[o.name])
                and not bag.used[p] and bag.blocked ~= p then useBag = true; break end
        end
    end
    for _, s in ipairs(starts) do
        local p = startPath(s)
        local o = originalFlags[p]
        if o and o.level == level then
            local want = o.flags
            if only then
                if only[o.name] then want = want | HORSE_BIT else want = want & ~HORSE_BIT end
            end
            if useBag and (bag.used[p] or bag.blocked == p) then
                want = want & ~HORSE_BIT
            end
            local ok, cur = pcall(function() return s.GameModeFlags end)
            if ok and type(cur) == "number" and cur ~= want then s.GameModeFlags = want; changed = changed + 1 end
        end
    end
    if changed > 0 and TRACE then log(string.format("%s: updated HORSE flags on %d starts", level, changed)) end
end

local function eligiblePaths(level)
    local only = TEST_ONLY_STARTS[level]
    local list = {}
    for _, s in ipairs(placedStarts()) do      -- only starts that are loaded right now can be picked
        local p = startPath(s)
        local o = originalFlags[p]
        if o and o.level == level and (o.flags & HORSE_BIT) ~= 0 and (not only or only[o.name]) then table.insert(list, p) end
    end
    return list
end

-- ---------------------------------------------------------------- placement / bag
local function activePawn()
    local ok, pawn = pcall(function() return horseGameMode():GetCurrentPlayerController().Pawn end)
    if ok and pawn and pawn:IsValid() then return pawn end
    for _, pc in ipairs(FindAllOf("PlayerController") or {}) do
        if pc:IsValid() then
            local pawn = pc.Pawn
            if pawn and pawn:IsValid() then return pawn end
        end
    end
    return nil
end

local function nearestStart(loc)
    local best, bestD = nil, math.huge
    for _, s in ipairs(placedStarts()) do
        local l = s:K2_GetActorLocation()
        local d = math.sqrt((l.X - loc.X) ^ 2 + (l.Y - loc.Y) ^ 2 + (l.Z - loc.Z) ^ 2)
        if d < bestD then best, bestD = s, d end
    end
    return best, bestD
end

local HEADER = "time,level,x,y,z,pitch,yaw,roll,nearest_start,dist_to_start,bag_note"
local function writePawnLine(file, level, pawn, s, d, note)
    local loc, rot = pawn:K2_GetActorLocation(), pawn:K2_GetActorRotation()
    appendLine(OUT .. file, string.format("%s,%s,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%s,%.1f,%s",
        os.date("%Y-%m-%d %H:%M:%S"), level or "unknown", loc.X, loc.Y, loc.Z, rot.Pitch, rot.Yaw, rot.Roll,
        s and startName(s) or "none", d or -1, note or ""), HEADER)
end

local function onPlacement()
    local level, pawn = currentLevel(), activePawn()
    if not level or not pawn then return end
    local s, d = nearestStart(pawn:K2_GetActorLocation())
    local note = ""
    if SHUFFLE_BAG and s and d <= MAX_PLACE_DIST then
        local p = startPath(s)
        captureOriginals(level)
        if bag.level ~= level then bag = { level = level, used = {}, blocked = nil, last = nil } end
        if bag.last == p then
            note = "same challenge"
        else
            bag.last = p
            if bag.blocked and bag.blocked ~= p then bag.blocked = nil end
            bag.used[p] = true
            local elig = eligiblePaths(level)
            local remaining = 0
            for _, e in ipairs(elig) do if not bag.used[e] then remaining = remaining + 1 end end
            if remaining == 0 then
                bag.used = {}; bag.blocked = p
                note = string.format("cycle done (%d spots); new cycle", #elig)
            else
                note = string.format("%d of %d left", remaining, #elig)
            end
            log(string.format("bag: %s on %s, %s", startName(s), level, note))
            applyFlags()
        end
    else
        note = "not at a start; bag unchanged"
    end
    writePawnLine("horse_turns.csv", level, pawn, s, d, note)
end

-- ---------------------------------------------------------------- dumps / capture
local function dumpStarts()
    local starts = placedStarts()
    if #starts == 0 then log("no PlayerStart actors found"); return end
    local level = currentLevel() or packageLevel(starts[1]) or "unknown"
    local path = OUT .. "starts_" .. level .. ".csv"
    local f = io.open(path, "w")
    if not f then log("cannot open " .. path); return end
    f:write("level,name,class,x,y,z,pitch,yaw,roll,game_mode_flags,horse_bit,original_flags,original_horse_bit,path\n")
    local n, nh = 0, 0
    for _, s in ipairs(starts) do
        local loc, rot = s:K2_GetActorLocation(), s:K2_GetActorRotation()
        local flags = 0
        pcall(function() local v = s.GameModeFlags; if type(v) == "number" then flags = v end end)
        local o = originalFlags[startPath(s)]
        local orig = o and o.flags or flags
        local oh = (orig & HORSE_BIT) ~= 0 and 1 or 0
        f:write(string.format("%s,%s,%s,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%d,%d,%d,%d,%s\n",
            level, startName(s), s:GetClass():GetFName():ToString(), loc.X, loc.Y, loc.Z, rot.Pitch, rot.Yaw, rot.Roll,
            flags, (flags & HORSE_BIT) ~= 0 and 1 or 0, orig, oh, startPath(s)))
        n = n + 1; nh = nh + oh
    end
    f:close()
    log(string.format("wrote %d starts (%d HORSE-eligible) to %s", n, nh, path))
end

local function capture()
    local pawn = activePawn()
    if not pawn then log("no pawn"); return end
    local s, d = nearestStart(pawn:K2_GetActorLocation())
    writePawnLine("captures.csv", currentLevel() or packageLevel(pawn), pawn, s, d, "capture")
    log("captured position")
end

-- ---------------------------------------------------------------- trace (debug)
local function traceEvent(name)
    if not TRACE then return end
    local pawn = activePawn()
    local where = "no-pawn"
    if pawn then
        local s, d = nearestStart(pawn:K2_GetActorLocation())
        where = string.format("%s@%.0f", s and startName(s) or "none", d)
    end
    appendLine(OUT .. "horse_events.csv", string.format("%s,%s,%s", os.date("%H:%M:%S"), name, where), "time,event,pawn_nearest_start")
end

-- ---------------------------------------------------------------- hooks
local hooked = false
local function tryHooks()
    if hooked then return end
    local ok = pcall(function()
        RegisterHook("/Script/Base.HorseGameMode:OnPlayerPawnReady", function()
            safe(traceEvent, "OnPlayerPawnReady")
            ExecuteWithDelay(500, function() ExecuteInGameThread(function() safe(onPlacement) end) end)
        end)
    end)
    if not ok then return end
    hooked = true
    for _, fn in ipairs({ "AdvanceGameplayState", "OnFadedToBlack", "ShowNextTurnUI", "ShowEndOfTurnUI" }) do
        pcall(function()
            RegisterHook("/Script/Base.HorseGameMode:" .. fn, function()
                safe(applyFlags)               -- keep flags right before every possible pick
                safe(traceEvent, fn)
            end)
        end)
    end
    log("hooked HorseGameMode events")
end

resolveHorseMode()
tryHooks()
NotifyOnNewObject("/Script/Base.HorseGameMode", function()
    paths, startPaths, kept = {}, nil, {}    -- new game mode = new level
    tryHooks()
    ExecuteWithDelay(200, function() ExecuteInGameThread(function() safe(applyFlags) end) end)
    ExecuteWithDelay(1500, function() ExecuteInGameThread(function() safe(dumpStarts) end) end)
end)
local applyQueued = false                -- a level creates its starts in a burst: handle them once, together
NotifyOnNewObject("/Script/Base.AlcatrazPlayerStart", function()
    startPaths = nil
    if applyQueued then return end
    applyQueued = true
    ExecuteWithDelay(100, function() ExecuteInGameThread(function()
        applyQueued, startPaths = false, nil
        safe(applyFlags)
    end) end)
end)
ExecuteInGameThread(function() safe(applyFlags) end) -- also on (hot) reload

RegisterKeyBind(Key.L, { ModifierKey.CONTROL }, function() ExecuteInGameThread(function() safe(dumpStarts) end) end)
RegisterKeyBind(Key.P, { ModifierKey.CONTROL }, function() ExecuteInGameThread(function() safe(capture) end) end)

log("loaded: shuffle bag=" .. tostring(SHUFFLE_BAG) .. ", trace=" .. tostring(TRACE) .. "; Ctrl+L starts, Ctrl+P capture")
