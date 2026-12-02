# HORSE Shuffle for Tony Hawk's Pro Skater 3 + 4

**What it does:** in a game of HORSE, the game normally picks each challenge's start spot at random. That means the
same few spots keep coming up, sometimes twice in a row. With HORSE Shuffle, **every HORSE start spot on the
level gets used once before any spot repeats**, like dealing from a shuffled deck.

On Alcatraz, for example, there are 12 HORSE spots. Without the mod a game kept landing on about 4 of them.
With it, you see all 12 before any comes back.

- Works with: **Tony Hawk's Pro Skater 3 + 4 on Steam (Windows PC)**.
- Only the PC running the game needs it (HORSE is played on one machine).
- Doesn't change scores, tricks, saves, or anything else. Other game modes are untouched.
- Remove it any time with one double-click, and the game is back to normal.

## Install (about 1 minute)

1. **Close the game** if it's open.
2. Unzip this folder anywhere (for example your Desktop).
3. Double-click **`Install.cmd`**.
   - If Windows shows a blue "Windows protected your PC" box, click **More info**, then **Run anyway**.
     (It's a plain-text script; you can open `install.ps1` in Notepad to read exactly what it does.)
4. Wait for **"Done!"**, press a key to close the window, and start the game.

The installer downloads **UE4SS**, a widely used, open-source mod loader for Unreal Engine games, from its official
GitHub page, and checks that the download is exactly the expected file before installing. It puts two things in
the game folder (`THPS34\Base\Binaries\Win64\`): a file called `dwmapi.dll` and a folder called `ue4ss`.

## Play

Just play HORSE as usual. Nothing to press.

Good to know:
- The **very first spot after loading a level** is still chosen by the game (it happens while the level loads).
  Every spot after that is a new one until all have been used.
- Some levels have only a few HORSE spots. The mod can't add spots (yet); it only stops the repeats.
- **Online:** not tested. To be safe, uninstall before playing online, or just play offline/local.

## Uninstall

Close the game, then double-click **`Uninstall.cmd`**. It removes `dwmapi.dll` (only if it's the UE4SS one) and
the `ue4ss` folder. Nothing else.

## If something goes wrong

- **The game won't start or crashes at launch:** run `Uninstall.cmd`. The game will be back to normal. A game
  update may have broken UE4SS; check for a newer HORSE Shuffle or UE4SS version.
- **Spots still repeat:** see "Ask your AI" below, and share the log files it mentions.
- **Steam's "Verify integrity of game files"** won't remove the mod (it only checks the game's own files), so use
  `Uninstall.cmd` to remove it.

## Ask your AI (copy-paste this)

> I installed a mod called "HORSE Shuffle" for Tony Hawk's Pro Skater 3 + 4 (Steam, Windows). It uses UE4SS
> v4.0.0 (files `THPS34\Base\Binaries\Win64\dwmapi.dll` and `THPS34\Base\Binaries\Win64\ue4ss\`) and a Lua script at
> `ue4ss\Mods\HorseSpotsTool\Scripts\main.lua`. In HORSE, the game picks a random start among level actors of class
> `AlcatrazPlayerStart` whose `GameModeFlags` bitmask has bit 13 (Horse) set, and it reads those flags each time
> it picks. The script clears bit 13 on each start after it's used, and restores them when all have been used, so
> every spot is used once before repeats. The UE4SS log is `ue4ss\UE4SS.log` (lines start with `[HorseSpotsTool]`),
> and each challenge's spot is written to `ue4ss\Mods\HorseSpotsTool\out\horse_turns.csv` with a `bag_note` column
> like "5 of 12 left". The problem I'm seeing is: **(describe it here)**. Please help me check the log and the CSV,
> and tell me how to fix it or how to uninstall (`Uninstall.cmd` in the HORSE Shuffle folder).

## For the curious / tinkerers

- `HorseSpotsTool\Scripts\main.lua` is the whole mod (about 300 lines, commented). Settings at the top:
  `SHUFFLE_BAG` (on/off), `TRACE` (detailed debug log).
- While playing, **Ctrl+L** saves the current level's start spots to `out\starts_<level>.csv`, and **Ctrl+P**
  saves where your skater is standing to `out\captures.csv` (groundwork for adding brand-new HORSE spots later).
- Every HORSE game also saves that level's spots automatically, so you can see how many HORSE spots each level has.

Not affiliated with Activision or Iron Galaxy. UE4SS is by the UE4SS-RE team (MIT license):
https://github.com/UE4SS-RE/RE-UE4SS
