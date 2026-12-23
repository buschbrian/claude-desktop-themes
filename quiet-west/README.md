# Quiet West

A look for Claude Code in the Claude desktop app: seven places in the American West, painted in code behind the chat. In light mode it is a misty morning. In dark mode it is the same place by moonlight or under the Milky Way. A new painting hangs each day, the same one as on [the moving Mac desktop](../mac/README.md).

![Delicate Arch with the La Sal Mountains behind](preview/delicate-arch.svg)

The pictures here follow your browser's light or dark setting too.

<p>
<img src="preview/tetons.svg" alt="Tetons, Mormon Row" width="49%">
<img src="preview/rainier.svg" alt="Mount Rainier, Reflection Lakes" width="49%">
<img src="preview/monument-valley.svg" alt="Monument Valley" width="49%">
<img src="preview/zion.svg" alt="The Watchman, Zion" width="49%">
<img src="preview/bristlecone.svg" alt="Bristlecone pine under Wheeler Peak" width="49%">
<img src="preview/golden-gate.svg" alt="Golden Gate" width="49%">
</p>

## Install

```
/plugin install quiet-west --marketplace buschbrian/claude-desktop-themes
```

[The main page](../README.md#install) has the steps for the desktop app.

The painting hangs behind the chat in the desktop app. VS Code's Claude panel has nowhere to put it there, so `/west` opens it beside the chat, holding still. The terminal shows no painting.

### On a phone

On a phone the painting has more sky, so the place sits low and your words lie above it. It holds still, under the app's own colors. It shows in the **Code** tab of the Claude app, and not in ordinary chats.

- **A session on your computer:** with Quiet West installed there, type `/remote-control` in the session, and then open it from the Code tab on your phone.
- **A cloud session:** plugins on your computer don't reach these. At [claude.ai/customize/plugins](https://claude.ai/customize/plugins), add `buschbrian/claude-desktop-themes` as a marketplace, turn on Quiet West, and start a new session.

It was checked at the size of a phone, and not yet in the app on one. The app doesn't draw plugins in every session.

## Use

| Type | What happens |
| --- | --- |
| `/west` | Opens the painting beside the chat, with a button for each place. In the terminal, lists them |
| `/west zion` | Hangs one and keeps it |
| `/west next` | Moves to the next one and keeps it |
| `/west daily` | Goes back to a new one each day |

The mist drifts, water moves a little, wind stirs the leaves of the near trees, and a few cottonwood seeds cross some of the scenes. Mist thins around the pointer. If another plugin sets a look too, turn one of them off.

## How it is made

There are no photographs or generated images. Python scripts in `art/` draw each scene as a vector picture of around 100,000 characters, and one small shader, `hooks/air.ts`, adds the movement. The moving desktop has its own, in `../live/player.js`, where grass bends, clouds drift and boats ride the water too. It knows what may move from names that the scripts give the parts of each picture.

The Tetons, the Watchman, Rainier, Wheeler Peak, the La Sals and the buttes of Monument Valley start from USGS elevation data, seen from a real spot on the ground. They are paintings, not survey views: heights are stretched in most of them, some ridgelines are roughened, and mist covers what was awkward. The arch is shaped by hand. The Golden Gate Bridge follows its published dimensions, with invented hills. Trees, barns, people and animals are made up.

Run these from the `quiet-west` folder. To repaint the scenes you need Python with NumPy, OpenCV and contourpy:

```
python art/build.py
python art/build.py zion
```

`python art/wallpapers.py <folder>` draws them again with more detail than the app allows, for desktop pictures.

To watch the movement in a browser, with a recent Node:

```
node art/play.mjs
```

`art/terrain.py` makes the views in `art/views/` from elevation files. The views are included, so you only need it to add a place.

## Thanks

The idea came from [a short film of four painted scenes](https://x.com/mannaagi/status/2135369445581484118), credited there to Keke, in the manner of Chinese gongbi painting. Nothing from the film is used here. Elevation data is from the U.S. Geological Survey's 3D Elevation Program and its 2007 to 2008 lidar survey of Mount Rainier (Data Series 549).

`hooks/make-colors.js` comes unchanged from Claude Code's own kit for making mods. The rest is under the MIT license.
