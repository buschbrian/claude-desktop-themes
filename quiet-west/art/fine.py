"""Paint the scenes for a desktop: more washes, closer edges, and none of the app's limits on length.

    python fine.py <folder> [scene ...]

Writes a day and a night drawing of each, 16 by 10. Most gain sky above. Zion's wall runs out of the top,
so it is cut in at the right instead, and its seal moved over."""
import re, sys
from pathlib import Path
import brush, scenes

brush.FINE = True

def main():
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True); want = sys.argv[2:]
    for f in scenes.ALL:
        if want and f.__name__.replace('_', '-') not in want: continue
        s = f(); svg = s.svg(**getattr(s, 'sky_at_night', {}))
        a, b = 'viewBox="0 0 3200 1800"', 'viewBox="40 0 2880 1800"' if s.name == 'zion' else 'viewBox="0 -200 3200 2000"'
        assert a in svg; svg = svg.replace(a, b, 1)
        if s.name == 'zion': assert 'translate(3072 1676)' in svg; svg = svg.replace('translate(3072 1676)', 'translate(2792 1676)')
        m = re.search(r'@media \(prefers-color-scheme:dark\)\{((?:[^{}]*\{[^{}]*\})*)\}', svg)
        for name, css in (('day', ''), ('night', m[1])): (out / f'{s.name}-{name}.svg').write_text(svg.replace(m[0], css), encoding='utf8')
        print(s.name, len(svg))

if __name__ == '__main__': main()
