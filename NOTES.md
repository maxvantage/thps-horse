# THPS HORSE spots mod: notes

## Start here (status as of 2026-12-27, v1.1)

**What exists:** "HORSE Shuffle", two UE4SS Lua mods for THPS 1+2 and THPS 3+4:
- `mod\HorseSpotsTool`: every eligible HORSE start spot on a level is used once before any repeat.
- `mod\HorseScoreTool`: shows "Going for N" (the score to beat) beside the climbing combo score.
- End-user package: `package\HorseShuffle\` (copies of both; keep in sync with `mod\`). Zip in `dist\`, attached to the GitHub release.
- Play mode (no window, only our mods) = `package\HorseShuffle\Install.cmd`. Dev mode (UE4SS window, hot reload) =
  `scripts\ue4ss.ps1 -Game THPS12|THPS34 -Action install`; that script only handles HorseSpotsTool, so copy HorseScoreTool by hand.
- No Claude needed to play: UE4SS + the scripts load automatically with the game.

**THPS 1+2 (build 12545762, UE 4.24):** UE4SS v4.0.0 works (early scans fail while SteamStub unpacks, a later attempt succeeds). Same
`/Script/Base.HorseGameMode`, `AlcatrazPlayerStart` and HORSE mode number (13; now read from the game's `ESubGameMode` enum).

**Real two-player tests, all passed (2026-12-27):** School2, NYC, Venice, Hangar (1+2); Canada, Airport (3+4). All of these have 8 HORSE spots.
Logs: `dumps\THPS12\spots\`, `dumps\THPS34\run5\`.

**Fixed since v1.0:** the bag could clear the HORSE bit on every loaded start (one-spot levels, unloaded starts; `simbag.py --few 1`, `--ghosts`);
`dumpStarts` errored if a start's GameModeFlags wasn't a number while a level was loading (type checks added; that fix is tested offline only).

**HorseScoreTool details:**
- Score: `HorseGameState.CurrentComboScoreToBeat`. Shown after `AdvanceGameplayState` when it's > 0 and equal to `PreviousComboScoreToBeat`
  (= a turn is being played). In 3+4 the state swaps faster, so the line appears about 1 s before the turn; harmless.
- Text box: `WidgetBlueprintLibrary:Create` with the class and style of `Widget_SharedHUD_C.Widget_GameModeText` (the "Horse" label), added to
  that label's canvas with `AddChildToCanvas`, so nothing already on screen moves.
- Position: `position.txt`, re-read each turn. x=0.63, y=0.841 (user's choice; x=0.5, y=0.80 covered the skateboard). The score is fixed at
  y~0.80-0.83 and trick names wrap downward from it.
- Fallback: second line under the "Horse" label (this was the first version, which also worked in game). `out\line_guard.txt` = "trying" means the
  last attempt didn't finish. `out\layout.txt` records the trick feed's layout.
- Offline test: `scripts\simscore.py`.

**v1.2 (2026-12-27):**
- `mod\HorseFinaleTool`: on game over, replaces `Menu_Horse_End_Turn_C.TurnStatusTextBox` ("You are a HORSE!") with two big boxes that grow and turn
  gray -> red over 1.6 s, like the original games. Settings in `finale.txt` (re-read each time). Offline test: `scripts\simfinale.py`.
- HorseScoreTool fix: v1.1 leaves "Going for N" up behind the results screen, because `AdvanceGameplayState` only fires after Continue. Now also hidden
  on `ShowEndOfTurnUI`/`PrepareForOutro` (hooked on the BP class; the blueprint overrides them).
- Finale look approved in game on 1+2 (blank copies of the end screen say "SWITCH TURNS"; wait for the visible one ending in the HORSE word). Slowed to 2.16 s, then 25% bigger (2.125 / 3.375), on request. Not yet played on 3+4.
- Stutter fix (all three mods; user on 1+2: "very smooth"): `FindAllOf` walks every object, so results are remembered by path and looked up with
  `StaticFindObject`; score line is prepared on the next-player screen and only shown at turn start. simbag.py prints the number of full searches.
- **`mod\HorseTurnsTool` (v1.3, 2026-12-27; also played on 3+4 (Foundry, 6 turns, no errors, with v1.3.1)):** one press between turns instead of two.
  Hides `Menu_Horse_End_Turn_C`, calls its own `BndEvt__Button_Continue_...` function, and adds a recap line to `Menu_Horse_Next_Turn_C`.
  Success = `AdvanceGameplayState` runs (it runs once per Continue press on either screen). Never presses on the game-over screen; after two ignored
  presses it shows the game's screen again. Settings in `turns.txt` (`merge=0` = off). Offline test: `scripts\simturns.py`.
  First in-game test on 1+2 worked (5 turns). Stutter at turn end came from `FindAllOf` every 0.5 s while waiting 1.5-4.3 s for the screen to open;
  now driven by a hook on the screen's own `Show` (also in HorseFinaleTool), no searching. Recap text: "went for N and made it / missed it". User: "noticeably better all around".
  The score in the recap is yellow: separate text boxes (one colour each), measured with `GetDesiredSize` and placed side by side; falls back to one
  white box. The yellow was released before being seen in game.
  Yellow score confirmed in game on 1+2. A tiny stutter remains at the end and start of a turn; measuring it with `scripts\perf\perf.py on|report|off THPS12`
  (dev only: timed copies of the mods; **run `off` afterwards**).
- **Measured (2026-12-27): `StaticFindObject` by path costs ~22 ms per call in game, it is NOT instant.** v1.2/v1.3 HorseSpotsTool therefore froze the
  game 0.7 s at most turn changes and up to 1.7 s at new challenges (33+ lookups each). Fix (after v1.3): keep the objects themselves and check `IsValid` + full name
  (UE4SS v4.0.0 tracks deletions, see LuaUObject.hpp). simbag: 5925 slow searches before, 3 after. Retest in THPS12 (2026-12-27): no freezes; long frames at turn changes are 30-57 ms, our part 0-14 ms;
  Published as v1.3.1. v1.2 and v1.3 have the freeze.
- Earned letter in the recap grows 1.5x and turns gray -> red like the ending (`letter_*` in `turns.txt`; played on 1+2 and 3+4). The letter sound is lost with the skipped screen; user is OK with that.
- **v1.3.2 (2026-12-27):** v1.0-v1.3.1 installers overwrote an existing UE4SS's `mods.txt`/settings (switching other mods off) and their uninstallers deleted
  the whole `ue4ss` folder, other mods included. Now: install only adds missing files and refuses a different UE4SS version; uninstall removes our four mods, and UE4SS only if
  nothing else is in there (`package/HorseShuffle/ue4ss-files.txt` = path + sha256 of the 19 files in UE4SS v4.0.0; regenerate it when updating UE4SS) and no other add-on is on.
  On this PC's THPS34, uninstall will keep UE4SS because of the dev dumps in `ue4ss\`. Tested on dummy folders: fresh, upgrade, other mods, plain UE4SS, other version, mod added later.
  Also: the last recap no longer stays on screen after `merge=0` or a give-up.
- Considered and postponed: one shared helper file for the four mods (same code copied in each); do it only with the next big feature, since it means retesting both games.
- Horse sound: not started. `UI_Menu_Results_Horse_Final_Appear_Play` exists (probably the generic sound heard now). Don't ship the original game's audio.

Gotcha: UE4SS's BPModLoaderMod creates an empty `Content\Paks\LogicMods` (dev mode only).

Public repo: https://github.com/maxvantage/thps-horse

**Next time, depending on what you want:**
- *Check another level worked:* after playing, run `.\scripts\ue4ss.ps1 -Game THPS34 -Action pull`, then look at
  `dumps\THPS34\spots\horse_turns.csv` (bag_note column counts down "N of M left") and `starts_<level>.csv`.
- *Add brand-new spots:* in-game press Ctrl+P where you want a spot (writes `out\captures.csv`). To do: a spots
  file per level that the script turns into extra HORSE-eligible starts at level load (spawn `AlcatrazPlayerStart`
  with bit 13 set, or move/clone an existing start). Not started.
- *After a game update:* if the game crashes at launch, uninstall (`Uninstall.cmd` or
  `.\scripts\ue4ss.ps1 -Game THPS34 -Action uninstall`), then look for a newer UE4SS release and update the URL +
  SHA-256 in `package\HorseShuffle\install.ps1` and `tools\`. Re-check the class/property names below with a fresh
  UE4SS object dump (Ctrl+J in dev mode).
- *Before any in-game test of script changes:* `tools\venv\Scripts\python.exe -I scripts\luacheck.py <lua>` and
  `tools\venv\Scripts\python.exe -I scripts\simbag.py 26` (also `--sublevel`, `--no-horse`, `--few K`, `--ghosts`, `--mode M`), plus `scripts\simscore.py`.
- *Rebuild the Python venv if `tools\` is gone:* `python -m venv tools\venv` then
  `tools\venv\Scripts\python.exe -m pip install pycryptodome numpy unicorn capstone lupa`.

---

Original goal (superseded, kept for history): add extra HORSE start spots to THPS 1+2 and THPS 3+4 (Steam),
file-replacement mod pak only. Never touch the game folders; the only thing that goes in is
`Base\Content\Paks\~mods\zz_HorseSpots_P.pak` (after confirmation). The pak route was blocked by AES encryption;
with permission we switched to UE4SS in `Base\Binaries\Win64` (see "UE4SS route").

## Step 1: installs (verified 2026-12-01)

Steam library: `C:\Program Files (x86)\Steam` (from `steamapps\libraryfolders.vdf`).

| Game | AppID | Folder | Steam build | Archives | Pak version (repak) | Encrypted |
|---|---|---|---|---|---|---|
| THPS 1+2 | 2395210 | `steamapps\common\THPS12` | 12545762 | 45 x `pakchunkN-WindowsNoEditor.pak`, no .utoc/.ucas, no .sig | V8B (UE 4.22-4.24 era) | yes, index encrypted |
| THPS 3+4 | 2545710 | `steamapps\common\THPS34` | 19788261 | 56 base + `pakchunkNoptional` paks, no .utoc/.ucas, no .sig | V11 (UE 4.26/4.27) | yes, index encrypted |

- Exes: `Base\Binaries\Win64\THPS12.exe`, `THPS34.exe`. No version resource (FileVersion blank).
- No `.sig` files, so pak signature checks are probably off (mod paks should load, matching the Nexus 3+4 mods).
- No existing `~mods` folder in either game yet.
- IoStore not used, so retoc is not needed.

## Tools (in `tools\`)

- repak v0.2.3 `tools\repak\repak.exe` (zip sha256 verified against release `.sha256`)
  - from https://github.com/trumank/repak/releases/download/v0.2.3/repak_cli-x86_64-pc-windows-msvc.zip
- UAssetGUI v1.1.0 `tools\UAssetGUI.exe` from https://github.com/atenfyr/UAssetGUI/releases/download/v1.1.0/UAssetGUI.exe

## Commands used

```powershell
# installs
Get-Content 'C:\Program Files (x86)\Steam\steamapps\libraryfolders.vdf'
Get-Content 'C:\Program Files (x86)\Steam\steamapps\appmanifest_2395210.acf'   # and _2545710
# pak info (fails without key -> reports version + encryption)
.\tools\repak\repak.exe info "C:\Program Files (x86)\Steam\steamapps\common\THPS12\Base\Content\Paks\pakchunk44-WindowsNoEditor.pak"
.\tools\repak\repak.exe info "C:\Program Files (x86)\Steam\steamapps\common\THPS34\Base\Content\Paks\pakchunk47-WindowsNoEditor.pak"
```

## AES key status (2026-12-01)

- FModel/Unreal-Game-Keys: no THPS entry (only lists one game; points to a cs.rin.ru thread, which we don't use).
- Web searches: no published key for either game found.
- Nexus pages return 403 to automated fetch, but load fine in the in-app browser. Checked 2026-12-01:
  - Nexus slugs: `tonyhawksproskater34`, `tonyhawksproskater1and2`.
  - No AES key published in: Tony Soprano (34/mods/10) readme + comments, THPSPro (34/mods/1) description,
    THPS 1+2 top-mods list, TAI (1and2/mods/101).
  - Soprano readme credits the "THPS1+2 Modding Discord"; THPSPro credits GHFear (author of AESKeyFinder/AESDumpster)
    -> the community likely pulled keys from the exe themselves.
- Decision (user, 2026-12-01): option 2a, get the key from our own copy. AESDumpster 1.3 is online-only (would upload
  the exe), older builds unverified, so we wrote our own read-only scanners instead (`scripts\`).

### Key extraction attempts

Setup: `python -m venv tools\venv; tools\venv\Scripts\python.exe -m pip install pycryptodome numpy`
All key tests decrypt the first 16 bytes of a pak's index with AES-256-ECB; the right key gives an int32 length
followed by `../../../` (the mount point). `scripts\testkey.py <pak> <key...>` tests given keys.

- Every pak in both games has key GUID all zeros (= default key only). `scripts\pakguids.py <Paks dir>`
- THPS12.exe: `.text` entropy 8.000 = encrypted on disk by SteamStub (`.bind` section). Static scan impossible.
- THPS34.exe: `.text` not encrypted (entropy 6.9) despite `.bind`. Static scans found **no** key:
  - `scripts\findkey.py`: 8 x `mov dword [mem], imm32` runs + every 4-aligned 32-byte window in .rdata/.data
  - `scripts\findkey2.py`: 4 x imm64 runs, pairs of RIP-relative 16-byte SSE loads
  - `scripts\findkey3.py`: stores clustered by displacement (covers AESDumpster's 4 signatures, gaps, any order)
  - The 4 entropy hits from the simple scan are SHA-256 / SHA-224 / SM3 constants (AESDumpster's false-positive list).
  - Conclusion: key is probably obfuscated / built at runtime.
- Runtime approach: `scripts\memkey.py <THPS34.exe|THPS12.exe> <pak>` reads the running game's memory
  (PROCESS_VM_READ only, no writes/injection) and tests random-looking 32-byte windows. Self-tested on a dummy
  process with a planted key: found in 11 s. (Note: a venv python.exe is a launcher; target the real process.)
- No anti-cheat in either install (no EAC/BattlEye files), so read-only memory scan is low risk.
- Memory scan of running THPS 3+4 (2026-12-01, 2.57 GiB, 67M windows): **no key**. The default key is likely
  rebuilt by a callback on each use and discarded, so it isn't resident.
- `scripts\emukey.py` (unicorn emulation of candidate functions): first pass found nothing; second pass stopped
  part-way (~107k of 341k functions, no hit). **Self-extraction stopped here (2026-12-01).**
- Next: get the keys (or the method) from the THPS modding community (THPS1+2 Modding Discord, credited in
  Nexus mods). Once a key is known: `tools\venv\Scripts\python.exe scripts\testkey.py <pak> <key>` to verify,
  then continue with step 2 (list/unpack with `repak --aes-key`).

## UE4SS route (decided 2026-12-01)

Why: a key is only needed to READ the original assets (to find/copy what to edit); UE4SS reads the live game
objects instead, can show how HORSE spots are defined, may add spots at runtime from a Lua script (KB-sized
mod, no level copies), and can show the player position for capturing spots.
User allowed UE4SS files in `Base\Binaries\Win64` (exception to the "only a pak in ~mods" rule).

- UE4SS v4.0.0 (2026-11-12) from https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0
  - `UE4SS_v4.0.0.zip` sha256 251ad0d1381a241750e036f5918cbf2b5d7ec58ebc608cb2dd09d459d0c81e45 (verified)
  - `zCustomGameConfigs.zip` verified too; it has no THPS config.
  - Staged at `tools\ue4ss-v4.0.0\` (dwmapi.dll 273 KB + ue4ss\ folder: UE4SS.dll, settings, default Lua mods).
  - Staged settings changed: ConsoleEnabled=1, GuiConsoleEnabled=1, GuiConsoleVisible=1, GraphicsAPI=dx11.
  - Keybinds: Ctrl+J object dump, Ctrl+K dump all actors (rebound from Ctrl+Num7 in staged
    `ue4ss\Mods\Keybinds\Scripts\main.lua`; laptop has no numpad), O toggles GUI.
- Install/remove: `.\scripts\ue4ss.ps1 -Game THPS34 -Action install|uninstall|status`
  (only touches `dwmapi.dll` + `ue4ss\` in that game's `Base\Binaries\Win64`; won't overwrite a foreign dwmapi.dll).
- UE4SS writes its log/cache/dumps inside `Binaries\Win64\ue4ss\`, so uninstall removes those too.
- Gotcha: Windows PowerShell 5 `Set-Content -Encoding utf8` writes a BOM; UE4SS's Lua loader rejects it
  ("unexpected symbol near '<\239>'"). Write Lua/ini files BOM-free
  (`[IO.File]::WriteAllText(path, text, (New-Object Text.UTF8Encoding $false))`).
- Installed in THPS34 2026-12-01; log: Engine 4.27 detected, all core hooks found except ConsoleManagerSingleton
  (only matters for cvars). Console is enabled by ConsoleEnablerMod: Tilde or F10.
- A `steam_appid.txt` (7 bytes) appeared in `Binaries\Win64` on first launch with UE4SS; check whether UE4SS
  created it, and remove it on uninstall if so.

## Step 2 findings: how HORSE spots are defined (THPS 3+4, from UE4SS dumps 2026-12-01)

Dumps copied to `dumps\THPS34\` (UE4SS_ObjectDump.txt via Ctrl+J, actor CSV via Ctrl+K), taken in a local
HORSE game on Alcatraz.
- Game mode: native `/Script/Base.HorseGameMode` -> BP `/Game/Shared/GameModes/BP_HorseGameMode.BP_HorseGameMode_C`.
  It has NO spot list (only turn/score/HORSE-word logic). `HorseGameState` holds turn/score state.
- Spots = **actors placed in each level**: class `/Script/Base.AlcatrazPlayerStart` (subclass of PlayerStart),
  one extra property `GameModeFlags` (int bitmask).
- `ESubGameMode`: Invalid 0, FrontEnd 1, Classic 2, Competition 3, FreeSkate 4, SingleSession 5, SpeedRun 6,
  Intermission 7, TrickAttack 8, ScoreChallenge 9, ComboChallenge 10, ComboMambo 11, Graffiti 12, **Horse 13**,
  Hawk 14, KingOfTheHill 15, Tag 16, Slap 17, Tutorial 18, CreateAParkGoals 19.
  GameModeFlags = bitmask, bit (1<<mode) set = mode allowed (values print negative because bits 20-31 are set).
- Ctrl+L dump of Alcatraz (`dumps\THPS34\spots\starts_Alcatraz.csv`), 20 placed starts:
  - `AlcatrazPlayerStart` 0xFFF1FFF4: nearly all modes incl. Classic/FreeSkate/SingleSession + **Horse** (main start)
  - `AlcatrazPlayerStart10..20` (11 scattered) 0xFFF1B080: Intermission, Graffiti, **Horse**, KOTH, Tag only
  - `AlcatrazPlayerStart2..9` (8, grid) 0xFFF04F10: FreeSkate, TrickAttack, Score/Combo challenges, Hawk; **no Horse**
  - So 12 starts already allow HORSE on Alcatraz, yet in play it feels like 3-4: the narrowing is in the
    HORSE selection logic (or perception). Next: auto-log which start each HORSE turn uses.
- Auto-log of a 1-player-vs-CPU HORSE game on Alcatraz (`dumps\THPS34\spots\horse_turns.csv`, 23 pawn-ready events =
  2 per round, same spot for both players): 11 rounds -> starts 10,11,10,17,15,11,14,13,17,10,10.
  Only 6 of 12 eligible starts used; repeats allowed incl. back-to-back. Looks like random-with-replacement among
  HORSE-allowed starts (St10 4/11 is a bit high for uniform; small sample). => More variety needs MORE
  HORSE-allowed starts at distinct positions (enabling the 8 grid starts is pointless: same spot).
- UE4SS hot reload enabled (EnableHotReloadSystem = 1): Ctrl+R in-game reloads Lua mods, no restart needed.
- Decision (user, 2026-12-01): DO change selection: use every eligible spot once before any repeats.
- Test run2 (`*_run2.csv`): HORSE bit restricted to starts 12+16 at runtime -> every challenge after the first used
  only 12/16. => **flags are read at pick time**, so runtime flag changes steer the native picker.
  First challenge used St18: first pick happens at level load, before our script's +100/200 ms flag pass.
- Spot is picked **once per challenge** (setter + challenger share it; new spot only after both went; holds across
  all challenges in run1+run2). Trace: OnPlayerPawnReady per placement; AdvanceGameplayState between phases.
- Shuffle bag (in HorseSpotsTool): after each placement, mark nearest start used and clear its HORSE bit; when all
  originally-eligible starts are used, re-enable all except the last one (held back one pick, no back-to-back).
  Used list persists across games on the same level, resets on level change. `SHUFFLE_BAG = true` in main.lua.
- `scripts\luacheck.py <file.lua>`: compile-check with Lua 5.4 via lupa (pip install lupa) + BOM check.
- run3 (`*_run3.csv`): bag did NOT run (recordPawn didn't return the placement, so bagOnPlacement never fired);
  start 18 came up 3x over 2 games. Fixed.
- `scripts\simbag.py [N]`: offline harness. Runs main.lua in Lua 5.4 with stubbed UE4SS APIs + the real Alcatraz
  starts CSV, replays N challenges with a fake picker (uniform over starts with the HORSE bit, like the game) and
  checks "no repeat within a cycle, no back-to-back". Run this before every in-game test.
  Flags: `--sublevel` (starts in a streamed sub-level package), `--no-horse` (must leave flags untouched).
- run4 (`*_run4.csv`, 2 games on Alcatraz, user playing both sides, one throwing): bag worked, 10 challenges ->
  10 different starts (20,12,main,10,13,18,11,17,16,15). Only one HorseGameMode object for both games: playing
  again without leaving the level reuses it; game 2 began at the spot game 1 ended on (5 placements at St18).
- Hardening (2026-12-01) for "just works on every level": level identified from the live HorseGameMode (persistent
  map), starts keyed by full object path (sub-level safe); does nothing unless a live HorseGameMode exists;
  only counts a placement if within 200 cm of a start; auto-writes `starts_<level>.csv` at each HORSE game start;
  TRACE off by default; horse_turns.csv gains a bag_note column ("N of M left", "same challenge", ...).
  Verified offline (normal, --sublevel, --no-horse). NOT yet verified in-game on any level other than Alcatraz.
- Known limits: first challenge after a level load isn't steered (picked at load); Ctrl+R mid-level forgets
  which starts were originally eligible for already-used spots (only matters during development); online untested.
- Alcatraz has 21 AlcatrazPlayerStart actors: a tight 3x3-ish grid near (6500..7100, 3550..3930, -2655)
  (probably multiplayer spawns) plus ~11 scattered around the level.
- Units: Unreal cm; rotation = Pitch/Yaw/Roll in degrees (starts only use Yaw).
- Implication: adding spots = adding AlcatrazPlayerStart actors with the HORSE bit. Via pak that means
  editing each level's .umap (needs key); via UE4SS we can spawn them at level load from a spots file.

## HorseSpotsTool (our UE4SS Lua mod, source in `mod\HorseSpotsTool\`)

- Ctrl+L: all PlayerStarts in current level -> `out\starts_<level>.csv` (name, class, pos, rot, flags, horse bit, tag)
- Ctrl+P: local skater position/rotation appended to `out\captures.csv` (this is the in-game capture method)
- Installed by `scripts\ue4ss.ps1 -Action install`; copy results back with `-Action pull` (-> `dumps\<Game>\spots\`).

## Useful prior art (Nexus)

- **THPSPro** by bAstimc: 3+4 = `tonyhawksproskater34/mods/1` (v1.1.2, 2026-10-22); 1+2 = `tonyhawksproskater1and2/mods/121`.
  - Adds **custom restarts** (F2 set restart, F3 goto restart), free-roam cam, level menu, new goals.
  - Installs as `Base\Content\Paks\~mods\THPSPRO\...\pakchunk0-<Name>_99_P.pak`, so subfolders of `~mods` load,
    and paks with new Blueprint logic work.
  - Its "USE AT OWN RISK, especially online" warning applies to us too.
  - Its F2/F3 restart feature may already show a player position; possible in-game capture method (step 5).
- Character mods install as `Base\Content\Paks\~mod(s)\pakchunk0-<Name>_00_P.pak`.
- Game Pass path (for reference): `XboxGames\Tony Hawk's- Pro Skater- 3 + 4\Content\Base\Content\Paks`.
