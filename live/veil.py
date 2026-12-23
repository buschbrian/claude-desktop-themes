"""Measure how much of each theme's own color has to lie over its painting for code to stay readable.

    python live/veil.py <folder of pictures>

Writes veils.json: the lightest veil, in percent, that keeps code at 4.5 to 1 and comments at 3.5 to 1
over all but the brightest and darkest hundredth of the picture (stars, the moon)."""
import json, sys
from pathlib import Path
import cv2, numpy as np
sys.path.insert(0, str(Path(__file__).parent.parent / 'colors'))
from palettes import ALL, rgb

def light(a): return np.where(a <= .04045, a / 12.92, ((a + .055) / 1.055) ** 2.4) @ [.2126, .7152, .0722]
def readable(c, picture, veil):
    ends = np.percentile(light(picture * (1 - veil / 100) + np.array(rgb(c['bg'])) * veil / 100), [1, 99])
    for k in 'fg soft faint accent keyword func string type number special'.split():
        t = light(np.array([rgb(c[k])]))[0]
        if min((max(t, e) + .05) / (min(t, e) + .05) for e in ends) < (3.5 if k == 'faint' else 4.5): return False
    return True

out = {}
for i, c in ALL:
    picture = cv2.resize(cv2.imread(f'{sys.argv[1]}/{i}.jpg'), (960, 600), interpolation=cv2.INTER_AREA)[..., ::-1].reshape(-1, 3) / 255
    out[i] = next(v for v in range(60, 100) if readable(c, picture, v)); print(i, out[i])
(Path(__file__).parent / 'veils.json').write_text(json.dumps(out, indent=2) + '\n', encoding='utf8', newline='\n')
