# For the Mac

A moving desktop, still pictures of every place by day and by night, and matching colors for Terminal and iTerm.

The moving desktop and the script that joins the desktop pictures have been run on macOS 27. The Terminal and iTerm colors were made from published descriptions of the file formats and have not been tried in those apps yet. If something doesn't work, please open an issue.

## The moving desktop

A small app that plays the paintings behind your icons, with their mist, water and seeds. It follows light and dark mode, hangs a new place each day or keeps one you choose, and rests when it is covered, in Low Power Mode, or when Reduce Motion is on.

It is built on your own Mac from [one file](live-desktop.swift), which needs Apple's command line tools. macOS offers to install them the first time you run `swift`. In Terminal, in this repository's `mac` folder:

```
sh install.sh
```

```
open ~/Applications/"Quiet West.app"
```

Choose a place, or quit, from the mountain in the menu bar. To have it start with your Mac, add it in **System Settings**, **General**, **Login Items**. To remove it, quit it and delete the app.

It covers your desktop picture and does not change it, so the lock screen and the tint of the menu bar still come from that picture. For a close match, set the same place below.

## Desktop pictures

Sixteen pictures, 3840 by 2400, are in `wallpapers.zip` on the [releases page](https://github.com/buschbrian/claude-desktop-themes/releases). They work as ordinary pictures on any computer.

To have one follow light and dark mode, join its day and night into one file. This needs Apple's command line tools, which macOS offers to install the first time you run `swift`.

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

## Change them

`python colors/build.py` writes the Terminal and iTerm files. `python quiet-west/art/wallpapers.py <folder>` makes the desktop pictures, and `python live/build.py` the page the moving desktop plays.
