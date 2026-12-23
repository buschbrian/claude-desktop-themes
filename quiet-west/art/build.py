"""Paint the scenes and write them where the mod reads them.

    python build.py [scene ...]
"""
import json, re, sys
from pathlib import Path
import scenes

OUT = Path(__file__).parent.parent
LIMIT = 131072

def written_out(svg):
    """About how long the app's own copy of the drawing is, with short tags spelled out."""
    return len(svg) + sum(len(m.group(1)) + 2 for m in re.finditer(r'<(\w+)[^>]*/>', svg)) + 400

def main():
    want = [a for a in sys.argv[1:] if a != '-v']
    for f in scenes.ALL:
        if want and f.__name__.replace('_', '-') not in want: continue
        s = f(); svg = s.svg(**getattr(s, 'sky_at_night', {})); n = written_out(svg)
        if '-v' in sys.argv: print(*sorted(((len(x), x[:12] + x[-60:]) for x in s.back + s.land + s.front + s.defs), reverse=True)[:9], svg.count('<use'), sum(len(x) for x in s.defs), sep='\n')
        if n > LIMIT - 4000: sys.exit(f'{s.name} is {n} characters, too long for the app to draw')
        if re.search(r'<image|data:|url\((?!#)', svg): sys.exit(f'{s.name} holds something the app refuses')
        assert "'" not in svg and '`' not in svg and '\\' not in svg
        (OUT / 'preview').mkdir(exist_ok=True); (OUT / 'preview' / f'{s.name}.svg').write_text(svg, encoding='utf8')
        d = OUT / 'hooks' / 'scenes'; d.mkdir(parents=True, exist_ok=True)
        (d / f'{s.name}.ts').write_text(f"// Painted by art/build.py. Change the brushes there, not this file.\nexport const title = {json.dumps(s.title)}\nexport const alt = {json.dumps(s.alt)}\nexport const svg =\n  '{svg}'\n", encoding='utf8', newline='\n')
        print(f'{s.name:18}{n:8} characters, {svg.count("<path")} paths')

if __name__ == '__main__': main()
