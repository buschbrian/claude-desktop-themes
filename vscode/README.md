# Quiet West & Dust & Starlight for VS Code

Sixteen color themes: a day and a night for each of the seven places in Quiet West, and for the Dust & Starlight town. Colors only. VS Code has no supported way for a theme to put a picture behind the editor.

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

## Legibility

The build checks every text color, comments included, against the backgrounds it is used on, and stops if one falls below 4.4 to 1. Text over a selection is checked too, except for comments and line numbers.

## Change it

The colors are in `colors/palettes.py` in [the repository](https://github.com/buschbrian/claude-desktop-themes). `python colors/build.py` writes these files again.
