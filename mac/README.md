# For the Mac

A moving desktop, still pictures of every place by day and by night, and matching colors for Terminal, iTerm and Ghostty.

The moving desktop and the script that joins the desktop pictures have been run on macOS 27. macOS reads the Terminal colors as intended, and Ghostty accepts its themes. The iTerm colors were made from a published description of the format and have not been tried yet. If something doesn't work, please open an issue.

## The moving desktop

A small app that plays the paintings behind your icons. It is drawn with Metal, with the sky, the far land, the mist and the near land each moving on their own. Clouds form and thin, their shadows cross the hills, wind passes through the leaves and grass, and rings spread on the water. Each place has its own life too:

- **Mount Rainier**, the **Tetons**, **Zion** and **Monument Valley:** a whole day in twelve minutes, described below
- **Delicate Arch:** a little dust, birds, and falling stars under the Milky Way
- **Bristlecone pine:** snowfall
- **Golden Gate:** gulls by day, cars crossing by night
- **Dust & Starlight:** keeps still, apart from its stars

These four are drawn in a newer way, with no picture behind them. The ground takes its shape from public USGS elevation, so as the sun crosses the sky its light and shadows cross the real ridges. In light mode it is always between first light and dusk, and in dark mode always night, with a moon and stars that turn as they do from there.

- **Mount Rainier:** mist lies in the valleys, a cap of cloud comes and goes over the summit, and someone walks the shore. By night a tent is lit by the water.
- **Tetons:** late September. The first light lands on the Grand Teton and comes down the peaks. Horses graze by a buck-rail fence, a canoe crosses, and the lamp in the Moulton barn is lit at dusk. The range stands 1.3 times its height.
- **Zion:** November, looking down the Virgin River to the Watchman. The low sun lights the walls on one side and then the other, a heron fishes, a tent is lit at night, and junipers grow where the real slopes are level enough to hold them.
- **Monument Valley:** from the rim, looking east past the West Mitten to the East Mitten and Merrick Butte. The sun rises between the buttes and its last light is on their walls. The survey smooths over thin spires and cliffs, so the Mittens' thumbs and the steepness of the walls are put back by hand. Hawks circle, dust blows along the rim, and a rider stops at the edge by day. By night the horse stands by a tent and a fire.

On a very wide display the near shore, with those on it, falls below the picture. Monument Valley gives up sky instead.

It follows light and dark mode and turns to a new place every five minutes. It rests when a window fills the screen. In Low Power Mode, or when Reduce Motion is on, the scenes still change but hold still. Every display gets the painting, and you can plug displays in and out while it runs.

It is built on your own Mac from [one folder](desktop), which needs Apple's command line tools. If you don't have them, run `xcode-select --install` first. In Terminal, in this repository's `mac` folder:

```
sh install.sh
```

```
open ~/Applications/"Quiet West.app"
```

Everything is in the mountain in the menu bar. **Next Scene** turns to another place now. **Change Scene** sets how often it turns, from every two minutes to each day, when it hangs the same place as Quiet West in the Claude app. Or choose a place to keep. **Start at Login**, in the same menu, has it start with your Mac. If you move the app, turn that off first and on again after. To update it, run `install.sh` again. If it is running, it starts again with the new one. To remove it, turn off **Start at Login**, quit it and delete the app.

**Glass over VS Code**, in the same menu, lets the painting show through the front window of Visual Studio Code, as if that window were frosted glass with a bright rim. Choose **Faint**, **Medium** or **Strong**. It is off to begin with. Nothing in VS Code is changed: the glass is a window of this app that lies on top, lets every click through and follows the other one about. It asks macOS only where windows are, not what is in them. It lies over the words too, so choose a fainter one if they are hard to read. If you share your whole screen, others see it.

It covers your desktop picture and does not change it, so the lock screen and the tint of the menu bar still come from that picture. For a close match, set the same place below.

## Desktop pictures

Sixteen pictures, 3840 by 2400, are in `wallpapers.zip` on the [releases page](https://github.com/buschbrian/claude-desktop-themes/releases). They work as ordinary pictures on any computer.

The `mac` folder inside it has each place's day and night already joined into one file that follows light and dark mode. In **System Settings**, **Wallpaper**, add one and choose **Automatic**.

To join them yourself, such as after changing the pictures, use the script here. It needs Apple's command line tools, which macOS offers to install the first time you run `swift`.

1. Unzip `wallpapers.zip` next to `make-wallpapers.swift`.
2. In Terminal, in that folder, run:

   ```
   swift make-wallpapers.swift wallpapers dynamic
   ```

3. In **System Settings**, **Wallpaper**, add a picture from the new `dynamic` folder and choose **Automatic**.

## Terminal

Open a file from `terminal/`. It adds a profile, which you can make the default in **Terminal**, **Settings**, **Profiles**. macOS may ask you to confirm, because the file was downloaded.

## iTerm

In **Settings**, **Profiles**, **Colors**, choose **Color Presets**, **Import**, and pick a file from `iterm/`. iTerm can use separate colors for light and dark mode: turn that on in the same place and choose a Day and a Night.

## Ghostty

Copy the files from `ghostty/` into `~/.config/ghostty/themes/`, making that folder if it isn't there. Then name a Day and a Night in Ghostty's settings file:

```
theme = light:Quiet West Zion Day,dark:Quiet West Zion Night
```

## Change them

`python colors/build.py` writes the Terminal, iTerm and Ghostty files. `python quiet-west/art/wallpapers.py <folder>` makes the desktop pictures, and `python live/build.py` the page the moving desktop plays. [relief.py](art/relief.py) gets the elevation for a place and works out its slopes and shadows. Its first lines say how to run it.
