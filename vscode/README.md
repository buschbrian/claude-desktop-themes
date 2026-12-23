# Quiet West & Dust & Starlight for VS Code

Sixteen color themes: a day and a night for each of the seven places in Quiet West, and for the Dust & Starlight town. The moving paintings come with them: open one [beside your code](#the-painting-beside-your-code), or hang one [behind VS Code's own chat](#the-painting-behind-the-chat). Behind the code itself is [a separate step](#the-painting-behind-the-editor), because VS Code has no supported way to put one there.

| Place | The accent comes from |
| --- | --- |
| Grand Teton | Morning blue on the peaks |
| Monument Valley | Red rock at dusk |
| Delicate Arch | Sandstone |
| Bristlecone | High, cold lilac |
| Mount Rainier | Glacier blue |
| Zion | Cottonwood gold |
| Golden Gate | The bridge |
| Dust & Starlight | Violet |

## Install

It isn't in the Marketplace. Download `quiet-west-themes.vsix`, then in VS Code open the Extensions view, click **...**, choose **Install from VSIX** and pick the file. Or run this in the folder it is in:

```
code --install-extension quiet-west-themes.vsix
```

Then press **Ctrl+K Ctrl+T** (**Cmd+K Cmd+T** on a Mac) and type `Quiet West` or `Dust`.

To follow your computer's light and dark mode, turn on **Window: Auto Detect Color Scheme** in Settings, then choose a Day theme for **Preferred Light Color Theme** and a Night theme for **Preferred Dark Color Theme**.

## The painting beside your code

- **In the side bar.** Open **Painting** at the bottom of the Explorer. You can drag it to the panel or to the other side bar.
- **In a tab.** Run **Quiet West: Open the Painting** from the Command Palette.

It follows the theme: choose **Quiet West: Zion Night** and Zion hangs there by night. With any other theme it shows the painting of the day, by day or night to match. It moves only while the window is in front, and stays still if your computer or VS Code is set to reduce motion.

It runs a little code, all of it in `extension.js` and `painting.js`, and none of it until you open a painting. It makes no network requests, and works in folders you have not trusted.

## The painting behind the chat

VS Code can keep a still picture behind its own chat, in the Agents window. Run **Quiet West: Hang a Painting Behind the Chat** and pick a place. It is hung by night for dark themes and by day for light ones. After you change to another place's theme, run it again.

This changes four of your settings, which VS Code still calls experimental: `chat.agentSessions.preferredDarkBackgroundImage`, `chat.agentSessions.preferredLightBackgroundImage` and the `Layout` of each. **Quiet West: Take Down the Painting Behind the Chat** puts them back as they were. Do that before you remove the extension. It needs VS Code 1.138 or later on your own computer. It does not reach the Claude panel, which draws its own background.

## The painting behind the editor

![The paintings behind code in VS Code](https://raw.githubusercontent.com/buschbrian/claude-desktop-themes/main/pictures/vscode-background.jpg)

The painting follows the theme: choose **Quiet West: Zion Night** and Zion hangs there by night, with its water, leaves, grass and mist moving slowly. Any other theme takes it down. It moves only while the window is in front, and stays still if your computer or VS Code is set to reduce motion. The terminal and the Claude panel keep their own plain backgrounds.

There are two ways to hang it. VS Code supports neither, and the themes work without them.

### Start VS Code with it

This changes none of VS Code's files. It needs [Node](https://nodejs.org) 20 or later and a copy of this repository. Quit VS Code, and then run this in the repository's folder:

```
node live/start-vscode.mjs
```

Add a folder or file to the end to open it. New windows and reloaded ones get the painting too. Keep the script running while you work: **VS Code closes when it ends.** Unless you have turned Hot Exit off, anything unsaved is there when you open it again. To finish, quit VS Code. Opened the usual way, VS Code has no painting.

It uses a door VS Code leaves for debugging, `--remote-debugging-pipe`, which only the script can reach. It has been tried on a Mac with VS Code 1.151, and not yet on Windows or Linux.

### Add it to VS Code itself

This one stays without a script.

**Before you do this:** it works by changing VS Code's own files. VS Code will say its installation "appears to be corrupt", and every VS Code update removes it. It uses another person's extension, [Custom CSS and JS Loader](https://marketplace.visualstudio.com/items?itemName=be5invis.vscode-custom-css), which runs the file you give it inside VS Code. Read both before you trust them.

1. Install the themes, above, and then Custom CSS and JS Loader.
2. Download `live/vscode-background.js` from this repository and keep it somewhere it won't move.
3. Add its address to your `settings.json`. It has to start with `file:///`:

   ```json
   "vscode_custom_css.imports": ["file:///C:/Users/you/vscode-background.js"]
   ```

   On a Mac it looks like `file:///Users/you/vscode-background.js`.
4. Start VS Code with permission to change itself. On Windows, run it as administrator if it is installed for everyone. On a Mac this changes a signed app, so macOS may ask you to allow it under **App Management**, or refuse. It has not been tried there with the loader. The file itself was tested in VS Code 1.151 on a Mac without it.
5. Run **Reload Custom CSS and JS** from the Command Palette, and restart.

Run step 5 again after each VS Code update. To take it out, run **Disable Custom CSS and JS**.

### How strong it is

Each painting's strength was measured, not guessed: code keeps at least 4.5 to 1 over all but the brightest and darkest hundredth of the picture, and comments 3.5 to 1. To change it, edit `VEILS` near the end of the file.

## Legibility

The build checks every text color, comments included, against the backgrounds it is used on, and stops if one falls below 4.45 to 1. Colors VS Code mixes itself, such as hovers, are not checked. Text over a selection is checked too, except for comments and line numbers.

## Change it

The colors are in `colors/palettes.py` in [the repository](https://github.com/buschbrian/claude-desktop-themes). `python colors/build.py` writes the themes and the extension again, and `python live/build.py` the background.
