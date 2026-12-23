# Quiet West & Dust & Starlight for VS Code

Sixteen color themes: a day and a night for each of the seven places in Quiet West, and for the Dust & Starlight town. The themes are colors only. The moving painting behind the editor is [a separate step](#the-painting-behind-the-editor), because VS Code has no supported way to put one there.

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

## The painting behind the editor

![The paintings behind code in VS Code](https://raw.githubusercontent.com/buschbrian/claude-desktop-themes/main/pictures/vscode-background.jpg)

The painting follows the theme: choose **Quiet West: Zion Night** and Zion hangs there by night, with its mist, water and seeds moving. Any other theme takes it down. It moves only while the window is in front, and stays still if your computer is set to reduce motion.

**Before you do this:** it works by changing VS Code's own files. VS Code will say its installation "appears to be corrupt", and every VS Code update removes it. It uses another person's extension, [Custom CSS and JS Loader](https://marketplace.visualstudio.com/items?itemName=be5invis.vscode-custom-css), which runs the file you give it inside VS Code. Read both before you trust them. The themes work without any of this.

1. Install the themes, above, and then Custom CSS and JS Loader.
2. Download `live/vscode-background.js` from this repository and keep it somewhere it won't move.
3. Add its address to your `settings.json`. It has to start with `file:///`:

   ```json
   "vscode_custom_css.imports": ["file:///C:/Users/you/vscode-background.js"]
   ```

   On a Mac it looks like `file:///Users/you/vscode-background.js`.
4. Start VS Code with permission to change itself. On Windows, run it as administrator if it is installed for everyone. On a Mac, see the loader's own page.
5. Run **Reload Custom CSS and JS** from the Command Palette, and restart.

Run step 5 again after each VS Code update. To take it out, run **Disable Custom CSS and JS**.

How strong each painting is was measured, not guessed: code keeps at least 4.5 to 1 over all but the brightest and darkest hundredth of the picture, and comments 3.5 to 1. To change it, edit `VEILS` near the end of the file.

## Legibility

The build checks every text color, comments included, against the backgrounds it is used on, and stops if one falls below 4.45 to 1. Colors VS Code mixes itself, such as hovers, are not checked. Text over a selection is checked too, except for comments and line numbers.

## Change it

The colors are in `colors/palettes.py` in [the repository](https://github.com/buschbrian/claude-desktop-themes). `python colors/build.py` writes the themes again, and `python live/build.py` the background.
