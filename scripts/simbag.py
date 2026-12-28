"""Offline harness: run mod/HorseSpotsTool/Scripts/main.lua in Lua 5.4 (lupa) with stubbed UE4SS APIs
and fake Alcatraz starts, then replay a sequence of HORSE placements through the OnPlayerPawnReady hook.
A fake 'game picker' chooses uniformly among starts whose HORSE bit is currently set (like the real game).

usage: simbag.py [challenges] [--sublevel] [--no-horse]
  --sublevel : starts live in a streamed sub-level package (Alcatraz_Sub), game mode in the persistent map
  --few K    : only K HORSE-eligible starts on the level
  --ghosts   : half the starts unload after the first challenges (streaming); must never run out of spots
  --mode M   : the game's enum says HORSE is mode M (flags shifted to match)
  --no-horse : no live HorseGameMode (other game modes): flags must stay untouched
"""
import sys, csv, random, os
from lupa import lua54

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 30
SUB = '--sublevel' in sys.argv
NOHORSE = '--no-horse' in sys.argv
opt = lambda n, d: int(sys.argv[sys.argv.index(n) + 1]) if n in sys.argv else d
FEW, MODE, GHOSTS = opt('--few', 99), opt('--mode', 13), '--ghosts' in sys.argv
starts_csv = os.path.join(ROOT, 'dumps', 'THPS34', 'spots', 'starts_Alcatraz.csv')

L = lua54.LuaRuntime(unpack_returned_tuples=True)
L.execute(r'''
STARTS = {}      -- filled from Python
HOOKS = {}
STARTPKG = "/Game/Environments/THPS4/Alcatraz/Alcatraz.Alcatraz"
HORSE_LIVE = true
PAWN_AT = nil    -- index into STARTS where the active pawn stands
LOG = {}
function print(s) table.insert(LOG, s) end
local function vec(x,y,z) return {X=x,Y=y,Z=z} end
local function mkstart(name, x, y, z, yaw, flags)
  local o = {name=name, x=x, y=y, z=z, yaw=yaw, GameModeFlags=flags}
  function o:IsValid() return not self.gone end
  function o:GetFullName() return "AlcatrazPlayerStart " .. STARTPKG .. ":PersistentLevel." .. self.name end
  function o:GetFName() local n=self.name; return {ToString=function() return n end} end
  function o:GetClass() return {GetFName=function() return {ToString=function() return "AlcatrazPlayerStart" end} end} end
  function o:K2_GetActorLocation() return vec(self.x, self.y, self.z) end
  function o:K2_GetActorRotation() return {Pitch=0, Yaw=self.yaw, Roll=0} end
  o.PlayerStartTag = {ToString=function() return "None" end}
  return o
end
function addStart(name,x,y,z,yaw,flags) table.insert(STARTS, mkstart(name,x,y,z,yaw,flags)) end
local pawn = {}
function pawn:IsValid() return true end
function pawn:GetFullName() return "Skater /Game/Environments/THPS4/Alcatraz/Alcatraz.Alcatraz:PersistentLevel.Skater_1" end
function pawn:K2_GetActorLocation() local s = STARTS[PAWN_AT]; return vec(s.x, s.y, s.z + 5) end
function pawn:K2_GetActorRotation() return {Pitch=0, Yaw=STARTS[PAWN_AT].yaw, Roll=0} end
local pc = {Pawn = pawn}
function pc:IsValid() return true end
local gm = {}
function gm:IsValid() return true end
function gm:GetCurrentPlayerController() return pc end
function gm:GetFullName() return "BP_HorseGameMode_C /Game/Environments/THPS4/Alcatraz/Alcatraz.Alcatraz:PersistentLevel.BP_HorseGameMode_C_1" end
local gmdef = {}
function gmdef:IsValid() return true end
function gmdef:GetFullName() return "BP_HorseGameMode_C /Game/Shared/GameModes/BP_HorseGameMode.Default__BP_HorseGameMode_C" end
function FindAllOf(cls)
  if cls == "HorseGameMode" then if HORSE_LIVE then return {gmdef, gm} else return {gmdef} end end
  if cls == "PlayerStart" or cls == "AlcatrazPlayerStart" then return STARTS end
  if cls == "PlayerController" then return {pc} end
  return {}
end
ENUM_HORSE = 13
function StaticFindObject(path)
  if path ~= "/Script/Base.ESubGameMode" then return nil end
  return {ForEachName = function(_, cb)
    cb({ToString=function() return "ESubGameMode::Graffiti" end}, ENUM_HORSE - 1)
    cb({ToString=function() return "ESubGameMode::Horse" end}, ENUM_HORSE)
  end}
end
SCANS = 0
do local all, special = FindAllOf, StaticFindObject
  FindAllOf = function(c) SCANS = SCANS + 1; return all(c) end
  StaticFindObject = function(p)
    SCANS = SCANS + 1
    if not p:find("^/Script/") and not p:find("BP_HorseGameMode_C$") then
      for _, list in ipairs({STARTS, HORSE_LIVE and {gm} or {}}) do for _, o in ipairs(list) do
        if o:GetFullName():match("^%S+%s+(.+)$") == p then return o end end end
      return nil end
    return special(p) end
end
function FindFirstOf(cls) return nil end
function RegisterHook(path, fn) HOOKS[path] = fn end
function NotifyOnNewObject(cls, fn) end
function ExecuteWithDelay(ms, fn) fn() end
function ExecuteInGameThread(fn) fn() end
function RegisterKeyBind() end
Key = setmetatable({}, {__index=function(_, k) return k end})
ModifierKey = setmetatable({}, {__index=function(_, k) return k end})
''')
with open(starts_csv, newline='') as f:
    left = FEW
    L.globals().ENUM_HORSE = MODE
    for r in csv.DictReader(f):
        fl = int(r['game_mode_flags'])
        h = (fl >> 13) & 1 and left > 0
        left -= bool(h)
        fl = fl & ~(1 << 13) & ~(1 << MODE) | ((1 << MODE) if h else 0)
        L.globals().addStart(r['name'], float(r['x']), float(r['y']), float(r['z']), float(r['yaw']), fl)

if SUB: L.globals().STARTPKG = '/Game/Environments/THPS4/Alcatraz/Alcatraz_Sub.Alcatraz_Sub'
if NOHORSE: L.globals().HORSE_LIVE = False
src = open(os.path.join(ROOT, 'mod', 'HorseSpotsTool', 'Scripts', 'main.lua'), encoding='utf-8').read()
src = src.replace('local OUT = "ue4ss/Mods/HorseSpotsTool/out/"', 'local OUT = os.getenv("TEMP"):gsub("\\\\","/") .. "/simbag_"')
L.execute(src)
G = L.globals()
hook = G.HOOKS['/Script/Base.HorseGameMode:OnPlayerPawnReady']
adv = G.HOOKS['/Script/Base.HorseGameMode:AdvanceGameplayState']
assert hook, 'OnPlayerPawnReady hook not registered'
starts = [G.STARTS[i + 1] for i in range(len(G.STARTS))]
orig = [s.GameModeFlags for s in starts]
HB = 1 << MODE
random.seed(1)
seq = []
for c in range(N):
    if GHOSTS and c == 3:
        L.execute('local n = {}; for i, s in ipairs(STARTS) do if i % 2 == 0 then table.insert(n, s) else s.gone = true end end; STARTS = n')
        starts = [G.STARTS[i + 1] for i in range(len(G.STARTS))]; seq = []
    elig = [i for i, s in enumerate(starts) if s.GameModeFlags & HB]
    assert elig, f'challenge {c + 1}: NO HORSE start left for the game to pick'
    pick = random.choice(elig)
    G.PAWN_AT = pick + 1
    for _ in range(2):          # setter + challenger at the same spot
        if adv: adv()
        hook()
    seq.append(starts[pick].name.replace('AlcatrazPlayerStart', 'S') or 'S')
print('picks:', ' '.join(seq))
log = list(G.LOG.values())
for line in log[:8]: print('  lua:', line.strip())
errs = [l for l in log if 'error' in l]
print(f'{len(log)} lua log lines, {len(errs)} errors' + (': ' + errs[0].strip() if errs else ''))
# check: no repeats within each cycle of 12, no back-to-back
names = [s for s in seq]
K = len(set(names))      # distinct spots available
def cycles_ok(ns): return all(len(set(ns[i:i + K])) == len(ns[i:i + K]) for i in range(0, len(ns), K))
no_b2b = K == 1 or all(a != b for a, b in zip(names, names[1:]))
# with --ghosts some spots were used before unloading, so the first cycle is short: allow any cycle offset
ok = no_b2b and (any(cycles_ok(names[j:]) for j in range(K)) if GHOSTS else cycles_ok(names))
print('distinct spots:', K)
print('slow searches:', G.SCANS)
assert NOHORSE or G.SCANS < 10, 'too many slow searches: each one is a visible hitch'
print('shuffle-bag property holds:', ok)
if NOHORSE:
    print('flags untouched outside HORSE:', all(s.GameModeFlags == o for s, o in zip(starts, orig)))
