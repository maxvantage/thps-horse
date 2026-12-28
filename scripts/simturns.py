"""Offline check of mod/HorseTurnsTool with a tiny model of HORSE's screens. usage: simturns.py"""
import pathlib, re
from lupa import lua54
SRC = (pathlib.Path(__file__).resolve().parent.parent / 'mod/HorseTurnsTool/Scripts/main.lua').read_text(encoding='utf-8')
STUB = r'''
hooks, objs, files, prints, now, queue, count = {}, {}, {}, {}, 0, {}, 0
os = { date = function() return "" end, clock = function() return now end }
print = function(s) prints[#prints+1] = s end
io = { open = function(p, m)
  if m == "r" then if not files[p] then return nil end; return { read=function() return files[p] end, close=function() end } end
  if m == "w" then files[p] = "" end
  return { write=function(_, s) files[p] = (files[p] or "") .. s end, close=function() end } end }
function FText(s) return { ToString = function() return s end } end
function obj(class, name, t)
  t = t or {}; t.IsValid = function(x) return not x.gone end; t.GetFullName = function() return class .. " " .. name end
  t.GetClass = function() return class end; t.GetAddress = function() return name end
  objs[#objs+1] = { class = class, path = name, o = t }; return t end
SCANS = 0
function FindAllOf(c) SCANS = SCANS + 1; local l = {}; for _, e in ipairs(objs) do if e.class == c then l[#l+1] = e.o end end; return l end
local function at(s, f) table.insert(queue, { t = now + s, f = f }) end
function ExecuteWithDelay(ms, f) at(ms / 1000, f) end
function ExecuteInGameThread(f) f() end
function NotifyOnNewObject(_, f) newMode = f end
function RegisterHook(n, f)
  if n:find("^/Game/UI") and not widgetHooks then error("no such function") end
  hooks[n] = hooks[n] or {}; table.insert(hooks[n], f) end
local function call(n, self) for _, f in ipairs(hooks[n] or {}) do f({ get = function() return self end }) end end
function pass(seconds)
  local stop = now + seconds
  while true do
    local k; for i, q in ipairs(queue) do if q.t <= stop and (not k or q.t < queue[k].t) then k = i end end
    if not k then break end
    local q = table.remove(queue, k); now = math.max(now, q.t); q.f()
  end
  now = stop end
local B = "/Game/Shared/GameModes/BP_HorseGameMode.BP_HorseGameMode_C"
local W = "/Game/UI/Widgets/Horse/"
local E, N = W .. "Menu_Horse_End_Turn.Menu_Horse_End_Turn_C", W .. "Menu_Horse_Next_Turn.Menu_Horse_Next_Turn_C"
CLICK = "BndEvt__Button_Continue_K2Node_ComponentBoundEvent_4_OnButtonClickedEvent__DelegateSignature"
obj("Class", B); obj("Class", E); obj("Class", N); if not noClick then obj("Function", E .. ":" .. CLICK) end
function StaticFindObject(n)
  SCANS = SCANS + 1
  if n:find("WidgetBlueprintLibrary") then return { IsValid = function() return true end, GetFullName = function() return 'Lib ' .. n end, Create = function() count = count + 1; made = box("/Engine/Transient.Box_" .. count, ""); return made end } end
  for _, e in ipairs(objs) do if e.path == n and not e.o.gone then return e.o end end
  return nil end
function box(name, s)
  local b = obj("Widget_Alcatraz_TextBox_C", name, { vis = 0 })
  b.TextBlock_InputTextField = { cur = s, Font = { Size = 30 }, GetText = function(x) return FText(x.cur) end, SetText = function(x, f) x.cur = f:ToString() end }
  b.SetVisibility = function(x, v) x.vis = v end
  b.SetRenderScale = function(x, v) x.scale = v.X; x.first = x.first or v.X; x.most = math.max(x.most or 0, v.X) end
  b.SetRenderOpacity = function(x, v) x.opacity = v end
  b.SetColorAndOpacity = function(x, c) x.gray = x.gray or (c.R == c.G and c.G == c.B); x.red = c.R == 1 and c.G < 0.05 and c.B < 0.05 end
  b.ForceLayoutPrepass = function(x) x.measured = x.vis == 3 and not cantMeasure end
  b.TextBlock_InputTextField.SetJustification = function() end
  b.TextBlock_InputTextField.GetDesiredSize = function(x) return { X = b.measured and #x.cur * 18 or 0, Y = b.measured and 40 or 0 } end
  b.Slot = { SetAutoSize=function() end, SetAnchors=function() end, SetAlignment=function() end, SetPosition=function(_, v) b.x, b.y = v.X, v.Y end }
  return b end
pc = obj("PlayerController", "/Game/L.PC")
gs = obj("HorseGameState", "/Game/L.HGS", { bGameOver = false, bEarnedLetterThisTurn = false, HorseWord = FText("JK"),
  PreviousComboScoreToBeat = 0, CurrentTurnScore = 0, p1 = true, IsPlayer1Turn = function(x) return x.p1 end })
local function screen(class, path)
  count = count + 1
  local w = obj(class, "/Engine/Transient.X." .. class .. "_" .. count, { vis = false, opacity = 1, drawn = 0 })
  w.IsVisible = function(x) return x.vis end
  w.GetParent = function() return { IsValid = function() return true end } end
  w.GetOwningPlayer = function() return pc end
  w.SetRenderOpacity = function(x, v) x.opacity = v end
  return w end
-- the blank copy the game keeps: looks visible, isn't in anything
blank = screen("Menu_Horse_End_Turn_C"); blank.vis = true; blank.GetParent = function() return nil end; blank[CLICK] = function() error("pressed the blank copy") end
clicks, advances = 0, 0
function advance() advances = advances + 1; call("/Script/Base.HorseGameMode:AdvanceGameplayState") end
function nextScreen()
  if endS then endS.vis = false; endS.gone = true end
  gs.p1 = not gs.p1; call("/Script/Base.HorseGameMode:OnPlayerPawnReady")
  call(B .. ":ShowNextTurnUI")
  at(0.1, function()
    if reuse and nextS then nextS.vis = true; call(N .. ":Show", nextS); return end
    nextS = screen("Menu_Horse_Next_Turn_C"); nextS.kids = {}
    local canvas = obj("CanvasPanel", "/Engine/Transient.Canvas_" .. count); canvas.AddChildToCanvas = function(_, b) table.insert(nextS.kids, b); if b.OverrideFontSize then b.TextBlock_InputTextField.Font.Size = b.FontSizeOverride end end
    nextS.Text_SetMatch = box("/Engine/Transient.SetMatch_" .. count, "MATCH"); nextS.Text_SetMatch.GetParent = function() return canvas end; nextS.Text_SetMatch.Color = 1
    nextS.Text_SetScoreValue = box("/Engine/Transient.SetScore_" .. count, ""); nextS.Text_SetScoreValue.Color = 7
    nextS.vis = true; call(N .. ":Show", nextS) end) end
function moveOn() advance(); at(0.7, nextScreen) end
-- a turn ends: the screen opens after `delay`, its text is filled in 60 ms later
function endTurn(target, score, letter, final, delay)
  gs.PreviousComboScoreToBeat, gs.CurrentTurnScore, gs.bEarnedLetterThisTurn, gs.bGameOver = target, score, letter ~= nil, final and not lateFinal
  endS = nil
  call(B .. ":ShowEndOfTurnUI"); call("/Script/Base.HorseGameMode:ShowEndOfTurnUI")
  at(delay or 0.3, function()
    local w = screen("Menu_Horse_End_Turn_C"); endS = w; w.IsGameOver = false; w.EarnedLetter = FText("")
    w.TurnStatusTextBox = box("/Engine/Transient.Status_" .. count, "Switch turns")
    w[CLICK] = function() clicks = clicks + 1; if ignoreClicks >= clicks then return end; if clickDelay then at(clickDelay, moveOn) else moveOn() end end
    w.vis = true; call(E .. ":Show", w)
    at(0.06, function() if letter then w.EarnedLetter = FText(letter)
      w.TurnStatusTextBox.TextBlock_InputTextField.cur = final and "You are a JK!" or "You earned the letter '" .. letter .. "'" end end) end) end
function startNext() advance(); if nextS then nextS.vis = false; if not reuse then nextS.gone = true end end end
function errors() local n = {}; for _, p in ipairs(prints) do if p:find("error") then n[#n+1] = p end end; return table.concat(n) end
'''
DIR = 'ue4ss/Mods/HorseTurnsTool/'
def start(widgetHooks=True, ignore=0, guard=None, settings=None, noClick=False, late=False, clickDelay=None):
    L = lua54.LuaRuntime(); g = L.globals(); g.noClick = noClick; L.execute(STUB)
    g.widgetHooks, g.ignoreClicks, g.lateFinal, g.clickDelay = widgetHooks, ignore, late, clickDelay
    g.files[DIR + 'out/guard.txt'] = guard; g.files[DIR + 'turns.txt'] = settings
    L.execute(SRC); g.newMode(); L.execute('for _, f in ipairs(hooks["/Script/Base.HorseGameMode:OnPlayerPawnReady"]) do f() end'); g['pass'](1); return g
def yellow(g): return sum(b.Color == 7 and b.vis == 3 for b in g.nextS.kids.values())
def red(g): return [b.TextBlock_InputTextField.cur for b in g.nextS.kids.values() if b.red and b.vis == 3]
def recap(g):
    kids = [b for b in g.nextS.kids.values() if b.vis == 3 and b.opacity != 0] if g.nextS else []
    text = lambda b: b.TextBlock_InputTextField.cur
    rows = {}
    for b in kids: rows.setdefault(b.y, []).append(b)
    for row in rows.values():                 # pieces side by side, not overlapping, centred; only the score is yellow
        row.sort(key=lambda b: b.x)
        half = lambda b: len(text(b)) * 9
        for a, b in zip(row, row[1:]): assert 5 < (b.x - half(b)) - (a.x + half(a)) < 20
        if len(kids) > 1: assert abs((row[0].x - half(row[0])) + (row[-1].x + half(row[-1]))) < 0.01
        for b in row: assert (b.Color == 7) == text(b).replace(',', '').isdigit(), text(b)
    return '\n'.join(' '.join(text(b) for b in rows[y]) for y in sorted(rows)) or None

TURNS = [((0, 100, None), 'Player 1 set the score at 100'), ((100, 4559, None), 'Player 2 went for 100 and made it'),
         ((4559, 0, 'J'), 'Player 1 went for 4,559 and missed it\nEarned the letter J'), ((0, 0, None), "Player 2 didn't set a score")]
for wh in (True, False):                      # with and without the "screen opened" hooks
    for delay in (0.02, 0.3, 1.5, 6.0):
        for cd in (None, 0.4):                # Continue acts at once, or after a short animation
            g = start(wh, clickDelay=cd)
            for i, (t, want) in enumerate(TURNS):
                scans = g.SCANS; g.endTurn(*t, False, delay); g['pass'](14)
                assert not wh or i == 0 or g.SCANS == scans, g.SCANS - scans                      # no searching when a turn ends
                assert g.clicks == i + 1 and g.advances == 2 * i + 1, (g.clicks, g.advances)    # exactly one press per turn
                assert recap(g) == want, (recap(g), want)
                for b in g.nextS.kids.values():       # the letter: normal size and gray, then 1.5x with a bounce, and red
                    if b.red: assert b.gray and abs(b.first * 45 - 30) < 0.01 and b.scale == 1 and b.most > 1.01 and b.FontSizeOverride == 45, (b.first, b.scale, b.most)
                assert red(g) == ([t[2]] if t[2] else []), red(g)
                assert yellow(g) == (1 if re.search(r' \d', want[8:]) else 0), want
                g.startNext(); g['pass'](1); assert g.advances == 2 * i + 2
            for late in (False, True):        # the end of the game: screen stays, visible, never pressed
                g.lateFinal = late; g.endTurn(100, 0, 'K', True, delay); g['pass'](14)
                assert g.clicks == len(TURNS) and g.endS.vis and g.endS.opacity == 1, (wh, delay, late, g.clicks, g.endS.opacity)
                g.gs.bGameOver = False
            assert g.errors() == '', g.errors()
# hidden from the first moment when the hooks work
g = start(); g.endTurn(0, 100, None, False, 0.3); g['pass'](0.301); assert g.endS.opacity == 0
# first press ignored: the second works. Both ignored: the game's own screen comes back, and stays normal afterwards
g = start(ignore=1); g.endTurn(0, 100, None, False); g['pass'](14); assert g.clicks == 2 and g.advances == 1 and recap(g)
g = start(ignore=9); g.endTurn(0, 100, None, False); g['pass'](14); assert g.clicks == 2 and g.endS.opacity == 1
g.moveOn(); g['pass'](2); g.startNext(); g.endTurn(100, 0, 'J', False); g['pass'](14); assert g.clicks == 2 and g.endS.opacity == 1
# the player presses first; Continue action missing; switched off; crashed last time
g = start(settings='pause_ms=2000'); g.endTurn(0, 100, None, False); g['pass'](1); g.moveOn(); g['pass'](14); assert g.clicks == 0 and g.advances == 1
g = start(noClick=True); g.endTurn(0, 100, None, False); g['pass'](14); assert g.clicks == 0 and g.endS.opacity == 1
g = start(settings='merge=0'); g.endTurn(0, 100, None, False); g['pass'](14); assert g.clicks == 0 and g.endS.opacity == 1 and not g.errors()
g = start(guard='trying'); g.endTurn(0, 100, None, False); g['pass'](14); assert g.clicks == 0 and g.endS.opacity == 1
# even if the game's "moved on" signal were missed, it must not press twice
g = start(); L_hooks = g.hooks; L_hooks['/Script/Base.HorseGameMode:AdvanceGameplayState'] = None
g.endTurn(0, 100, None, False); g['pass'](14); assert g.clicks == 1 and recap(g)
# sizes can't be measured, or it crashed last time: one white line instead
g = start(); g.cantMeasure = True; g.endTurn(100, 0, 'J', False); g['pass'](14)
assert recap(g) == 'Player 1 went for 100 and missed it\nEarned the letter J'; assert all(b.Color == 1 for b in g.nextS.kids.values() if b.vis == 3)
g = start(); g.reuse = True                   # the game may use the same screen again: no leftovers from the turn before
for t, want in TURNS: g.endTurn(*t, False, 0.3); g['pass'](14); assert recap(g) == want; g.startNext(); g['pass'](1)
assert len(g.nextS.kids) == 6, len(g.nextS.kids)    # before, score, after, second, letter, all: each made once
# the next player starts before the letter has finished: the animation stops, nothing breaks
g = start(); g.endTurn(100, 0, 'J', False); g['pass'](2.0); g.startNext(); g['pass'](3); assert not g.errors() and not red(g), g.errors()
# switched off during a game, or given up: the old recap must not stay on the next player's screen
for reuse in (True, False):
    for off in (True, False):
        for wh in (True, False):
            g = start(wh); g.reuse = reuse; g.endTurn(0, 100, None, False); g['pass'](14); assert recap(g); g.startNext(); g['pass'](1)
            if off: g.files[DIR + 'turns.txt'] = 'merge=0'
            else: g.ignoreClicks = 99
            for i, t in enumerate([(100, 0, 'J'), (0, 55, None), (55, 900, None)]):
                g.endTurn(*t, False); g['pass'](14)
                if not g.nextS.vis: g.moveOn(); g['pass'](4)
                assert i == 0 or recap(g) is None, (reuse, off, wh, i, recap(g))
                g.startNext(); g['pass'](1)
            assert not g.errors(), g.errors()
print('all turn-screen checks passed')
