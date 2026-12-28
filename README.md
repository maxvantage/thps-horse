# thps-horse

A mod for HORSE in **Tony Hawk's Pro Skater 1 + 2** and **3 + 4** (Steam, PC) that:

- uses **every start spot on a level once before any repeats**, instead of picking randomly;
- shows **the score you're trying to beat** beside your own climbing score;
- ends a lost game with **big red "YOU ARE A HORSE" text that grows toward you**, like the original games;
- needs **one button press between turns instead of two**, with the last result shown on the next player's screen.

- **Just want to play?** Use the ready-made package: [`package/HorseShuffle/`](package/HorseShuffle/README.md)
  (double-click `Install.cmd`), or get the zip from
  [Releases](https://github.com/maxvantage/thps-horse/releases/latest).
- **Want to know how it works or extend it?** Read on, then [NOTES.md](NOTES.md) (full log of findings + commands).

## How it works (short version)

- In both games, HORSE start spots are actors placed in each level (`AlcatrazPlayerStart`) with a bitmask,
  `GameModeFlags`, saying which game modes may use them. Bit 13 = HORSE.
- The game picks a random start among those with bit 13 set, **reading the flags each time it picks**, once per
  challenge (setter and challenger share the spot).
- A small UE4SS Lua script (`mod/HorseSpotsTool/Scripts/main.lua`) clears bit 13 on each start after it's used and
  restores them all once every one has been used, so the stock random picker can only choose unused spots.
- A second script (`mod/HorseScoreTool/Scripts/main.lua`) reads `HorseGameState.CurrentComboScoreToBeat` and shows it in
  one extra text box added to the HUD, copying the game's own text style.
- A third script (`mod/HorseFinaleTool/Scripts/main.lua`) replaces the small line on the final results screen with two
  animated text boxes.
- A fourth script (`mod/HorseTurnsTool/Scripts/main.lua`) calls the results screen's own Continue action as soon as it opens,
  except at the end of a game, and adds a recap to the next player's screen.
- Searching for a game object takes about 22 ms, whether by class (`FindAllOf`) or by path (`StaticFindObject`), which is a visible
  hitch. So the scripts search once, keep the object, and check that it still exists before each use.
- No game files are modified. The game's `.pak` archives are AES-encrypted and we never needed the key: UE4SS reads
  the live game objects instead.

## Layout

| Path | What |
|---|---|
| `mod/HorseSpotsTool/` | The shuffle (Lua script + `enabled.txt`). Source of truth. |
| `mod/HorseScoreTool/` | The score-to-beat line (Lua script, `position.txt`, `enabled.txt`). Source of truth. |
| `mod/HorseFinaleTool/` | The big ending (Lua script, `finale.txt`, `enabled.txt`). Source of truth. |
| `mod/HorseTurnsTool/` | One press between turns (Lua script, `turns.txt`, `enabled.txt`). Source of truth. |
| `package/HorseShuffle/` | End-user package: installer/uninstaller (downloads + verifies UE4SS v4.0.0, leaves other UE4SS mods alone), README, copies of all four mods. |
| `scripts/ue4ss.ps1` | Dev install/uninstall/status/pull for this PC (UE4SS with on-screen GUI, hot reload). |
| `scripts/simbag.py` | Offline test: runs the Lua script against stubbed UE4SS + real Alcatraz start data. |
| `scripts/simscore.py` | Offline test of the score line, including its fallbacks. |
| `scripts/simfinale.py` | Offline test of the big ending. |
| `scripts/simturns.py` | Offline test of the quicker turns. |
| `scripts/perf/` | Dev only: times everything the mods do in the real game, to find the cause of a hitch. |
| `scripts/luacheck.py` | Lua 5.4 syntax + BOM check. |
| `NOTES.md` | Findings, decisions, exact commands. |

## Status

- Shuffle tested in real games on School II, New York, Venice and Hangar (1+2) and Alcatraz, Canada and Airport (3+4).
  Other levels should work the same way.
- Score line tested in real games on both.
- Big ending, quicker turns and the stutter fixes tested in real games on 1+2; not yet played on 3+4.
- Ideas for later: brand-new HORSE spots (Ctrl+P capture is built), online testing.

Not affiliated with Activision or Iron Galaxy. Uses UE4SS (MIT): https://github.com/UE4SS-RE/RE-UE4SS
