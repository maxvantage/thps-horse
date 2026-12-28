-- HorseTurnsTool (UE4SS Lua mod) for THPS 1+2 and THPS 3+4
--
-- HORSE normally needs two button presses between turns: one on the results screen, one on the next player's screen.
-- This presses the first one itself (keeping that screen invisible) and adds a recap to the next player's screen:
-- "Player 2 went for 100 and made it". The last screen of a game is never skipped.
--   How: the game tells us when it opens the results screen (nothing is searched for or polled while someone is still
--   rolling, because that stutters). When the results screen is up, call its own Continue action, then check that the game moved on
--   (AdvanceGameplayState runs). If it doesn't after two tries, the screen is made visible again for a normal press.
-- Settings: turns.txt in this mod's folder, re-read every turn (merge=0 switches it off). Log: out/turns_log.txt.

local DIR = "ue4ss/Mods/HorseTurnsTool/"
local OUT = DIR .. "out/"
local GUARD = OUT .. "guard.txt"       -- says "trying" only while Continue is being pressed for the player
local YELLOW_GUARD = OUT .. "yellow_guard.txt"       -- same, while the recap with a yellow score is first being made
local HIDDEN, SHOWN = 1, 3             -- ESlateVisibility: Collapsed, HitTestInvisible
local END, NEXT = "Menu_Horse_End_Turn", "Menu_Horse_Next_Turn"
local TICK, RETRY, GIVE_UP = 50, 1.5, 7.0      -- ms, seconds, seconds (counted from when the screen opens)
local SEARCH_EVERY, SEARCHES = 2500, 8  -- ms; only if the game has never told us about a screen opening
local GRAY, RED = { 0.35, 0.35, 0.35 }, { 1.0, 0.02, 0.02 }     -- an earned letter goes from gray to red, like the big ending
local SETTINGS = {
    merge = 1,                         -- 0 = leave the game's two screens alone
    pause_ms = 100,                    -- wait this long after the results screen is up
    recap_y = 0.73, recap_size = 30,   -- recap line: height on the screen (0 = top, 1 = bottom) and font size
    letter_size = 1.5,                 -- an earned letter grows to this many times the size of the line...
    letter_seconds = 1.3, letter_delay = 0.4,      -- ...in this time, after this wait (the screen is still fading in)
}

-- ---------------------------------------------------------------- helpers
-- while someone is still rolling, log lines wait in memory (note) and are written on the next player's screen (flush)
local notes = {}
local function note(msg) table.insert(notes, os.date("%Y-%m-%d %H:%M:%S ") .. msg) end
local function flush()
    if #notes == 0 then return end
    print("[HorseTurnsTool] " .. table.concat(notes, "\n[HorseTurnsTool] ") .. "\n")
    local f = io.open(OUT .. "turns_log.txt", "a")
    if f then f:write(table.concat(notes, "\n") .. "\n"); f:close() end
    notes = {}
end
local function log(msg) note(msg); flush() end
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
    local t, s = readFile(DIR .. "turns.txt") or "", {}
    for k, default in pairs(SETTINGS) do
        s[k] = tonumber(t:match("%f[%w_]" .. k .. "%s*=%s*([%d%.]+)")) or default
    end
    return s
end
local function later(ms, fn) ExecuteWithDelay(ms, function() ExecuteInGameThread(function() safe(fn) end) end) end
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
-- slow (walks every object), so only used as a fallback, and only between turns
local function search(class, wanted)
    local out = {}
    for _, o in ipairs(FindAllOf(class) or {}) do
        if o:IsValid() then
            local name = o:GetFullName()
            if not name:find("Default__", 1, true) and (not wanted or name:find(wanted, 1, true)) then table.insert(out, o) end
        end
    end
    return out
end
local statePath = nil
local function gameState()
    local gs = statePath and byPath(statePath)
    if not gs then
        gs = search("HorseGameState")[1]
        statePath = gs and pathOf(gs) or nil
    end
    return gs
end
local function commas(n)
    local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (s:gsub("^,", ""))
end

-- ---------------------------------------------------------------- finding the two screens
local told = false                     -- true once the game has told us about a screen opening
local seen = {}                        -- END/NEXT -> path of the screen the game last opened (told by the hooks below)
local function onScreen(w)
    local ok, yes = pcall(function() return w:IsVisible() end)
    return ok and yes == true
end
local function findScreen(kind, maySearch)
    local w = seen[kind] and byPath(seen[kind])
    if w and onScreen(w) then return w end
    if not maySearch then return nil end
    for _, o in ipairs(search(kind .. "_C", "/Engine/Transient")) do
        local ok, parent = pcall(function() return o:GetParent() end)
        if onScreen(o) and ok and parent and parent:IsValid() then    -- blank copies the game keeps aren't in anything
            seen[kind] = pathOf(o)
            return o
        end
    end
    return nil
end

local faded = {}                       -- paths of screens we made invisible
local function reveal()
    for p in pairs(faded) do
        local w = byPath(p)
        if w then safe(function() w:SetRenderOpacity(1.0) end) end
    end
    faded = {}
end
local function fade(w)
    local p = pathOf(w)
    if faded[p] then return end
    faded[p] = true
    w:SetRenderOpacity(0.0)
end

-- ---------------------------------------------------------------- the results screen
local broken = readFile(GUARD) == "trying"
local job = 0                          -- goes up when a turn ends or a new game starts; older waits then stop
local waiting = false                  -- between the end of a turn and the game moving on
local recap = nil
local popRun = 0                       -- goes up whenever a running letter animation must stop

local function statusText(screen)
    local ok, t = pcall(function() return screen.TurnStatusTextBox.TextBlock_InputTextField:GetText():ToString() end)
    return ok and t or ""
end

-- the screen that ends the game must stay: any one of these signs is enough
local function isFinal(gs, screen)
    if gs.bGameOver == true then return true end
    if not screen then return false end
    if screen.IsGameOver == true then return true end
    local word = gs.HorseWord:ToString():upper()
    local text = statusText(screen):gsub("[ !%.]+$", ""):upper()
    return word ~= "" and text:sub(-#word - 1) == " " .. word
end

local function earnedLetter(screen)
    local ok, s = pcall(function() return screen.EarnedLetter:ToString() end)
    return ok and s or ""
end

local function describe(gs, screen)
    local who = gs:IsPlayer1Turn() and "Player 1" or "Player 2"
    local target, score = gs.PreviousComboScoreToBeat, gs.CurrentTurnScore
    if type(target) ~= "number" or type(score) ~= "number" then return nil end
    if target <= 0 then                -- this player was setting the score
        return score > 0 and who .. " set the score at " .. commas(score) or who .. " didn't set a score"
    end
    local text = who .. " went for " .. commas(target)
    if gs.bEarnedLetterThisTurn ~= true then return text .. " and made it" end
    local letter = earnedLetter(screen)
    return text .. " and missed it\n" .. (letter ~= "" and "Earned the letter " .. letter or "Earned a letter")
end

-- the button's own "clicked" function; the number in its name can differ between the games
local clickName = nil
local function findClick()
    local class = "/Game/UI/Widgets/Horse/" .. END .. "." .. END .. "_C:"
    for i = 0, 30 do
        local name = "BndEvt__Button_Continue_K2Node_ComponentBoundEvent_" .. i .. "_OnButtonClickedEvent__DelegateSignature"
        if findByPath(class .. name) then clickName = name; return end
    end
end
local function pressContinue(screen)
    if not clickName then findClick() end
    if not clickName then error("the Continue action was not found") end
    screen[clickName](screen)
end

local current = settings()             -- read between turns, not while someone is rolling
local proven = false                   -- pressing Continue has worked since the game was started
local endedAt = 0

-- the results screen is open (or a search found it): wait until it's ready, then press Continue
local skipping = nil                   -- the job that is already doing this
local function skipResults()
    if not waiting or skipping == job then return end
    skipping = job
    local id, began, upSince, pressedAt, presses = job, os.clock(), nil, nil, 0
    local function stop(msg)
        waiting = false
        reveal()
        if msg then log(msg) end
    end
    local step
    local function guarded()
        if not safe(step) then broken = true; stop("switched off until the next launch") end
    end
    function step()
        if id ~= job or not waiting then return end     -- moved on (by us or by the player), or a new game
        local now = os.clock()
        local gs = gameState()
        if not gs then return stop("no HORSE game state") end
        local screen = findScreen(END, false)
        if isFinal(gs, screen) then recap = nil; return stop() end
        if screen then
            fade(screen)
            upSince = upSince or now
            -- a letter was earned, but the screen hasn't been filled in yet: too early to tell whether the game is over
            local filled = gs.bEarnedLetterThisTurn ~= true or earnedLetter(screen) ~= ""
            if filled and now - upSince >= current.pause_ms / 1000 and (not pressedAt or now - pressedAt >= RETRY) then
                if presses == 2 then
                    broken = true
                    return stop("the game didn't move on; showing its own screen from now on")
                end
                recap = describe(gs, screen)
                presses, pressedAt = presses + 1, now
                if not proven then writeFile(GUARD, "trying") end
                pressContinue(screen)
                if not proven then writeFile(GUARD, "ok") end
                proven = true
                note(string.format("pressed Continue (try %d; screen opened %.2f s after the turn ended, pressed %.2f s later; %s): %s",
                    presses, began - endedAt, now - began, told and "told by the game" or "searched", (tostring(recap):gsub("\n", " / "))))
            end
        end
        if now - began > GIVE_UP then
            return stop("gave up waiting: screen " .. (screen and "up, text '" .. statusText(screen) .. "'" or "not visible"))
        end
        later(TICK, guarded)
    end
    guarded()
end

local boxes = {}                       -- path of a next-player screen -> { piece name -> path of our text box on it }
-- take the last recap off; the game may use the same next-player screen again
local function hideRecap()
    popRun = popRun + 1
    for _, mine in pairs(boxes) do
        for _, p in pairs(mine) do
            local box = byPath(p)
            if box then box:SetVisibility(HIDDEN); box:SetRenderOpacity(1.0) end
        end
    end
end

local lastEnd = -10
local function turnEnded()
    if os.clock() - lastEnd < 0.5 then return end
    lastEnd, endedAt = os.clock(), os.clock()
    recap = nil
    safe(hideRecap)                    -- also when switched off, or the old text would stay
    if broken or current.merge == 0 then return end
    job = job + 1
    waiting = true
    if told then return end            -- the game will say when the screen opens; until then, do nothing at all
    local id, tries = job, 0
    local function look()
        if id ~= job or not waiting or told then return end
        tries = tries + 1
        if findScreen(END, true) then skipResults()
        elseif tries < SEARCHES then later(SEARCH_EVERY, look)
        else waiting = false end
    end
    later(SEARCH_EVERY, look)
end

-- ---------------------------------------------------------------- the recap on the next player's screen
local function canvasOf(widget)
    local p = widget:GetParent()
    for _ = 1, 10 do
        if not p or not p:IsValid() then return nil end
        if p:GetFullName():match("^CanvasPanel ") then return p end
        p = p:GetParent()
    end
    return nil
end

local WIDGETS = "/Script/UMG.Default__WidgetBlueprintLibrary"
local plain = readFile(YELLOW_GUARD) == "trying"   -- true: one white text box instead of pieces with a yellow score

-- a hidden text box in the style of `like`, centred on (0.5, recap_y); made once per screen
local function piece(screen, name, like, size)
    local mine = boxes[pathOf(screen)]
    local box = mine[name] and byPath(mine[name])
    if box then return box end
    local canvas = canvasOf(screen.Text_SetMatch)
    if not canvas then error("no canvas on the next player's screen") end
    local pc = screen:GetOwningPlayer()
    if not pc or not pc:IsValid() then pc = search("PlayerController")[1] end
    box = findByPath(WIDGETS):Create(screen, like:GetClass(), pc)
    if not box or not box:IsValid() then error("recap line was not created") end
    for _, prop in ipairs({ "Style", "Color", "Shadow", "Outline", "OverrideOutlineColor", "OutlineColor", "Justification" }) do
        pcall(function() box[prop] = like[prop] end)
    end
    pcall(function() box.OverrideFontSize = true; box.FontSizeOverride = size end)
    box:SetVisibility(HIDDEN)
    canvas:AddChildToCanvas(box)
    mine[name] = pathOf(box)
    local slot = box.Slot
    slot:SetAutoSize(true)
    slot:SetAnchors({ Minimum = { X = 0.5, Y = current.recap_y }, Maximum = { X = 0.5, Y = current.recap_y } })
    slot:SetAlignment({ X = 0.5, Y = 0.5 })
    slot:SetPosition({ X = 0.0, Y = 0.0 })
    local got = box.TextBlock_InputTextField.Font.Size
    if type(got) == "number" and got > 0 and got ~= size then
        box:SetRenderScale({ X = size / got, Y = size / got })
    end
    pcall(function() box.TextBlock_InputTextField:SetJustification(1) end)      -- centred
    return box
end

local function setText(box, text) box.TextBlock_InputTextField:SetText(FText(text)) end

-- the earned letter: starts gray and as big as the rest of the line, then grows toward the viewer and turns red
local function nextFrame(fn)
    if not pcall(ExecuteInGameThreadAfterFrames, 1, fn) then
        ExecuteWithDelay(16, function() ExecuteInGameThread(fn) end)
    end
end
local function popLetter(box, fit, from)
    popRun = popRun + 1
    local id, last, elapsed = popRun, os.clock(), -current.letter_delay
    local function step()
        if id ~= popRun then return end
        local now = os.clock()
        elapsed = elapsed + math.min(now - last, 0.034)        -- a late frame slows the motion instead of making it jump
        last = now
        local t = math.max(0, math.min(elapsed / math.max(current.letter_seconds, 0.01), 1))
        local ok = safe(function()
            if not box:IsValid() then popRun = popRun + 1; return end
            local u = t - 1                                    -- 0..1 with a small overshoot near the end
            local s = fit * (from + (1 - from) * (1 + 2.2 * u * u * u + 1.2 * u * u))
            box:SetRenderScale({ X = s, Y = s })
            box:SetColorAndOpacity({ R = GRAY[1] + (RED[1] - GRAY[1]) * t, G = GRAY[2] + (RED[2] - GRAY[2]) * t,
                                     B = GRAY[3] + (RED[3] - GRAY[3]) * t, A = 1.0 })
        end)
        if ok and t < 1 then nextFrame(step) end
    end
    step()
end

-- "words 1,234 words" on one line with the score in yellow, and optionally "Earned the letter H" under it, H in red. A text box has one
-- colour, so each part gets its own box; they are measured and put side by side. Returns false if they can't be measured.
local function showPieces(screen, size)
    local first, second = recap:match("^([^\n]*)\n?(.*)$")
    -- the player number is not the score
    local who, rest = first:match("^(Player %d)( .+)$")
    if not who then return false end
    local before, score, after = rest:match("^(.- )(%d[%d,]*)(.*)$")
    if not score then return false end
    before = who .. before
    local white, yellow = screen.Text_SetMatch, screen.Text_SetScoreValue
    local function trim(t) return (t:gsub("^ +", ""):gsub(" +$", "")) end
    local rows = { { { "before", white, trim(before) }, { "score", yellow, score }, { "after", white, trim(after or "") } },
                   { { "second", white, second } } }
    local earned, letter = second:match("^(Earned the letter) (.+)$")
    if letter then rows[2] = { { "second", white, earned }, { "letter", white, letter, true } } end
    local laid, height = {}, 0
    local big = math.floor(size * math.max(current.letter_size, 1) + 0.5)      -- a real big font stays sharp
    local popping = nil
    for r, row in ipairs(rows) do
        local parts, width = {}, 0
        for _, p in ipairs(row) do
            if p[3] ~= "" then
                local box = piece(screen, p[1], p[2], p[4] and big or size)
                setText(box, p[3])
                if p[4] then popping = box end
                box:SetRenderOpacity(0.0)
                box:SetVisibility(SHOWN)               -- hidden boxes have no size
                box:ForceLayoutPrepass()
                local d = box.TextBlock_InputTextField:GetDesiredSize()
                local w, h = d.X, d.Y
                if type(w) ~= "number" or type(h) ~= "number" or w < 1 or h < 1 then return false end
                if #parts > 0 then width = width + size * 0.38 end     -- a space
                table.insert(parts, { box = box, x = width + w / 2 })
                width = width + w
                if not p[4] then height = math.max(height, h) end
            end
        end
        laid[r] = { parts = parts, width = width }
    end
    local two = #laid[2].parts > 0
    for r, row in ipairs(laid) do
        for _, p in ipairs(row.parts) do
            p.box.Slot:SetPosition({ X = p.x - row.width / 2, Y = two and (r - 1.5) * height or 0.0 })
            if p.box ~= popping then p.box:SetRenderOpacity(1.0) end
        end
    end
    if popping then
        local got = popping.TextBlock_InputTextField.Font.Size
        popLetter(popping, type(got) == "number" and got > 0 and big / got or 1.0, size / big)
        popping:SetRenderOpacity(1.0)
    end
    return true
end

local yellowProven = false
local function showRecap(screen)
    local key = pathOf(screen)
    boxes[key] = boxes[key] or {}
    hideRecap()
    if not recap then return end
    local size = math.max(8, math.floor(current.recap_size + 0.5))
    if not plain and recap:gsub("^Player %d", ""):find("%d") then
        if not yellowProven then writeFile(YELLOW_GUARD, "trying") end
        local ok, shown = pcall(showPieces, screen, size)
        if not yellowProven then writeFile(YELLOW_GUARD, "ok"); yellowProven = true end
        if ok and shown then return end
        plain = true
        note("could not make the score yellow, using one white line: " .. tostring(shown))
        hideRecap()
    end
    local box = piece(screen, "all", screen.Text_SetMatch, size)
    setText(box, recap)
    box:SetVisibility(SHOWN)
end

local recapJob = 0
local function nextTurnScreen()
    if told then return end            -- handled when the game says the screen opened
    recapJob = recapJob + 1
    local id, tries = recapJob, 0
    local function look()
        if id ~= recapJob or broken or told or not recap then return end
        tries = tries + 1
        local screen = findScreen(NEXT, true)
        if screen then showRecap(screen); flush()
        elseif tries < 6 then later(500, look)
        else log("the next player's screen was not found") end
    end
    later(300, look)
end

-- ---------------------------------------------------------------- when things happen
local MODE = "/Script/Base.HorseGameMode"
local BP = "/Game/Shared/GameModes/BP_HorseGameMode.BP_HorseGameMode_C"

-- blueprint classes can only be hooked once they are loaded, and again if the game reloads them
local hookedClasses = {}
local END_CLASS = "/Game/UI/Widgets/Horse/" .. END .. "." .. END .. "_C"
local function hookClass(path, functions)
    local class = findByPath(path)
    if not class or class:GetAddress() == hookedClasses[path] then return end
    hookedClasses[path] = class:GetAddress()
    for fn, callback in pairs(functions) do
        if not pcall(RegisterHook, path .. ":" .. fn, callback) then log("could not hook " .. fn) end
    end
end

-- the game is opening one of the screens: note which one, and hide a results screen before it is ever drawn
local function opened(kind)
    return function(context)
        safe(function()
            local w = context:get()
            local path = pathOf(w)
            told, seen[kind] = true, path
            if broken then return end
            if kind == NEXT then
                later(1, function()
                    local screen = byPath(path)
                    if screen then showRecap(screen) end
                    flush()
                end)
            elseif waiting then
                local gs = gameState()
                if gs and not isFinal(gs, nil) then fade(w) end
                later(1, skipResults)
            end
        end)
    end
end

local function hookBlueprints()
    hookClass(BP, { ShowEndOfTurnUI = turnEnded, ShowNextTurnUI = nextTurnScreen })
    for _, kind in ipairs({ END, NEXT }) do
        local callback = opened(kind)
        hookClass("/Game/UI/Widgets/Horse/" .. kind .. "." .. kind .. "_C", { Show = callback, ShowWidget = callback })
    end
end

local function newGame()
    job, recapJob = job + 1, recapJob + 1
    waiting, recap, statePath, seen, boxes, faded, kept = false, nil, nil, {}, {}, {}, {}
end

local hooked = false
local function tryHooks()
    if hooked then return end
    hooked = pcall(RegisterHook, MODE .. ":OnPlayerPawnReady", function()
        waiting = false                -- the next turn is being set up: never press anything now
        later(50, function()           -- the screen is black or showing the next player: a good time for slow things
            reveal()
            hookBlueprints()
            current = settings()
            gameState()
            findByPath(WIDGETS)
            if not clickName and hookedClasses[END_CLASS] then findClick() end
        end)
    end)
    if not hooked then return end
    pcall(RegisterHook, MODE .. ":AdvanceGameplayState", function() waiting = false; popRun = popRun + 1 end)
    pcall(RegisterHook, MODE .. ":ShowEndOfTurnUI", turnEnded)
    pcall(RegisterHook, MODE .. ":ShowNextTurnUI", nextTurnScreen)
end

tryHooks()
NotifyOnNewObject(MODE, function() newGame(); tryHooks() end)
log(broken and "loaded, but switched off: it didn't finish last time (delete out/guard.txt to retry)" or "loaded")
