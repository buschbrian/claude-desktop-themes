"""Every look in one place. The editor and terminal themes are all made from these.

Each place has a night and a day paper, an accent, and six inks named for what they color in code.
Inks are given as seen at night. By day the same hues are ground darker until they read on paper."""

PLACES = [
    # id, name, night paper, day paper, accent, keyword, function, string, type, number, special
    ('tetons', 'Grand Teton', '#0f1a31', '#f7f5f8', '#7fa9ea', '#8db4f2', '#f4c987', '#a8cf9a', '#8fd0dc', '#f2a493', '#c9b3ee'),
    ('monument-valley', 'Monument Valley', '#17152c', '#fdf5ea', '#e8936c', '#f09d78', '#f5cd8d', '#9fc9ab', '#c3aef0', '#ee8f9c', '#93bfe8'),
    ('delicate-arch', 'Delicate Arch', '#0d1628', '#fbf5ee', '#eda06f', '#7fb4e6', '#f5b98a', '#a5caa0', '#f0d49a', '#ee9684', '#b9b0ee'),
    ('bristlecone', 'Bristlecone', '#0e1531', '#f7f5fa', '#a5a8ee', '#b0aef4', '#eccb9c', '#8fc7a4', '#92c3ea', '#eba38c', '#e3a9d2'),
    ('rainier', 'Mount Rainier', '#0d1a33', '#f5f8fa', '#74b0e6', '#7db8ee', '#f7cfa4', '#8fcaa6', '#a9c8e4', '#f09488', '#b4aeee'),
    ('zion', 'Zion', '#131a33', '#fbf7ec', '#dfb657', '#e5bf68', '#a9cfee', '#a4cb8e', '#efb39c', '#f0957f', '#b7b1ea'),
    ('golden-gate', 'Golden Gate', '#0c1c2c', '#f4f8f7', '#ec8168', '#f08f78', '#f0cf96', '#93cdb0', '#84cbd6', '#efa07c', '#b6b6ea'),
]
TOWN = ('dust-and-starlight', 'Dust & Starlight', '#12121a', '#fbf8f7', '#a487ff', '#b39bff', '#f0c795', '#93c6a6', '#9fb8f2', '#e99a86', '#e2a4cf')
LOOKS = [(i, 'Quiet West: ' + n, *r) for i, n, *r in PLACES] + [TOWN]


# -- color arithmetic, in OKLCH so a hue keeps its look as it is lightened or darkened
def rgb(h): return [int(h[k:k + 2], 16) / 255 for k in (1, 3, 5)]
def hexa(c): return '#' + ''.join('%02x' % round(min(max(v, 0), 1) * 255) for v in c)
def lin(v): return v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4
def gam(v): return 12.92 * v if v <= .0031308 else 1.055 * v ** (1 / 2.4) - .055
def lum(h): return sum(k * lin(v) for k, v in zip((.2126, .7152, .0722), rgb(h)))
def contrast(a, b):
    a, b = sorted((lum(a), lum(b)), reverse=True); return (a + .05) / (b + .05)
def mix(a, b, t): return hexa([x + (y - x) * t for x, y in zip(rgb(a), rgb(b))])

def to_lab(h):
    r, g, b = map(lin, rgb(h)); cb = lambda v: v ** (1 / 3)
    l, m, s = cb(.4122214708 * r + .5363325363 * g + .0514459929 * b), cb(.2119034982 * r + .6806995451 * g + .1073969566 * b), cb(.0883024619 * r + .2817188376 * g + .6299787005 * b)
    return (.2104542553 * l + .793617785 * m - .0040720468 * s, 1.9779984951 * l - 2.428592205 * m + .4505937099 * s, .0259040371 * l + .7827717662 * m - .808675766 * s)
def from_lab(L, a, b):
    l, m, s = (L + .3963377774 * a + .2158037573 * b) ** 3, (L - .1055613458 * a - .0638541728 * b) ** 3, (L - .0894841775 * a - 1.291485548 * b) ** 3
    return [4.0767416621 * l - 3.3077115913 * m + .2309699292 * s, -1.2684380046 * l + 2.6097574011 * m - .3413193965 * s, -.0041960863 * l - .7034186147 * m + 1.707614701 * s]
def at(h, L, chroma=1.):
    """The same hue at another lightness, with only as much color as the screen can show there."""
    _, a, b = to_lab(h)
    while True:
        c = from_lab(L, a * chroma, b * chroma)
        if all(-.0005 <= v <= 1.0005 for v in c) or chroma < .02: return hexa([gam(max(v, 0)) for v in c])
        chroma *= .96
def ink(h, papers, least, dark, start=None, chroma=1.):
    """Move an ink away from its papers until it reads on all of them."""
    L = to_lab(h)[0] if start is None else start; c = at(h, L, chroma)
    while min(contrast(c, p) for p in papers) < least and 0 < L < 1: L += .006 if dark else -.006; c = at(h, L, chroma)
    return c


def look(row, dark):
    """All the colors of one look, by day or by night."""
    _, name, night, day, accent, *inks = row; bg = night if dark else day
    fg = mix(bg, '#ffffff', .88) if dark else at(night, .29, .8)
    c = {'name': name + (' Night' if dark else ' Day'), 'dark': dark, 'bg': bg}
    if dark: c.update(side=mix(bg, '#000000', .2), deep=mix(bg, '#000000', .36), raised=mix(bg, accent, .07), line=mix(bg, accent, .06), edge=mix(bg, accent, .2), select=mix(bg, accent, .3))
    else: c.update(side=mix(bg, at(accent, .6), .06), deep=mix(bg, at(accent, .6), .1), raised=mix(bg, '#ffffff', .75), line=mix(bg, at(accent, .6), .045), edge=mix(bg, at(accent, .5), .24), select=mix(bg, at(accent, .62), .22))
    papers = [c['bg'], c['line'], c['side'], c['deep'], c['raised']]
    red, green, amber, blue, violet, teal = '#ee8d80', '#93c99b', '#efc27c', '#86b3ee', '#c4a8ee', '#85cdd2'
    pen = lambda h, least=5.: ink(h, papers + [c['select']] if least >= 5 else papers, 4.5 if least >= 5 else least, dark, None if dark else .52, 1. if dark else 1.35)
    c.update(fg=ink(fg, papers, 9, dark), soft=ink(mix(fg, bg, .28), papers + [c['select']], 4.6, dark), faint=ink(mix(fg, bg, .46), papers, 4.6, dark), accent=pen(accent))
    c.update(zip(('keyword', 'func', 'string', 'type', 'number', 'special'), map(pen, inks)))
    c.update(red=pen(red), green=pen(green), amber=pen(amber), blue=pen(blue), violet=pen(violet), teal=pen(teal))
    c['button'] = at(accent, .5, 1.1) if not dark else c['accent']; c['on_button'] = '#ffffff' if not dark else c['deep']
    while contrast(c['button'], c['on_button']) < 4.6: c['button'] = at(accent, to_lab(c['button'])[0] + (.01 if dark else -.01), 1.1)
    bright = lambda k: at(c[k], to_lab(c[k])[0] + (.06 if dark else -.07))
    names = 'red green amber blue violet teal'.split()
    c['ansi'] = [mix(bg, fg, .22) if dark else c['fg'], *(c[k] for k in names), mix(fg, bg, .14) if dark else c['soft'], c['faint'], *(bright(k) for k in names), c['fg'] if dark else mix(c['soft'], c['fg'], .5)]
    return c

ALL = [(row[0] + ('-night' if d else '-day'), look(row, d)) for row in LOOKS for d in (True, False)]
