"""Compile-check Lua files with Lua 5.4 (same as UE4SS) via lupa. Does not run them.
usage: luacheck.py <file.lua> [...]"""
import sys
from lupa import lua54

L = lua54.LuaRuntime()
check = L.eval('function(s, n) local f, e = load(s, n, "t"); if f then return "OK" else return e end end')
bad = 0
for p in sys.argv[1:]:
    raw = open(p, 'rb').read()
    if raw.startswith(b'\xef\xbb\xbf'):
        print(f'{p}: has UTF-8 BOM (UE4SS will reject it)'); bad += 1; continue
    r = check(raw.decode('utf-8'), '@' + p)
    print(f'{p}: {r}')
    bad += r != 'OK'
print(f'{L.eval("_VERSION")}, {bad} problem(s)')
sys.exit(1 if bad else 0)
