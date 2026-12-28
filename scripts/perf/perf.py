"""DEV ONLY. Timed copies of the mods, to find out what causes a hitch.
usage: perf.py on|off <GAME>   install timed / normal copies (restart the game afterwards)
       perf.py report <GAME>   long frames after launch, and what our mods were doing during each"""
import sys, pathlib, shutil, time
ROOT = pathlib.Path(__file__).resolve().parents[2]
MODS = ['HorseSpotsTool', 'HorseScoreTool', 'HorseFinaleTool', 'HorseTurnsTool']
def timed(m):
    pre = (ROOT / 'scripts/perf/prelude.lua').read_text(encoding='utf-8').replace('@NAME@', m)
    return pre + (ROOT / f'mod/{m}/Scripts/main.lua').read_text(encoding='utf-8')
if __name__ == '__main__':
    what, game = sys.argv[1:3]
    base = pathlib.Path(rf'C:\Program Files (x86)\Steam\steamapps\common\{game}\Base\Binaries\Win64\ue4ss\Mods')
    if what in ('on', 'off'):
        old = ROOT / 'dumps/perf' / time.strftime('%Y%m%d_%H%M%S')      # keep earlier measurements, start a fresh one
        for m in MODS:
            p = base / m / 'out/perf.csv'
            if p.exists(): old.mkdir(parents=True, exist_ok=True); shutil.move(str(p), str(old / f'{m}.csv'))
            text = timed(m) if what == 'on' else (ROOT / f'mod/{m}/Scripts/main.lua').read_text(encoding='utf-8')
            (base / m / 'Scripts/main.lua').write_text(text, encoding='utf-8', newline='\n')
        print('timed copies' if what == 'on' else 'normal copies', 'installed in', game)
    else:
        rows = []
        for m in MODS:
            p = base / m / 'out/perf.csv'
            for l in p.read_text(encoding='utf-8').splitlines() if p.exists() else []:
                t, name, kind, label, ms = l.split(','); rows.append((float(t), name, kind, label, float(ms)))
        rows.sort(); work = [r for r in rows if r[2] != 'frame']
        ours = 0
        for t, _, _, usual, ms in [r for r in rows if r[2] == 'frame']:
            inside = [w for w in work if w[0] < t + ms / 1000 + 0.001 and w[0] + w[4] / 1000 >= t - 0.001]
            near = [w for w in work if w[2] == 'hook' and abs(w[0] - t) < 1.5]
            if not near and not inside: continue             # nowhere near a turn change
            mine = sum(w[4] for w in inside); ours += mine
            print(f'{t:9.3f}  frame {ms:6.1f} ms ({usual})  ours {mine:5.1f} ms  ' + '; '.join(f'{w[1][5:-4]} {w[3]} {w[4]:.0f}' for w in inside if w[4] >= 1))
        print('slowest things we did:')
        for t, n, k, l, ms in sorted(work, key=lambda r: -r[4])[:15]: print(f'{t:9.3f} {ms:6.1f} ms  {n} {k} {l}')
