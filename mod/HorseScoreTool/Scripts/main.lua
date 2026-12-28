-- HorseScoreTool (UE4SS Lua mod) for THPS 1+2 and THPS 3+4
--
-- In HORSE, shows "Going for 6,238" just above the climbing combo score while you try to beat a score.
--   How: one extra text box (the game's own text style, copied from the "Horse" label) is added to the shared HUD's
--   canvas, so nothing that is already on screen moves. It shows from turn start to turn end only.
--   Position: position.txt in this mod's folder (x=, y= as fractions of the screen), re-read every turn.
-- Fallback: if that box can't be made (or crashed the game last time), the line goes under the "Horse" label instead.
-- Every update is logged to out/score_log.csv. To switch the mod off, remove enabled.txt from its folder.

local OUT = "ue4ss/Mods/HorseScoreTool/out/"
local POSITION = "ue4ss/Mods/HorseScoreTool/position.txt"
local GUARD = OUT .. "line_guard.txt" -- says "trying" only while the box is first being made
local PREFIX = "Going for "
local DEFAULT_X, DEFAULT_Y = 0.63, 0.841
local CENTER = 1               -- ETextJustify::Center
local HIDDEN, SHOWN = 1, 3     -- ESlateVisibility: Collapsed, HitTestInvisible (never takes input)

-- ---------------------------------------------------------------- helpers
local function log(msg) print("[HorseScoreTool] " .. msg .. "\n") end
local function safe(fn, ...)
    local ok, e = pcall(fn, ...)
    if not ok then log("error: " .. tostring(e)) end
end

local function append(file, line)
    local f = io.open(OUT .. file, "a")
    if f then f:write(line .. "\n"); f:close() end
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

local function live(class, wanted)
    for _, o in ipairs(FindAllOf(class) or {}) do
        if o:IsValid() then
            local name = o:GetFullName()
            if not name:find("Default__", 1, true) and (not wanted or wanted(name)) then return o end
        end
    end
    return nil
end
local function onScreen(name) return name:find("/Engine/Transient", 1, true) end

local function commas(n)
    local s = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (s:gsub("^,", ""))
end

local function getText(tb) return tb:GetText():ToString() end

-- ---------------------------------------------------------------- the line above the score
local lineBroken = false       -- true: use the "Horse" label instead
local lineName = nil           -- full name of our text box (looked up again each time; no stale pointers)

local function position()
    local t = readFile(POSITION) or ""
    local x, y = tonumber(t:match("x%s*=%s*([%d%.]+)")), tonumber(t:match("y%s*=%s*([%d%.]+)"))
    if not x or x > 1 then x = DEFAULT_X end
    if not y or y > 1 then y = DEFAULT_Y end
    return x, y
end

-- returns the shared HUD, the "Horse" label's text box, and the canvas it sits in
local function sharedHud()
    local hud = live("Widget_SharedHUD_C", onScreen)
    if not hud then return nil end
    local label = hud.Widget_GameModeText
    if not label or not label:IsValid() then return nil end
    local p = label:GetParent()
    for _ = 1, 8 do
        if not p or not p:IsValid() then return nil end
        if p:GetFullName():match("^CanvasPanel ") then return hud, label, p end
        p = p:GetParent()
    end
    return nil
end

local function findLine(canvas)
    if not lineName then return nil end
    for i = 0, canvas:GetChildrenCount() - 1 do
        local c = canvas:GetChildAt(i)
        if c and c:IsValid() and c:GetFullName() == lineName then return c end
    end
    return nil
end

local function place(line)
    local x, y = position()
    local slot = line.Slot
    slot:SetAutoSize(true)
    slot:SetAnchors({ Minimum = { X = x, Y = y }, Maximum = { X = x, Y = y } })
    slot:SetAlignment({ X = 0.5, Y = 1.0 })     -- bottom centre of the text sits on the point
    slot:SetPosition({ X = 0.0, Y = 0.0 })
    local got = slot.LayoutData.Anchors.Minimum
    if math.abs(got.X - x) > 0.01 or math.abs(got.Y - y) > 0.01 then error("position was not accepted") end
end

local function makeLine(hud, label, canvas)
    writeFile(GUARD, "trying")
    local pc = hud:GetOwningPlayer()
    if not pc or not pc:IsValid() then pc = live("PlayerController") end
    local line = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):Create(hud, label:GetClass(), pc)
    if not line or not line:IsValid() then error("text box was not created") end
    for _, prop in ipairs({ "Style", "Color", "Shadow", "Outline", "OverrideOutlineColor", "OutlineColor",
                            "OverrideFontSize", "FontSizeOverride", "Justification" }) do
        pcall(function() line[prop] = label[prop] end)
    end
    line:SetVisibility(HIDDEN)
    canvas:AddChildToCanvas(line)
    local ok, e = pcall(place, line)
    if not ok then line:RemoveFromParent(); error(e) end
    lineName = line:GetFullName()
    writeFile(GUARD, "ok")
    log("added the score line")
    return line
end

-- text = nil hides the line
local function showLine(text)
    local hud, label, canvas = sharedHud()
    if not hud then
        if text then error("shared HUD not found") end
        return
    end
    local line = findLine(canvas)
    if not text then
        if line then line:SetVisibility(HIDDEN) end
        return
    end
    line = line or makeLine(hud, label, canvas)
    place(line)
    line:SetVisibility(SHOWN)
    line.TextBlock_InputTextField:SetText(FText(text))
end

-- once per launch: note where the game puts the trick feed, for fine-tuning
local layoutLogged = false
local function logLayout()
    if layoutLogged then return end
    layoutLogged = true
    for _, s in ipairs(FindAllOf("CanvasPanelSlot") or {}) do
        local w = s:IsValid() and s.Content
        local n = w and w:IsValid() and w:GetFullName() or ""
        if onScreen(n) and (n:find("TrickFeed", 1, true) or n:find("GameModeText$") or n:find("SharedHUDCanvas$")) then
            local d = s.LayoutData
            append("layout.txt", string.format("%s anchors %.3f,%.3f-%.3f,%.3f offsets %.1f,%.1f,%.1f,%.1f align %.2f,%.2f auto %s", n,
                d.Anchors.Minimum.X, d.Anchors.Minimum.Y, d.Anchors.Maximum.X, d.Anchors.Maximum.Y,
                d.Offsets.Left, d.Offsets.Top, d.Offsets.Right, d.Offsets.Bottom, d.Alignment.X, d.Alignment.Y, tostring(s.bAutoSize)))
        end
    end
end

-- ---------------------------------------------------------------- fallback: under the "Horse" label
local function findLabel()
    local tb = live("TextBlock", function(name)
        return onScreen(name) and name:find("SharedHUD", 1, true)
            and name:find("Widget_GameModeText", 1, true) and not name:find("Ellipsis", 1, true)
    end)
    if tb then return tb end
    -- different layout: a HUD text block that currently reads "Horse"
    for _, o in ipairs(FindAllOf("TextBlock") or {}) do
        if o:IsValid() then
            local name = o:GetFullName()
            if onScreen(name) and name:find("HUD", 1, true) then
                local ok, t = pcall(getText, o)
                if ok and t:match("^[^\n]*"):lower() == "horse" then return o end
            end
        end
    end
    return nil
end

local function showUnderLabel(target)
    local tb = findLabel()
    if not tb then log("Horse label not found"); return end
    local before = getText(tb)
    local base = before:match("^[^\n]*")
    if base == "" then return end               -- label not filled in yet
    local want = base
    if target > 0 then want = base .. "\n" .. PREFIX .. commas(target) end
    if before ~= want then
        pcall(function() tb:SetJustification(CENTER) end)
        tb:SetText(FText(want))
    end
end

-- ---------------------------------------------------------------- turns
local function update(event)
    if not live("HorseGameMode") then
        if lineName then showLine(nil) end
        return
    end
    local gs = live("HorseGameState")
    if not gs then return end
    local target, previous = gs.CurrentComboScoreToBeat, gs.PreviousComboScoreToBeat
    if math.type(target) ~= "integer" then log("score to beat not readable"); return end
    local shown = "-"
    if not lineBroken and event == "advance" then
        -- the two are equal while a turn is being played, and differ once it has ended
        local playing = target > 0 and target == previous
        local ok, e = pcall(showLine, playing and (PREFIX .. commas(target)) or nil)
        shown = playing and "line" or "hidden"
        if not ok then
            lineBroken = true
            log("score line failed, using the Horse label: " .. tostring(e))
        end
        safe(logLayout)
    end
    if lineBroken then showUnderLabel(target); shown = "label" end
    append("score_log.csv", string.format("%s,%s,%d,%s,%s,%s", os.date("%Y-%m-%d %H:%M:%S"), event, target,
        tostring(previous), tostring(gs.CurrentTurnScore), shown))
end

local function later(ms, event)
    ExecuteWithDelay(ms, function() ExecuteInGameThread(function() safe(update, event) end) end)
end

local hooked = false
local function tryHooks()
    if hooked then return end
    local ok = pcall(function()
        RegisterHook("/Script/Base.HorseGameMode:OnPlayerPawnReady", function() later(600, "pawn_ready") end)
    end)
    if not ok then return end
    hooked = true
    local ok2 = pcall(function()
        RegisterHook("/Script/Base.HorseGameMode:AdvanceGameplayState", function() later(300, "advance") end)
    end)
    log(ok2 and "hooked HorseGameMode events" or "could not hook AdvanceGameplayState")
end

if readFile(GUARD) == "trying" then
    lineBroken = true
    log("the score line didn't finish last time; using the Horse label")
end
tryHooks()
NotifyOnNewObject("/Script/Base.HorseGameMode", function() tryHooks() end)
NotifyOnNewObject("/Script/Engine.GameModeBase", function() later(2000, "new_mode") end) -- hides the line outside HORSE
log("loaded")
