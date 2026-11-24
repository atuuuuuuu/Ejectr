# Launch posts

Post these yourself, from your own accounts, after the repo is public. Edit them so they sound like you.
Say you made it. Answer comments for the first few hours: that matters more than the post.

Order that worked for the big menu bar apps (Loop, Ice, WhatCable, FineTune all got their jump from Show HN):

1. Show HN on a weekday, 8–10 am US Eastern (21:00–23:00 in Ulaanbaatar).
2. r/macapps once it reopens for you on 14 Dec. Read their self-promo rule first.
3. r/SideProject and r/opensource the same week.
4. PRs to awesome-mac and open-source-mac-os-apps (the second needs 5 stars first).

## Show HN

Title: `Show HN: Ejectr – see which app is stopping your Mac from ejecting a disk`

Link: https://github.com/atuuuuuuu/Ejectr

First comment:

> I kept getting "The disk wasn't ejected because one or more programs may be using it" with my SD card and never knew
> which program. macOS knows, it just won't say. `diskutil eject` even prints the PID of the process that blocked it.
>
> Ejectr is a small menu bar app that ejects the drive, and when that fails it runs lsof on the mount point, takes the
> PID diskutil blamed, walks each process up to its app, and shows something like "Preview has photo.jpg open" with a
> Quit button. After you quit it, it ejects on its own. There's an Eject Anyway for when you know it's safe.
>
> Swift/SwiftUI, MIT, no network access. It isn't notarized yet, so you'll need Open Anyway the first time.
> Without sudo it only sees your own processes fully; root ones like Spotlight show up only when diskutil names them.
> Happy to hear what it gets wrong on your machine.

## r/macapps

Title: `I made a free menu bar app that tells you which app is blocking "eject"`

> You know the "disk wasn't ejected because one or more programs may be using it" popup. I got tired of guessing, so
> I made Ejectr. Click eject in it and if something's holding the drive it tells you what, like "QuickTime Player has
> holiday.mov open", with a button to quit it. Then it ejects by itself.
>
> Free and open source (MIT): https://github.com/atuuuuuuu/Ejectr
>
> It's my third little Mac app after Convrt and Scrollr. Not notarized yet, so first launch needs Open Anyway in
> Privacy & Security. Tell me if it names the wrong thing on your Mac.

## r/SideProject

Title: `Ejectr: a tiny Mac app that answers "which program is using my disk?"`

> Small weekend-size project. macOS refuses to eject a drive but never says who's using it. Ejectr asks lsof and
> diskutil, then shows the answer in plain English with a Quit button. Swift, MIT, about 600 lines.
> Repo + 18 s demo video: https://github.com/atuuuuuuu/Ejectr
