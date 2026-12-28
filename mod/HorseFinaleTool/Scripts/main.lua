-- HorseFinaleTool (UE4SS Lua mod) for THPS 1+2 and THPS 3+4
--
-- When a HORSE game is lost, replaces the small "You are a HORSE!" line on the last screen with a big two-line version
-- like the original games: it starts gray and normal sized, then grows toward the viewer and turns red.
--   How: two extra text boxes (the game's own text style, copied from the line they replace) are added to that screen,
--   and the original line is made transparent. Nothing else on the screen moves. Other turns are untouched.
-- Settings: finale.txt in this mod's folder, re-read every time. Log: out/finale_log.txt.
-- If the boxes can't be made (or crashed the game last time), the game's own line is left as it is.
-- To switch the mod off, remove enabled.txt from its folder.

local DIR = "ue4ss/Mods/HorseFinaleTool/"
local OUT = DIR .. "out/"
local GUARD = OUT .. "guard.txt"       -- says "trying" only while the boxes are being made
local HIDDEN, SHOWN = 1, 3             -- ESlateVisibility: Collapsed, HitTestInvisible
local GRAY = { 0.35, 0.35, 0.35 }
local RED = { 1.0, 0.02, 0.02 }
local SETTINGS = {
    seconds = 2.16,                    -- length of the animation
    top_size = 2.125, word_size = 3.375,   -- final size, as a multiple of the normal line
    top_y = 0.635, word_y = 0.755,     -- centre of each line (0 = top of the screen, 1 = bottom)
}

-- ---------------------------------------------------------------- helpers
local function append(file, line)
    local f = io.open(OUT .. file, "a")
    if f then f:write(line .. "\n"); f:close() end
end
local function log(msg)
    print("[HorseFinaleTool] " .. msg .. "\n")
    append("finale_log.txt", os.date("%Y-%m-%d %H:%M:%S ") .. msg)
end
local function safe(fn, ...)
    local ok, e = pcall(fn, ...)
    if not ok then log("error: " .. tostring(e)) end
    return ok
end
local function readFile(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local t = f:read("a"); f:close(); return t
end
local function writeFile(path, text)
    local f = io.open(path, "w")
    if f then f:write(text); f:close() end
end
local function settings()
    local t, s = readFile(DIR .. "finale.txt") or "", {}
    for k, default in pairs(SETTINGS) do
        local v = tonumber(t:match("%f[%w_]" .. k .. "%s*=%s*([%d%.]+)"))
        s[k] = v and v > 0 and v or default
    end
    return s
end

local function liveAll(class, wanted)
    local out = {}
    for _, o in ipairs(FindAllOf(class) or {}) do
        if o:IsValid() then
            local name = o:GetFullName()
            if not name:find("Default__", 1, true) and (not wanted or name:find(wanted, 1, true)) then table.insert(out, o) end
        end
    end
    return out
end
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
local function remembered(key, search)
    local o = paths[key] and byPath(paths[key])
    if o then return o end
    o = search()
    paths[key] = o and pathOf(o) or nil
    return o
end

local function later(ms, fn) ExecuteWithDelay(ms, function() ExecuteInGameThread(function() safe(fn) end) end) end

-- ---------------------------------------------------------------- the end-of-turn screen
local screenPaths = nil                -- nil = search again
local opened = nil                     -- path of the results screen the game last opened (it tells us, see hookBlueprint)
local function screens()
    local out = {}
    if opened then                     -- no need to search
        local w = byPath(opened)
        return w and { w } or out
    end
    if screenPaths then
        for _, p in ipairs(screenPaths) do
            local w = byPath(p)
            if w then table.insert(out, w) end
        end
        if #out > 0 then return out end
    end
    out = liveAll("Menu_Horse_End_Turn_C", "/Engine/Transient")
    screenPaths = {}
    for _, w in ipairs(out) do table.insert(screenPaths, pathOf(w)) end
    return out
end

local function canvasOf(widget)
    local p = widget:GetParent()
    for _ = 1, 10 do
        if not p or not p:IsValid() then return nil end
        if p:GetFullName():match("^CanvasPanel ") then return p end
        p = p:GetParent()
    end
    return nil
end

local mine = {}                        -- full names of our boxes
local run = 0                          -- goes up whenever a running animation must stop
local shownThisGame = false

-- take our boxes off and give the game its own line back (the screen may be reused for the next game)
local function cleanUp()
    run = run + 1
    shownThisGame = false
    if not next(mine) then return end
    for _, screen in ipairs(screens()) do
        safe(function()
            local status = screen.TurnStatusTextBox
            local canvas = canvasOf(status)
            for i = canvas:GetChildrenCount() - 1, 0, -1 do
                local c = canvas:GetChildAt(i)
                if c and c:IsValid() and mine[c:GetFullName()] then c:RemoveFromParent() end
            end
            status:SetRenderOpacity(1.0)
        end)
    end
    mine = {}
end

local WIDGETS = "/Script/UMG.Default__WidgetBlueprintLibrary"

-- a text box in the style of `status`, centred on (0.5, y); returns it and the scale that gives the wanted size
local function makeBox(screen, status, canvas, text, y, size)
    local pc = screen:GetOwningPlayer()
    if not pc or not pc:IsValid() then pc = liveAll("PlayerController")[1] end
    local box = findByPath(WIDGETS):Create(screen, status:GetClass(), pc)
    if not box or not box:IsValid() then error("text box was not created") end
    for _, prop in ipairs({ "Style", "Color", "Shadow", "Outline", "OverrideOutlineColor", "OutlineColor", "Justification" }) do
        pcall(function() box[prop] = status[prop] end)
    end
    local wanted = math.floor(size + 0.5)
    pcall(function() box.OverrideFontSize = true; box.FontSizeOverride = wanted end) -- a real big font stays sharp
    box:SetVisibility(HIDDEN)
    canvas:AddChildToCanvas(box)
    mine[box:GetFullName()] = true
    local slot = box.Slot
    slot:SetAutoSize(true)
    slot:SetAnchors({ Minimum = { X = 0.5, Y = y }, Maximum = { X = 0.5, Y = y } })
    slot:SetAlignment({ X = 0.5, Y = 0.5 })
    slot:SetPosition({ X = 0.0, Y = 0.0 })
    local inner = box.TextBlock_InputTextField
    inner:SetText(FText(text))
    pcall(function()                   -- heavy black shadow for depth
        local d = math.max(3, wanted * 0.07)
        inner:SetShadowOffset({ X = d, Y = d })
        inner:SetShadowColorAndOpacity({ R = 0.0, G = 0.0, B = 0.0, A = 1.0 })
    end)
    local got = inner.Font.Size
    return box, (type(got) == "number" and got > 0) and wanted / got or 1.0
end

local function splitText(full, word)
    full = full:gsub("%s+", " "):gsub("^ ", ""):gsub("[ !%.]+$", ""):upper()
    word = (word or ""):upper()
    if word ~= "" and full:sub(-#word - 1) == " " .. word then
        local top = full:sub(1, #full - #word):gsub(" $", "")
        if top ~= "" then return top, word end
    end
    return nil, full
end

local function nextFrame(fn)
    if not pcall(ExecuteInGameThreadAfterFrames, 1, fn) then
        ExecuteWithDelay(16, function() ExecuteInGameThread(fn) end)
    end
end

-- 0..1 -> 0..1 with a small overshoot near the end, so it "pops"
local function pop(t)
    local u, c = t - 1, 1.2
    return 1 + (c + 1) * u * u * u + c * u * u
end

local function animate(parts, seconds)
    run = run + 1
    -- The first frames only draw the text at its starting size, so the game can prepare the big letters before anything
    -- moves; and a late frame slows the motion for a moment instead of making it jump.
    local id, last, elapsed, settle = run, os.clock(), 0, 6
    local function step()
        if id ~= run then return end
        local now = os.clock()
        if settle > 0 then settle = settle - 1 else elapsed = elapsed + math.min(now - last, 0.034) end
        last = now
        local t = math.min(elapsed / seconds, 1)
        local grow = pop(t)
        local ok = safe(function()
            for _, p in ipairs(parts) do
                if not p.box:IsValid() then error("text box went away") end
                local s = p.fit * (p.from + (1 - p.from) * grow)
                p.box:SetRenderScale({ X = s, Y = s })
                p.box:SetColorAndOpacity({ R = GRAY[1] + (RED[1] - GRAY[1]) * t, G = GRAY[2] + (RED[2] - GRAY[2]) * t,
                                           B = GRAY[3] + (RED[3] - GRAY[3]) * t, A = 1.0 })
                p.box:SetVisibility(SHOWN)
            end
        end)
        if ok and t < 1 then nextFrame(step) end
    end
    step()
end

local function showFinale(screen, word)
    local status = screen.TurnStatusTextBox
    if not status or not status:IsValid() then error("status line not found") end
    local canvas = canvasOf(status)
    if not canvas then error("no canvas on this screen") end
    local source = status.TextBlock_InputTextField
    local text = source:GetText():ToString()
    local s = settings()
    local base = source.Font.Size
    if type(base) ~= "number" or base <= 0 then base = 40 end
    local top, big = splitText(text, word)
    local fit = math.min(1, 19 / math.max(#big, 1))     -- very long words get a smaller font

    writeFile(GUARD, "trying")
    local parts = {}
    local function add(t, y, size)
        local box, scale = makeBox(screen, status, canvas, t, y, base * size)
        table.insert(parts, { box = box, fit = scale, from = math.min(1 / size, 1) })
    end
    local ok, e = pcall(function()
        if top then add(top, s.top_y, s.top_size) end
        add(big, s.word_y, s.word_size * fit)
        status:SetRenderOpacity(0.0)
    end)
    if not ok then cleanUp(); error(e) end
    writeFile(GUARD, "ok")
    log(string.format("shown: '%s' / '%s', base font %s", top or "", big, tostring(base)))
    animate(parts, s.seconds)
end

-- ---------------------------------------------------------------- when to show it
local broken = readFile(GUARD) == "trying"

local function gameState() return remembered("gamestate", function() return liveAll("HorseGameState")[1] end) end

-- The game keeps blank copies of this screen around (they say "SWITCH TURNS"), and the real one comes up a moment after
-- the turn ends. The real one is visible and its line ends with the HORSE word.
local function findScreen(word)
    for _, w in ipairs(screens()) do
        local ok, match = pcall(function()
            return w:IsVisible() and (splitText(w.TurnStatusTextBox.TextBlock_InputTextField:GetText():ToString(), word)) ~= nil
        end)
        if ok and match then return w end
    end
    return nil
end

local function describeScreens()
    for _, w in ipairs(screens()) do
        safe(function()
            log(string.format("  candidate %s visible=%s gameover=%s text='%s'", w:GetFullName():match("[^%.]+$"), tostring(w:IsVisible()),
                tostring(w.IsGameOver), w.TurnStatusTextBox.TextBlock_InputTextField:GetText():ToString()))
        end)
    end
end

local waiting = nil                    -- the `run` a wait belongs to; a new game cancels it
local function waitForScreen(id, triesLeft)
    if id ~= run or broken or shownThisGame then waiting = nil; return end
    local gs = gameState()
    local word = gs and gs.HorseWord:ToString() or ""
    local screen = word ~= "" and findScreen(word)
    if screen then
        waiting = nil
        local ok, e = pcall(showFinale, screen, word)
        shownThisGame = ok
        if not ok then
            broken = true
            log("failed, leaving the game's own line: " .. tostring(e))
        end
    elseif triesLeft > 0 then
        if triesLeft % 5 == 0 then screenPaths = nil end   -- a new copy may have been made: search again now and then
        later(200, function() waitForScreen(id, triesLeft - 1) end)
    else
        waiting = nil
        log("game over, but the end screen was not found (word '" .. word .. "')")
        describeScreens()
    end
end

local function check()
    if broken or shownThisGame or waiting == run then return end
    local gs = gameState()
    if not gs or gs.bGameOver ~= true then return end
    waiting = run
    screenPaths = nil
    waitForScreen(run, 40)
end

local lastEnd = -10
local function turnEnded()
    if os.clock() - lastEnd < 0.5 then return end
    lastEnd = os.clock()
    if opened then return end          -- the game will tell us when the screen opens
    for _, ms in ipairs({ 150, 700, 1500, 3000 }) do later(ms, check) end
end

-- the game's blueprint replaces these functions, so its own versions are hooked too (once that class is loaded)
local BP = "/Game/Shared/GameModes/BP_HorseGameMode.BP_HorseGameMode_C"
local hookedClass = nil
local function hookBlueprint()
    local class = findByPath(BP)
    if not class or not class:IsValid() or class:GetAddress() == hookedClass then return end
    hookedClass = class:GetAddress()
    for _, fn in ipairs({ "ShowEndOfTurnUI", "PrepareForOutro" }) do
        if not pcall(RegisterHook, BP .. ":" .. fn, turnEnded) then log("could not hook " .. fn) end
    end
    pcall(RegisterHook, "/Game/UI/Widgets/Horse/Menu_Horse_End_Turn.Menu_Horse_End_Turn_C:Show", function(context)
        safe(function() opened = pathOf(context:get()) end)
        for _, ms in ipairs({ 50, 400, 1200 }) do later(ms, check) end
    end)
end

local hooked = false
local function tryHooks()
    if hooked then return end
    hooked = pcall(RegisterHook, "/Script/Base.HorseGameMode:OnPlayerPawnReady", function()
        later(50, function() cleanUp(); hookBlueprint(); gameState(); findByPath(WIDGETS) end)
    end)
    if not hooked then return end
    for _, fn in ipairs({ "ShowEndOfTurnUI", "PrepareForOutro" }) do
        pcall(RegisterHook, "/Script/Base.HorseGameMode:" .. fn, turnEnded)
    end
end

tryHooks()
NotifyOnNewObject("/Script/Base.HorseGameMode", function() paths, screenPaths = {}, nil; tryHooks() end)
NotifyOnNewObject("/Script/Engine.GameModeBase", function() run = run + 1 end) -- level change: stop animating
log(broken and "loaded, but switched off: it didn't finish last time (delete out/guard.txt to retry)" or "loaded")
