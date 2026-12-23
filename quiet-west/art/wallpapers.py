"""Make the desktop pictures, 3840 by 2400: every scene of Quiet West and the Dust & Starlight town, by day and by night.

    python wallpapers.py <folder> [scene ...]

Needs Node for the town and Chrome to draw. Set CHROME to its path if it is somewhere unusual."""
import os, re, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import cv2

HERE = Path(__file__).parent; ROOT = HERE.parent.parent
WHEN = '2026-12-08T03:00:00Z'   # night over the middle of the town, with day at both ends
PLACES = [os.environ.get('CHROME'), shutil.which('google-chrome'), shutil.which('chrome'), 'C:/Program Files/Google/Chrome/Application/chrome.exe', '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome']

def town(out):
    subprocess.run(['node', ROOT / 'dust-and-starlight/scripts/preview.mjs', out, WHEN], check=True, stdout=subprocess.DEVNULL)
    svg = (out / 'town.svg').read_text(encoding='utf8'); (out / 'town.svg').unlink()
    rule = re.search(r'@media \(prefers-color-scheme:light\)\{((?:[^{}]*\{[^{}]*\})*)\}', svg)
    svg = re.sub(r'<text.*?</text>', '', svg)
    for hour, css in (('day', rule[1]), ('night', '')): (out / f'dust-and-starlight-{hour}.svg').write_text(svg.replace(rule[0], css), encoding='utf8')

def draw(chrome, svg, out):
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        png = Path(t) / 'p.png'
        subprocess.run([chrome, '--headless', '--hide-scrollbars', f'--user-data-dir={t}/c', '--window-size=3840,2400', f'--screenshot={png}', svg.as_uri()], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=120)
        picture = cv2.imread(str(png)); assert picture is not None and picture.shape[:2] == (2400, 3840), svg.name
        cv2.imwrite(str(out / (svg.stem + '.jpg')), picture, [cv2.IMWRITE_JPEG_QUALITY, 92]); print(svg.stem, flush=True)

def main():
    out = Path(sys.argv[1]).resolve(); out.mkdir(parents=True, exist_ok=True); want = sys.argv[2:]
    chrome = next(p for p in PLACES if p and Path(p).exists())
    with tempfile.TemporaryDirectory() as t:
        t = Path(t)
        if want != ['dust-and-starlight']: subprocess.run([sys.executable, HERE / 'fine.py', t, *want], check=True, stdout=subprocess.DEVNULL)
        if not want or 'dust-and-starlight' in want: town(t)
        with ThreadPoolExecutor(4) as pool: list(pool.map(lambda f: draw(chrome, f, out), sorted(t.glob('*.svg'))))

if __name__ == '__main__': main()
