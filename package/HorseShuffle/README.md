# HORSE Shuffle for Tony Hawk's Pro Skater 1 + 2 and 3 + 4

**What it does:** four things, only in HORSE.

1. **No repeated start spots** until every spot on the level has been used.
2. **Shows the score you're trying to beat** ("Going for 8,958") right beside your own climbing score.
3. **A big ending like the original games.** When someone loses, "YOU ARE A / HORSE" (or your own word) grows toward
   you and turns from gray to red.
4. **One button press between turns instead of two.** The results screen after each turn is skipped, and the next player's
   screen says what happened instead: "Player 2 went for 1,618 and made it". If they missed, the letter they earned
   grows and turns red.

**About the spots:** the game normally picks each challenge's start spot at random. That means the
same few spots keep coming up, sometimes twice in a row. With HORSE Shuffle, **every HORSE start spot on the
level gets used once before any spot repeats**, like dealing from a shuffled deck.

On Alcatraz, for example, there are 12 HORSE spots. Without the mod a game kept landing on about 4 of them.
With it, you see all 12 before any comes back. (Many levels have 8.)

- Works with: **Tony Hawk's Pro Skater 1 + 2** and **3 + 4** on **Steam (Windows PC)**. Have both? One install covers both.
- Only the PC running the game needs it (HORSE is played on one machine).
- Doesn't change scores, tricks, saves, or anything else. Other game modes are untouched.
- Remove it any time with one double-click, and the game is back to normal.

## Install (about 1 minute)

1. **Close the game** (both, if you have both). Already have an older HORSE Shuffle? Just install over it.
2. Unzip this folder anywhere (for example your Desktop).
3. Double-click **`Install.cmd`**.
   - If Windows shows a blue "Windows protected your PC" box, click **More info**, then **Run anyway**.
     (It's a plain-text script; you can open `install.ps1` in Notepad to read exactly what it does.)
4. Wait for **"Done!"**, press a key to close the window, and start the game.

The installer downloads **UE4SS**, a widely used, open-source mod loader for Unreal Engine games, from its official
GitHub page, and checks that the download is exactly the expected file before installing. It puts two things in
each game's folder (`THPS12` and/or `THPS34`, under `Base\Binaries\Win64\`): a file called `dwmapi.dll` and a folder called `ue4ss`.
Already use UE4SS v4.0.0 for other mods? They and your settings are left as they are.

## Play

Just play HORSE as usual. Nothing to press. "Going for ..." shows only when there's a score to beat.

Good to know:
- The **very first spot after loading a level** is still chosen by the game (it happens while the level loads).
  Every spot after that is a new one until all have been used.
- Some levels have only a few HORSE spots. The mod can't add spots (yet); it only stops the repeats.
- **Online:** not tested. To be safe, uninstall before playing online, or just play offline/local.

## Move or turn off the score line

Everything is in `ue4ss\Mods\HorseScoreTool\` in the game's folder (see Install above for where that is).

- **Move it:** edit `position.txt` in Notepad. `x` goes from 0 (left) to 1 (right), `y` from 0 (top) to 1 (bottom).
  It's re-read every turn, so you can try positions without restarting the game.
- **Turn it off:** delete `enabled.txt` in that folder and restart the game. The shuffle keeps working.

## Change or turn off the big ending

Everything is in `ue4ss\Mods\HorseFinaleTool\` in the game's folder.

- **Change it:** edit `finale.txt` in Notepad: `seconds` is how long it takes, `top_size` and `word_size` are how big the
  two lines get, `top_y` and `word_y` are how far down the screen they sit (0 = top, 1 = bottom). It's re-read every time.
- **Turn it off:** delete `enabled.txt` in that folder and restart the game. The rest keeps working.

## Bring back the results screen after each turn

Everything is in `ue4ss\Mods\HorseTurnsTool\` in the game's folder.

- **Turn it off:** edit `turns.txt` in Notepad and change `merge=1` to `merge=0`. It's re-read every turn.
- **Change it:** in the same file, `pause_ms` is a pause (in thousandths of a second) before moving on, and `recap_y` and
  `recap_size` are the height and size of the line about the last turn. `letter_size`, `letter_seconds` and `letter_delay`
  are how big an earned letter gets, how long that takes, and the wait before it starts.

## Uninstall

Close the game, then double-click **`Uninstall.cmd`**. It removes HORSE Shuffle, and also UE4SS (`dwmapi.dll`
and the `ue4ss` folder) if nothing else is using it. If you have other mods in there, they and UE4SS stay.

## If something goes wrong

- **The game won't start or crashes at launch:** run `Uninstall.cmd`. The game will be back to normal
  (if it kept UE4SS because of other mods, remove `dwmapi.dll` too). A game update may have broken UE4SS; check for a newer HORSE Shuffle or UE4SS version.
- **"Going for ..." shows up under "Horse" at the top of the screen:** that's the built-in backup, used when the normal
  line couldn't be added. To try the normal one again, close the game and delete
  `ue4ss\Mods\HorseScoreTool\out\line_guard.txt`.
- **The ending is the small white line again:** that's the backup, used when the big one couldn't be made. To try again,
  close the game and delete `ue4ss\Mods\HorseFinaleTool\out\guard.txt`.
- **The results screens are back after each turn:** that's the backup, used when the mod couldn't move the game on by itself.
  Restart the game to try again. If that doesn't help, close it and delete `ue4ss\Mods\HorseTurnsTool\out\guard.txt`.
- **Spots still repeat:** see "Ask your AI" below, and share the log files it mentions.
- **Steam's "Verify integrity of game files"** won't remove the mod (it only checks the game's own files), so use
  `Uninstall.cmd` to remove it.

## Ask your AI (copy-paste this)

> I installed a mod called "HORSE Shuffle" for Tony Hawk's Pro Skater 1 + 2 / 3 + 4 (Steam, Windows). It uses UE4SS
> v4.0.0 (`dwmapi.dll` and `ue4ss\` in `THPS12\Base\Binaries\Win64\` and/or `THPS34\Base\Binaries\Win64\`) and four Lua
> scripts, `ue4ss\Mods\HorseSpotsTool\Scripts\main.lua` (shuffle), `ue4ss\Mods\HorseScoreTool\Scripts\main.lua` (score
> to beat), `ue4ss\Mods\HorseFinaleTool\Scripts\main.lua` (big ending, logs to its `out\finale_log.txt`) and
> `ue4ss\Mods\HorseTurnsTool\Scripts\main.lua` (skips the results screen between turns, logs to its `out\turns_log.txt`). In HORSE, the game picks a random start among level actors of class
> `AlcatrazPlayerStart` whose `GameModeFlags` bitmask has bit 13 (Horse) set, and it reads those flags each time
> it picks. The script clears bit 13 on each start after it's used, and restores them when all have been used, so
> every spot is used once before repeats. The score script adds a text box to the HUD showing
> `HorseGameState.CurrentComboScoreToBeat`, and logs to `ue4ss\Mods\HorseScoreTool\out\score_log.csv`. The UE4SS log is
> `ue4ss\UE4SS.log` (lines start with `[HorseSpotsTool]`, `[HorseScoreTool]`, `[HorseFinaleTool]` or `[HorseTurnsTool]`),
> and each challenge's spot is written to `ue4ss\Mods\HorseSpotsTool\out\horse_turns.csv` with a `bag_note` column
> like "5 of 12 left". The problem I'm seeing is: **(describe it here)**. Please help me check the log and the CSV,
> and tell me how to fix it or how to uninstall (`Uninstall.cmd` in the HORSE Shuffle folder).

## For the curious / tinkerers

- `HorseSpotsTool\Scripts\main.lua` is the shuffle, `HorseScoreTool\Scripts\main.lua` the score line, `HorseFinaleTool\Scripts\main.lua` the ending and `HorseTurnsTool\Scripts\main.lua` the quicker turns (all commented). Shuffle settings at the top:
  `SHUFFLE_BAG` (on/off), `TRACE` (detailed debug log).
- While playing, **Ctrl+L** saves the current level's start spots to `out\starts_<level>.csv`, and **Ctrl+P**
  saves where your skater is standing to `out\captures.csv` (groundwork for adding brand-new HORSE spots later).
- Every HORSE game also saves that level's spots automatically, so you can see how many HORSE spots each level has.

Not affiliated with Activision or Iron Galaxy. UE4SS is by the UE4SS-RE team (MIT license):
https://github.com/UE4SS-RE/RE-UE4SS
