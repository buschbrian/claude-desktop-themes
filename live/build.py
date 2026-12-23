"""Put the player and the pictures into one web page and one file for VS Code.

    python live/build.py
"""
import json, re
from pathlib import Path

HERE = Path(__file__).parent; ROOT = HERE.parent
read = lambda p: (ROOT / p).read_text(encoding='utf8')

def scenes():
    out = {}
    for name, body in re.findall(r"^  '?([a-z-]+)'?: \{ \.\.\.\w+, air: \{([^}]*)\}", read('quiet-west/hooks/scenes.ts'), re.M):
        title = re.search(r"export const title = (['\"])(.*?)\1", read(f'quiet-west/hooks/scenes/{name}.ts'))[2]
        out[name] = {'title': title, 'air': {k: float(v) for k, v in re.findall(r'(\w+): ([\d.]+)', body)}, 'svg': read(f'quiet-west/preview/{name}.svg')}
    assert len(out) == 7, list(out)
    # The town is still here, since outside Claude there is no live weather to move it, and has no names, which would lie behind code.
    out['dust-and-starlight'] = {'title': 'Dust & Starlight', 'air': dict.fromkeys(out['zion']['air'], 0), 'svg': re.sub(r'<text.*?</text>', '', read('dust-and-starlight/preview/town.svg'))}
    return out

def main():
    # "</" would end the page's script early, and JSON allows it to be written this way instead.
    data = json.dumps(scenes(), ensure_ascii=False, separators=(',', ':')).replace('</', '<\\/')
    fill = lambda f: read(f'live/{f}').replace('/*PLAYER*/', read('live/player.js')).replace('/*SCENES*/', data)
    for out, text in (('live/quiet-west.html', fill('page.html')), ('live/vscode-background.js', fill('editor.js').replace('/*VEILS*/', json.dumps(json.loads(read('live/veils.json')))))):
        p = ROOT / out; p.parent.mkdir(exist_ok=True); p.write_text(text, encoding='utf8', newline='\n'); print(out, len(text))

if __name__ == '__main__': main()
