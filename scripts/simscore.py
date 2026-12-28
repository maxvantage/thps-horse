"""Offline check of mod/HorseScoreTool with stubbed UE4SS APIs. usage: simscore.py"""
import pathlib
from lupa import lua54
SRC = (pathlib.Path(__file__).resolve().parent.parent / 'mod/HorseScoreTool/Scripts/main.lua').read_text(encoding='utf-8')
STUB = r'''
hooks, notify, objs, files, prints = {}, {}, {}, {}, {}
print = function(s) prints[#prints+1] = s end
io = { open = function(p, m)
  if m == "r" then if not files[p] then return nil end; return { read=function() return files[p] end, close=function() end } end
  if m == "w" then files[p] = "" end
  return { write=function(_, s) files[p] = (files[p] or "") .. s end, close=function() end } end }
function FText(s) return { ToString = function() return s end } end
local function obj(class, name, t)
  t = t or {}; t.IsValid = function() return not t.gone end; t.GetFullName = function() return class .. " " .. name end
  t.GetClass = function() return class end
  objs[class] = objs[class] or {}; table.insert(objs[class], t); return t end
function FindAllOf(c) return objs[c] end
function ExecuteWithDelay(_, f) f() end
function ExecuteInGameThread(f) f() end
function NotifyOnNewObject(n, f) notify[n] = f end
function RegisterHook(n, f) hooks[n] = f end
local function text(name, s) local t = obj("TextBlock", name); t.cur = s; t.sets = 0
  t.GetText = function(x) return FText(x.cur) end
  t.SetText = function(x, f) x.cur = f:ToString(); x.sets = x.sets + 1 end
  t.SetJustification = function() end; return t end
local function box(name, s) local b = obj("Widget_Alcatraz_TextBox_C", name)
  b.TextBlock_InputTextField = text(name .. ".WidgetTree.TextBlock_InputTextField", s); b.vis = 0
  b.SetVisibility = function(x, v) x.vis = v end
  b.GetParent = function(x) return x.parent end
  b.RemoveFromParent = function(x) for i, c in ipairs(x.parent.kids) do if c == x then table.remove(x.parent.kids, i) end end end
  return b end
local n = 0
function newHud()
  n = n + 1; local H = "/Engine/Transient.X.Widget_SharedHUD_C_" .. n
  if hud then hud.gone, canvas.gone = true, true end
  objs.Widget_SharedHUD_C, objs.CanvasPanelSlot = {}, {}
  hud = obj("Widget_SharedHUD_C", H, { GetOwningPlayer = function() return nil end })
  canvas = obj("CanvasPanel", H .. ".WidgetTree.SharedHUDCanvas", { kids = {} })
  canvas.GetChildrenCount = function(c) return #c.kids end
  canvas.GetChildAt = function(c, i) return c.kids[i + 1] end
  canvas.AddChildToCanvas = function(c, w)
    local s = obj("CanvasPanelSlot", "slot", { Content = w, bAutoSize = false, LayoutData = {
      Anchors = { Minimum={X=0,Y=0}, Maximum={X=0,Y=0} }, Offsets={Left=0,Top=0,Right=0,Bottom=0}, Alignment={X=0,Y=0} } })
    s.SetAutoSize = function(x, v) x.bAutoSize = v end
    s.SetAnchors = function(x, a) if not anchorsBroken then x.LayoutData.Anchors = a end end
    s.SetAlignment = function(x, a) x.LayoutData.Alignment = a end
    s.SetPosition = function() end
    w.Slot = s; w.parent = c; table.insert(c.kids, w) end
  local top = box(H .. ".WidgetTree.Widget_GameModeText", "Horse"); top.Style = 7; canvas:AddChildToCanvas(top)
  hud.Widget_GameModeText = top; label = top.TextBlock_InputTextField
end
made = 0
function StaticFindObject(n)
  if n:find("BP_HorseGameMode", 1, true) then return { IsValid = function() return true end, GetAddress = function() return 1 end, GetFullName = function() return "Class " .. n end } end
  return { IsValid = function() return true end, GetFullName = function() return 'Lib ' .. n end, Create = function(_, h, cls, pc)
  if createFails then return nil end
  made = made + 1; line = box("/Engine/Transient.X.Widget_Alcatraz_TextBox_C_" .. made, ""); return line end } end
function reset(guard)
  objs, files, prints, line, made, createFails, anchorsBroken = {}, {}, {}, nil, 0, false, false
  files["ue4ss/Mods/HorseScoreTool/out/line_guard.txt"] = guard
  obj("HorseGameMode", "/Script/Base.Default__HorseGameMode"); obj("PlayerController", "/Game/L.L:PersistentLevel.PC")
  newHud(); horse(true)
end
function horse(on)
  for _, l in ipairs({ objs.HorseGameMode, objs.HorseGameState or {} }) do for i, o in ipairs(l) do if o ~= objs.HorseGameMode[1] then o.gone = true end end end
  objs.HorseGameMode = { objs.HorseGameMode[1] }; objs.HorseGameState = nil
  if on then obj("HorseGameMode", "/Game/L.L:PersistentLevel.HGM_1")
    gs = obj("HorseGameState", "/Game/L.L:PersistentLevel.HGS_1", {CurrentComboScoreToBeat=0, PreviousComboScoreToBeat=0, CurrentTurnScore=0}) end
end
function ev(name, target, previous)
  gs.CurrentComboScoreToBeat = target; gs.PreviousComboScoreToBeat = previous
  hooks["/Script/Base.HorseGameMode:" .. name]() end
function kids() return #canvas.kids end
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
OUT = 'ue4ss/Mods/HorseScoreTool/'
def start(guard=None):
    L = lua54.LuaRuntime(); L.execute(STUB); g = L.globals(); g.reset(guard); L.execute(SRC); return g
def problems(g): return [p for p in g.prints.values() if 'error' in p or 'failed' in p]
ADV, PAWN = 'AdvanceGameplayState', 'OnPlayerPawnReady'

# normal game: hidden while setting, shown while matching, hidden after; the Horse label is never touched
g = start()
g.ev(PAWN, 0, 0); g.ev(ADV, 0, 0); assert g.line is None and g.kids() == 1
g.ev(ADV, 6238, 0); assert g.line is None                    # setter's turn ended
g.ev(PAWN, 6238, 6238); assert g.line.vis == 1               # "next player" screen: ready but hidden
g.ev(ADV, 6238, 6238); assert g.line.vis == 3 and g.line.TextBlock_InputTextField.cur == 'Going for 6,238' and g.line.Style == 7
assert abs(g.line.Slot.LayoutData.Anchors.Minimum.Y - 0.841) < 1e-9 and g.line.Slot.LayoutData.Alignment.Y == 1
g.ev(ADV, 97088, 6238); assert g.line.vis == 1               # turn ended
g.files[OUT + 'position.txt'] = 'x=0.5\ny=0.75\n'; g.ev(PAWN, 97088, 97088); assert g.line.vis == 1   # ready, not shown
n = g.SCANS
g.ev(ADV, 97088, 97088); assert g.line.vis == 3 and g.line.TextBlock_InputTextField.cur == 'Going for 97,088'
assert abs(g.line.Slot.LayoutData.Anchors.Minimum.Y - 0.75) < 1e-9
assert g.made == 1 and g.kids() == 2 and g.SCANS == n             # starting a turn searches nothing
assert g.label.cur == 'Horse' and g.label.sets == 0
# the results screen: hidden as soon as the turn ends, before the game state moves on
g.hooks['/Game/Shared/GameModes/BP_HorseGameMode.BP_HorseGameMode_C:ShowEndOfTurnUI'](); assert g.line.vis == 1
# new level: a new HUD gets its own line; leaving HORSE hides it
g.newHud(); g.ev(ADV, 1234567, 1234567); assert g.made == 2 and g.kids() == 2 and g.line.TextBlock_InputTextField.cur == 'Going for 1,234,567'
g.horse(False); g.notify['/Script/Engine.GameModeBase'](); assert g.line.vis == 1
assert not problems(g), problems(g)
assert g.files[OUT + 'out/line_guard.txt'] == 'ok'

# failures and a crash last time all fall back to the Horse label, leaving no stray box
for case in ('create', 'anchors', 'crash'):
    g = start('trying' if case == 'crash' else None)
    g.createFails, g.anchorsBroken = case == 'create', case == 'anchors'
    g.ev(ADV, 606, 606); assert g.label.cur == 'Horse\nGoing for 606' and g.kids() == 1, case
    g.ev(ADV, 0, 606); assert g.label.cur == 'Horse', case
# not in HORSE: nothing happens
g = start(); g.horse(False); g.ev(ADV, 5, 5); assert g.made == 0 and g.label.sets == 0 and not problems(g)
print('all score-line checks passed')
