# thps-horse

A mod that makes HORSE in **Tony Hawk's Pro Skater 3 + 4** (Steam, PC) use **every start spot on a level once
before any repeats**, instead of picking randomly (which in practice keeps landing on the same 3 or 4 spots).

- **Just want to play?** Use the ready-made package: [`package/HorseShuffle/`](package/HorseShuffle/README.md)
  (double-click `Install.cmd`). The zip in `dist/` is the same thing.
- **Want to know how it works or extend it?** Read on, then [NOTES.md](NOTES.md) (full log of findings + commands).

## How it works (short version)

- In THPS 3+4, HORSE start spots are actors placed in each level (`AlcatrazPlayerStart`) with a bitmask,
  `GameModeFlags`, saying which game modes may use them. Bit 13 = HORSE.
- The game picks a random start among those with bit 13 set, **reading the flags each time it picks**, once per
  challenge (setter and challenger share the spot).
- A small UE4SS Lua script (`mod/HorseSpotsTool/Scripts/main.lua`) clears bit 13 on each start after it's used and
  restores them all once every one has been used, so the stock random picker can only choose unused spots.
- No game files are modified. The game's `.pak` archives are AES-encrypted and we never needed the key: UE4SS reads
  the live game objects instead.

## Layout

| Path | What |
|---|---|
| `mod/HorseSpotsTool/` | The mod (Lua script + `enabled.txt`). Source of truth. |
| `package/HorseShuffle/` | End-user package: installer/uninstaller (downloads + verifies UE4SS v4.0.0), README, copy of the mod. |
| `scripts/ue4ss.ps1` | Dev install/uninstall/status/pull for this PC (UE4SS with on-screen GUI, hot reload). |
| `scripts/simbag.py` | Offline test: runs the Lua script against stubbed UE4SS + real Alcatraz start data. |
| `scripts/luacheck.py` | Lua 5.4 syntax + BOM check. |
| `NOTES.md` | Findings, decisions, exact commands. |

## Status

- Working and tested in-game on **Alcatraz** (THPS 3+4). Other levels: should work (verified offline incl. levels
  with streamed sub-levels), not yet confirmed in-game.
- **Next up: THPS 1+2 support.** Then: adding brand-new HORSE spots (Ctrl+P capture is built), online testing.

Not affiliated with Activision or Iron Galaxy. Uses UE4SS (MIT): https://github.com/UE4SS-RE/RE-UE4SS
