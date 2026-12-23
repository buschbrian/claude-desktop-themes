# For the Mac

Desktop pictures of every place, by day and by night, and matching colors for Terminal and iTerm.

**None of this has been tried on a Mac yet.** It was made on Windows from published descriptions of the file formats. If something doesn't work, please open an issue.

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

`python colors/build.py` writes the Terminal and iTerm files. `python quiet-west/art/fine.py <folder>` draws the desktop pictures as SVG files.
