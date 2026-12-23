# For the Mac

A moving desktop, still pictures of every place by day and by night, and matching colors for Terminal, iTerm and Ghostty.

The moving desktop and the script that joins the desktop pictures have been run on macOS 27. macOS reads the Terminal colors as intended, and Ghostty accepts its themes. The iTerm colors were made from a published description of the format and have not been tried yet. If something doesn't work, please open an issue.

## The moving desktop

A small app that plays the paintings behind your icons, with grass, leaves, water, mist and clouds all moving slowly, and a shooting star now and then at night. The Dust & Starlight town keeps still there. It follows light and dark mode, hangs a new place each day, the same one as Quiet West in the Claude app, or keeps one you choose, and rests when a window fills the screen, in Low Power Mode, or when Reduce Motion is on. Every display gets the painting, and you can plug displays in and out while it runs.

It is built on your own Mac from [one file](live-desktop.swift), which needs Apple's command line tools. If you don't have them, run `xcode-select --install` first. In Terminal, in this repository's `mac` folder:

```
sh install.sh
```

```
open ~/Applications/"Quiet West.app"
```

Choose a place, or quit, from the mountain in the menu bar. **Start at Login**, in the same menu, has it start with your Mac. If you move the app, turn that off first and on again after. To update it, run `install.sh` again. If it is running, it starts again with the new one. To remove it, turn off **Start at Login**, quit it and delete the app.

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

`python colors/build.py` writes the Terminal, iTerm and Ghostty files. `python quiet-west/art/wallpapers.py <folder>` makes the desktop pictures, and `python live/build.py` the page the moving desktop plays.
