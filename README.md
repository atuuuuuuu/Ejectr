<div align="center">

<img src="assets/social-preview.png" alt="Ejectr: The disk wasn't ejected... Now you know who has it." width="100%">

[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-544DED?logo=apple&logoColor=white)](#requirements)
[![Swift](https://img.shields.io/badge/Swift-SwiftUI-45B0FF?logo=swift&logoColor=white)](#build-from-source)
[![License: MIT](https://img.shields.io/badge/license-MIT-544DED)](LICENSE)

[How it works](#how-it-works) · [Build](#build-from-source) · [Command line](#command-line) · [Limits](#limits)

</div>

> **The disk "USB" wasn't ejected because one or more programs may be using it.**

macOS knows exactly which program that is. It just doesn't tell you. **Ejectr** is a small menu bar app that does.
Click eject in Ejectr, and if the drive is busy you get a plain-English list instead of a dead end:

- **Preview** has holiday.heic open. `Quit`
- **rsync (Terminal)** has 3 files open, including photos.zip. `Stop`
- **Terminal** has a window open inside this drive. Type cd ~ there, or close the window.
- **Spotlight** is indexing this drive. It usually lets go within a minute.

Quit the app from the list and Ejectr ejects the drive for you as soon as the app has closed. If you're sure nothing
is writing to the drive, **Eject Anyway** force-unmounts it (after asking first).

Free, open source, offline. No account, no analytics, no admin password.

## How it works

1. Ejectr lists your external drives, SD cards, USB sticks and disk images in the menu bar.
2. Eject runs `diskutil eject`, the same as Finder.
3. When the eject is refused, Ejectr asks `lsof` which of your processes have files open on that drive, and reads
   the PID that `diskutil` blames. That second source catches system processes such as Spotlight, which `lsof` can't
   see without `sudo`.
4. Each process is matched to its app by walking up its parent chain, so a `zsh` inside a Ghostty window shows up as
   **Ghostty**, and known macOS helpers (`mds_stores`, `QuickLookUIService`, `backupd`) get their real names.

Ejectr never kills your shell. Apps are asked to **Quit** normally, so they can show their "save changes?" sheet.
Command-line programs get a polite `SIGTERM` (**Stop**).

## Build from source

Needs Xcode 15 or later on macOS 14 or later.

```sh
git clone https://github.com/atuuuuuuu/Ejectr.git
cd Ejectr
Scripts/build.sh        # builds a universal app, installs it to /Applications and opens it
```

Tests: `swift test`. `EJECTR_IT=1 swift test` also mounts a small disk image, holds a file open on it and checks that
Ejectr names the holder and can force-eject it.

## Command line

The app binary also answers one question from Terminal:

```sh
/Applications/Ejectr.app/Contents/MacOS/Ejectr --who /Volumes/USB
# Preview has holiday.heic open.
```

## Limits

- Network shares are not listed yet (`lsof` can hang on a server that has gone away).
- Without admin rights, only processes running as you are listed in full. System processes appear only when
  `diskutil` names them.
- Ejectr can't change Finder's own error dialog. Eject from Ejectr instead of Finder to get the explanation.

## Requirements

macOS 14 Sonoma or later. Apple silicon and Intel.

## License

[MIT](LICENSE) © 2026 atu. Also by atu: [Convrt](https://github.com/atuuuuuuu/Convrt) (hold Shift while dragging a
file to convert it) and [Scrollr](https://github.com/atuuuuuuu/Scrollr) (reverse your mouse, keep your trackpad).
