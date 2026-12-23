# Claude desktop themes

Two living looks for Claude Code in the Claude desktop app. Each one paints a scene behind the chat and sets the app's colors to match, in light and dark mode. Everything is drawn in code.

## Quiet West

Seven places in the American West: the Tetons, Monument Valley, Delicate Arch, a bristlecone pine, Mount Rainier, Zion and the Golden Gate. Misty morning in light mode, moonlight in dark mode, and a new painting each day. [More about it](quiet-west/README.md)

![Delicate Arch with the La Sal Mountains behind](quiet-west/preview/delicate-arch.svg)

<p>
<img src="quiet-west/preview/tetons.svg" alt="Tetons, Mormon Row" width="49%">
<img src="quiet-west/preview/rainier.svg" alt="Mount Rainier, Reflection Lakes" width="49%">
</p>

## Dust & Starlight

A town of eight real dark-sky places around the world, each under its own live weather, sun, moon and stars. Click the backdrop to walk through town. [More about it](dust-and-starlight/README.md)

![The town, with day over some places and night over others](dust-and-starlight/preview/town.svg)

The pictures on this page follow your browser's light or dark setting. They are still; the scenes in the app move a little.

## The same places elsewhere

**VS Code.** A day and a night theme for each place, sixteen in all. The moving painting comes with them: open it in the side bar or in a tab, and it follows your theme. VS Code has no supported way to put one behind your code, but there are two ways to do it anyway, and one of them leaves its files alone. In the Claude panel, Quiet West's `/west` opens a still painting beside the chat. [How to install them](vscode/README.md)

![The paintings behind code in VS Code](pictures/vscode-background.jpg)

**Phone.** In the Code tab of the Claude app, both looks can hang behind the chat, holding still. Neither has been tried on a phone yet. [How to set it up](quiet-west/README.md#on-a-phone)

**Mac.** A moving desktop that follows light and dark mode, still desktop pictures, and colors for Terminal, iTerm and Ghostty. [More about them](mac/README.md)

**Anywhere else.** `live/quiet-west.html` plays every place in a browser, or in any program that can use a web page as a background. The arrow keys turn to the next one.

The rest of this page is about the two looks for the Claude desktop app.

## Before you start

- You need the Claude desktop app for Mac or Windows, with the **Code** tab. The scenes do not show in ordinary chats or in the terminal.
- Update the app first. The looks need Claude Code 2.1.329 or later. To check, type `/status` in a local Code session.
- Use a **local** session. Looks do not run in WSL sessions, and may not show in SSH or cloud sessions.
- A look is a plugin, which means it runs code on your computer. The code is all here to read. Quiet West makes no network requests. Dust & Starlight asks Open-Meteo for the weather at its eight places and NOAA for the aurora index, and sends nothing about you.

## Install

Pick one look to start with. Only one can show at a time.

### In the desktop app

1. Open the **Code** tab and start a local session in any folder.
2. Click **+** next to the prompt box, then **Plugins**.
3. Choose **Add marketplace** and enter:

   ```
   buschbrian/claude-desktop-themes
   ```

4. Choose **Quiet West** or **Dust & Starlight** from the list, then **Add plugin**. If you are asked where to install it, choose your user account so it works in every folder.
5. Start a new local session. The scene appears behind the chat.

Menu names change a little between versions. If you see **Add plugins** or **Browse plugins** instead, start there. If you can't find **Add marketplace**, use the commands below.

### With commands

This needs the `claude` command: see [Claude Code setup](https://code.claude.com/docs/en/setup). The desktop app's local sessions use the same plugins as the terminal on the same computer. Run these in a terminal, not in the chat.

For Quiet West:

```
claude plugin install quiet-west --marketplace buschbrian/claude-desktop-themes
```

For Dust & Starlight:

```
claude plugin install dust-and-starlight --marketplace buschbrian/claude-desktop-themes
```

If you are asked whether to add the marketplace, answer `y`. Inside a terminal session of Claude Code, the same lines work as `/plugin install ...`.

Then start a new local session in the desktop app's Code tab.

## Use

| Look | Type this in the chat | What happens |
| --- | --- | --- |
| Quiet West | `/west` | Opens the painting beside the chat, with a button for each place |
| | `/west zion` | Hangs one and keeps it |
| | `/west next` | Moves to the next one and keeps it |
| | `/west daily` | Goes back to a new one each day |
| Dust & Starlight | `/sky-town` | Opens a board with the conditions at every place |
| | Click the bare backdrop | Walks the town west or east |

For moonlight or morning, switch the app between dark and light mode.

## Switch, update or remove

If you install both, turn one off:

```
claude plugin disable dust-and-starlight@claude-desktop-themes
```

```
claude plugin enable quiet-west@claude-desktop-themes
```

Swap the names to go the other way. In the app, look under **+**, **Plugins**, **Manage plugins**.

To get a newer version, refresh the collection and then update the look:

```
claude plugin marketplace update claude-desktop-themes
```

```
claude plugin update quiet-west@claude-desktop-themes
```

To remove one:

```
claude plugin uninstall quiet-west@claude-desktop-themes
```

Start a new session after any of these. With the look off, the app goes back to its own colors.

## If it doesn't show

- **Nothing changed.** Start a new local session in the Code tab. Sessions that were already open may keep the old look.
- **Still nothing.** Run `claude plugin list` and check that the look is there and enabled. Then check the version with `/status` and update the app.
- **The wrong scene shows.** Another plugin is setting a look too. Turn that one off.
- **Dust & Starlight has no weather.** It may be offline. It draws the sky from the clock until the weather comes back.

If something still looks wrong, open an issue with your system and the version from `/status`.

## Change them

Clone this repository, edit a look, and load it for one session:

```
claude --plugin-dir ./quiet-west
```

`claude plugin validate ./quiet-west` and `claude plugin test ./quiet-west` check it. Each look's own page says where its colors and drawings live.

## Thanks and license

The idea for Quiet West came from [a short film of four painted scenes](https://x.com/mannaagi/status/2135369445581484118), credited there to Keke. Nothing from the film is used here. Elevation data is from the U.S. Geological Survey. Weather is by [Open-Meteo](https://open-meteo.com/) (CC BY 4.0, and its free service is for non-commercial use). The aurora index is from NOAA's Space Weather Prediction Center, and the stars are from the Yale Bright Star Catalogue.

`make-colors.js` and `make-colors.d.ts` come unchanged from Claude Code's own kit for making mods. The rest is under the [MIT license](LICENSE). This is a personal project, not made or endorsed by Anthropic.
