"""Offline check of mod/HorseFinaleTool with stubbed UE4SS APIs. usage: simfinale.py"""
import pathlib
from lupa import lua54
SRC = (pathlib.Path(__file__).resolve().parent.parent / 'mod/HorseFinaleTool/Scripts/main.lua').read_text(encoding='utf-8')
STUB = r'''
hooks, objs, files, prints, now, queue = {}, {}, {}, {}, 0, {}
os = { date = function() return "" end, clock = function() return now end }
print = function(s) prints[#prints+1] = s end
io = { open = function(p, m)
  if m == "r" then if not files[p] then return nil end; return { read=function() return files[p] end, close=function() end } end
  if m == "w" then files[p] = "" end
  return { write=function(_, s) files[p] = (files[p] or "") .. s end, close=function() end } end }
function FText(s) return { ToString = function() return s end } end
local function obj(class, name, t)
  t = t or {}; t.IsValid = function() return true end; t.GetFullName = function() return class .. " " .. name end
  t.GetClass = function() return class end
  objs[class] = objs[class] or {}; table.insert(objs[class], t); return t end
function FindAllOf(c) return objs[c] end
local function at(s, f) table.insert(queue, { t = now + s, f = f }) end
function ExecuteWithDelay(ms, f) at(ms / 1000, f) end
function ExecuteInGameThread(f) f() end
if FRAMES then ExecuteInGameThreadAfterFrames = function(n, f) at(n / 60, f) end end
function NotifyOnNewObject() end
function RegisterHook(n, f) hooks[n] = f end
function pass(seconds)
  local stop = now + seconds
  while true do
    local k; for i, q in ipairs(queue) do if q.t <= stop and (not k or q.t < queue[k].t) then k = i end end
    if not k then break end
    local q = table.remove(queue, k); now = math.max(now, q.t); q.f() end
  now = stop end
local function box(name, s, size)
  local b = obj("Widget_Alcatraz_TextBox_C", name, { vis = 0, opacity = 1, scale = 1, FontSizeOverride = 0, OverrideFontSize = false })
  b.TextBlock_InputTextField = { cur = s, IsValid = function() return true end, Font = { Size = size },
    GetText = function(x) return FText(x.cur) end, SetText = function(x, f) x.cur = f:ToString() end,
    SetShadowOffset = function() end, SetShadowColorAndOpacity = function() end }
  b.SetVisibility = function(x, v) x.vis = v end
  b.SetRenderOpacity = function(x, v) x.opacity = v end
  b.SetRenderScale = function(x, v) x.scale = v.X; x.maxScale = math.max(x.maxScale or 0, v.X); x.firstScale = x.firstScale or v.X end
  b.SetColorAndOpacity = function(x, c) x.firstColor = x.firstColor or c; x.color = c end
  b.GetParent = function(x) return x.parent end
  b.RemoveFromParent = function(x) for i, c in ipairs(x.parent.kids) do if c == x then table.remove(x.parent.kids, i) end end end
  return b end
made = {}
function StaticFindObject(n)
  if n:find("BP_HorseGameMode", 1, true) then return { IsValid = function() return true end, GetAddress = function() return 1 end, GetFullName = function() return "Class " .. n end } end
  return { IsValid = function() return true end, GetFullName = function() return 'Lib ' .. n end, Create = function() if createFails then return nil end
    local b = box("/Engine/Transient.X.Box_" .. #made + 1, "", 40); made[#made+1] = b; return b end } end
function build(text, word)
  local H = "/Engine/Transient.X.Menu_Horse_End_Turn_C_1"
  obj("PlayerController", "/Game/L.L:PersistentLevel.PC")
  canvas = obj("CanvasPanel", H .. ".WidgetTree.CanvasPanel_0", { kids = {} })
  canvas.GetChildrenCount = function(c) return #c.kids end
  canvas.GetChildAt = function(c, i) return c.kids[i + 1] end
  canvas.AddChildToCanvas = function(c, w)
    w.Slot = { SetAutoSize=function() end, SetAnchors=function(x, a) x.y = a.Minimum.Y end, SetAlignment=function() end, SetPosition=function() end }
    if honoursFontSize and w.OverrideFontSize then w.TextBlock_InputTextField.Font.Size = w.FontSizeOverride end
    w.parent = c; table.insert(c.kids, w) end
  local vbox = obj("VerticalBox", H .. ".WidgetTree.VerticalBox_25", { GetParent = function() return canvas end })
  status = box(H .. ".WidgetTree.TurnStatusTextBox", text, 40); status.parent = vbox
  -- a blank copy the game keeps around: never touch it
  local P = "/Engine/Transient.X.Menu_Horse_End_Turn_C_0"
  blank = box(P .. ".WidgetTree.TurnStatusTextBox", "Switch turns", 40); blank.parent = canvas
  obj("Menu_Horse_End_Turn_C", P, { IsGameOver = true, TurnStatusTextBox = blank, IsVisible = function() return blankVisible end,
    GetOwningPlayer = function() return nil end })
  realUp = true
  screen = obj("Menu_Horse_End_Turn_C", H, { IsGameOver = true, TurnStatusTextBox = status,
    IsVisible = function() return realUp end, GetOwningPlayer = function() return nil end })
  gs = obj("HorseGameState", "/Game/L.L:PersistentLevel.HGS", { bGameOver = false, HorseWord = FText(word) })
end
function table_from_screen() return { get = function() return screen end } end
function fire(n, bp) hooks[(bp and "/Game/Shared/GameModes/BP_HorseGameMode.BP_HorseGameMode_C:" or "/Script/Base.HorseGameMode:") .. n]() end
local function LISTS() local l = {}; for _, v in pairs(objs) do l[#l+1] = v end; return l end
SCANS = 0
do local all, special = FindAllOf, StaticFindObject
  FindAllOf = function(c) SCANS = SCANS + 1; return all(c) end
  StaticFindObject = function(p)
    SCANS = SCANS + 1
    if not p:find("^/Script/") and not p:find("BP_HorseGameMode_C$") then
      for _, list in ipairs(LISTS()) do for _, o in ipairs(list) do
        if o:GetFullName():match("^%S+%s+(.+)$") == p then return o end end end
      return nil end
    return special(p) end
end
'''
def start(text='You are a HORSE!', word='HORSE', honours=True, frames=True, guard=None, fails=False):
    L = lua54.LuaRuntime(); g = L.globals(); g.FRAMES = frames; L.execute(STUB)
    g.honoursFontSize, g.createFails = honours, fails
    g.files['ue4ss/Mods/HorseFinaleTool/out/guard.txt'] = guard
    g.build(text, word); L.execute(SRC); g.fire('OnPlayerPawnReady', False); g['pass'](1); return g
def problems(g): return [p for p in g.prints.values() if 'error' in p or 'failed' in p or 'not found' in p]
def near(a, b): return abs(a - b) < 0.02

for honours in (True, False):
    for frames in (True, False):
        g = start(honours=honours, frames=frames)
        g.fire('ShowEndOfTurnUI', True); g['pass'](5); assert len(g.made) == 0 and g.status.opacity == 1   # ordinary turn
        g.gs.bGameOver = True; g.fire('PrepareForOutro', True); g.fire('ShowEndOfTurnUI', True); g['pass'](6)
        assert len(g.made) == 2 and not problems(g), problems(g)                                  # shown once only
        top, big = g.made[1], g.made[2]
        assert top.TextBlock_InputTextField.cur == 'YOU ARE A' and big.TextBlock_InputTextField.cur == 'HORSE'
        assert g.status.opacity == 0 and top.vis == big.vis == 3
        for b, size in ((top, 2.125), (big, 3.375)):
            shown = b.TextBlock_InputTextField.Font.Size / 40
            assert near(b.firstScale * shown, 1) and near(b.scale * shown, size), (b.firstScale, b.scale)  # normal -> big
            assert b.maxScale > b.scale and near(b.firstColor.R, b.firstColor.G) and b.color.R == 1 and b.color.G < 0.05
        assert top.Slot.y < big.Slot.y
        g.fire('OnPlayerPawnReady', False); g['pass'](1)                                           # next game: all undone
        assert len(g.canvas.kids) == 0 and g.status.opacity == 1
        g.fire('ShowEndOfTurnUI', True); g['pass'](6); assert len(g.made) == 4                     # and it works again
for text, word, want in (('You are a G!', 'G', ('YOU ARE A', 'G')), ('You are a big bad wolf!', 'big bad wolf', ('YOU ARE A', 'BIG BAD WOLF')),
                         ('Perdu', 'HORSE', ()), ('You are a S!', 'S', ('YOU ARE A', 'S'))):
    g = start(text, word); g.gs.bGameOver = True; g.fire('ShowEndOfTurnUI', True); g['pass'](6)
    assert tuple(b.TextBlock_InputTextField.cur for b in g.made.values()) == want, word
g = start(fails=True); g.gs.bGameOver = True; g.fire('ShowEndOfTurnUI', True); g['pass'](6)
assert g.status.opacity == 1 and len(g.canvas.kids) == 0 and len(problems(g)) == 1
g = start(guard='trying'); g.gs.bGameOver = True; g.fire('ShowEndOfTurnUI', True); g['pass'](6); assert len(g.made) == 0 and g.status.opacity == 1
# the real screen appears 2 s after the turn ends; the blank copy is visible until then
g = start('Switch turns', 'S'); g.blankVisible = True; g.realUp = False
g.gs.bGameOver = True; g.fire('PrepareForOutro', True); g['pass'](2); assert len(g.made) == 0
g.realUp = True; g['pass'](1); assert len(g.made) == 0                 # up, but its text isn't filled in yet
g.status.TextBlock_InputTextField.cur = 'You are a S!'; g['pass'](3)
assert len(g.made) == 2 and g.status.opacity == 0 and g.blank.opacity == 1 and not problems(g)
# never appears: gives up and says what it saw
g = start(); g.realUp = False; g.gs.bGameOver = True; g.fire('ShowEndOfTurnUI', True); g['pass'](30)
assert len(g.made) == 0 and any('candidate' in p for p in g.prints.values())
# the game says when the screen opens: found without searching, and the next game works too
SHOW = '/Game/UI/Widgets/Horse/Menu_Horse_End_Turn.Menu_Horse_End_Turn_C:Show'
g = start('You earned the letter X', 'HORSE'); L_open = g.hooks[SHOW]
opened = lambda: L_open(g.table_from_screen())
opened(); g['pass'](3); assert len(g.made) == 0                        # an ordinary turn
g.gs.bGameOver = True; g.status.TextBlock_InputTextField.cur = 'You are a HORSE!'
n = g.SCANS; g.fire('ShowEndOfTurnUI', True); g['pass'](4); assert len(g.made) == 0 and g.SCANS == n
opened(); g['pass'](4); assert len(g.made) == 2 and g.status.opacity == 0 and not problems(g), problems(g)
g.gs.bGameOver = False; g.fire('OnPlayerPawnReady', False); g['pass'](1); assert len(g.canvas.kids) == 0 and g.status.opacity == 1
print('all finale checks passed')
