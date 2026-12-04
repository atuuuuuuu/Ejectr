<div align="center">

<img src="assets/social-preview.png" alt="Ejectr" width="100%">

[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-544DED?logo=apple&logoColor=white)](#requirements)
[![License: MIT](https://img.shields.io/badge/license-MIT-544DED)](LICENSE)

[Download](https://github.com/atuuuuuuu/Ejectr/releases/latest) · [How it works](#how-it-works) · [Build it yourself](#build-it-yourself) · [Known issues](#known-issues)

</div>

> The disk "USB" wasn't ejected because one or more programs may be using it.

Every Mac user has seen this. It never says which program, so you end up quitting apps one by one until it works,
or you pull the drive out and hope nothing breaks.

Ejectr is a small menu bar app that tells you. Eject a drive from Ejectr, and if something is holding it you get a
list like this:

- Preview has holiday.heic open. (Quit)
- rsync (Terminal) has 3 files open, including photos.zip. (Stop)
- Terminal has a window open inside this drive. Type `cd ~` there, or close the window.
- Spotlight is indexing this drive. It usually lets go within a minute.

Press Quit and Ejectr waits for the app to close, then ejects the drive. If you know nothing is being written,
there's an Eject Anyway button. It asks before doing anything.

It's free and MIT licensed. It doesn't go online and doesn't need your admin password.

<div align="center">
  <img src="assets/demo.gif" alt="Ejectr shows a drive called USB. The eject is refused and Ejectr says QuickTime Player has holiday.mov open, with a Quit button. After Quit the drive ejects and Ejectr says USB is safe to unplug." width="100%">
</div>

## Install

1. Download `Ejectr-macOS.zip` from the [latest release](https://github.com/atuuuuuuu/Ejectr/releases/latest) and unzip it.
2. Drag Ejectr into Applications and open it.
3. The app isn't notarized yet, so macOS will block it the first time. Go to System Settings > Privacy & Security,
   scroll down and click Open Anyway.

The eject icon shows up in your menu bar. If your menu bar is full and the icon is hidden behind the notch, open
Ejectr again from Spotlight and you get the same panel in a normal window.

## How it works

When you click eject, Ejectr runs `diskutil eject`, which is what Finder does too. If that fails, it looks for the
culprit in two places:

- `lsof` on the drive's mount point, which lists every one of your processes with a file open there.
- The PID that `diskutil` prints when it refuses ("Unmount was dissented by PID 444"). This one also catches system
  processes like Spotlight, which `lsof` can't see without `sudo`.

Then it walks each process up to the app it belongs to. A `zsh` running inside Ghostty shows up as Ghostty, and
`mds_stores` shows up as Spotlight.

Ejectr won't kill your shell. For apps it sends a normal Quit, so you still get the "save changes?" prompt.
Command line programs get a `SIGTERM`.

## Build it yourself

You need Xcode 15 or newer on macOS 14 or newer.

```sh
git clone https://github.com/atuuuuuuu/Ejectr.git
cd Ejectr
Scripts/build.sh    # builds the app, copies it to /Applications and opens it
```

Run the tests with `swift test`. `EJECTR_IT=1 swift test` also mounts a small disk image, keeps a file open on it and
checks that Ejectr finds the right process and can force the eject.

There's a command line mode too:

```sh
/Applications/Ejectr.app/Contents/MacOS/Ejectr --who /Volumes/USB
# Preview has holiday.heic open.
```

## Known issues

- Network drives aren't listed yet. `lsof` can hang when a server has gone away, and I haven't handled that.
- Without admin rights Ejectr only sees your own processes in full. System processes show up only if `diskutil`
  names them.
- It can't change Finder's error message. You have to eject from Ejectr to get the answer.

## Requirements

macOS 14 Sonoma or newer, on Apple silicon or Intel.

## License

MIT. Made by atu.

## More by atu

- [Convrt](https://github.com/atuuuuuuu/Convrt): hold Shift while dragging a file to convert it (HEIC to JPG, MOV to MP4, images to PDF). macOS.
- [Wheelie](https://github.com/atuuuuuuu/Wheelie): reverse your mouse wheel and keep your trackpad natural. macOS.
- [Crispwall](https://github.com/atuuuuuuu/crispwall): make any picture a sharp wallpaper for your exact screen.
- [Hookline](https://github.com/atuuuuuuu/hookline): see the parts of every song on Spotify's progress bar and loop any part.
- [Unpacked](https://github.com/atuuuuuuu/unpacked): explore your Spotify, Instagram and YouTube data exports in the browser.
- [Humanizer](https://github.com/atuuuuuuu/humanizer): find the sentences that read machine-made and rewrite only those.
