"""Paint the scenes for a desktop: more washes, closer edges, and none of the app's limits on length.

    python fine.py <folder> [scene ...]

Writes a day and a night drawing of each, 1600 by 1000, with extra sky above for taller screens."""
import re, sys
from pathlib import Path
import brush, scenes

brush.FINE = True

def main():
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True); want = sys.argv[2:]
    for f in scenes.ALL:
        if want and f.__name__.replace('_', '-') not in want: continue
        s = f(); svg = s.svg(**getattr(s, 'sky_at_night', {}))
        # Zion's wall runs out of the top, so there is no sky to add: that one is drawn a tenth taller.
        a, b = ('xMidYMid slice', 'none') if s.name == 'zion' else ('viewBox="0 0 3200 1800"', 'viewBox="0 -200 3200 2000"')
        assert a in svg; svg = svg.replace(a, b, 1)
        m = re.search(r'@media \(prefers-color-scheme:dark\)\{((?:[^{}]*\{[^{}]*\})*)\}', svg)
        for name, css in (('day', ''), ('night', m[1])): (out / f'{s.name}-{name}.svg').write_text(svg.replace(m[0], css), encoding='utf8')
        print(s.name, len(svg))

if __name__ == '__main__': main()
