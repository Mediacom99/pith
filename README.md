<p align="center">
  <img src="Support/AppIcon.svg" width="128" height="128" alt="Pith's icon: a citrus cross-section in grays, the white pith between the peel and the segments.">
</p>

<h1 align="center">Pith</h1>

<p align="center"><b>A keyboard-only launcher and clipboard manager for macOS.</b></p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-000?logo=apple&logoColor=white" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Apple%20Silicon-only-000" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/Swift-6.4-F05138?logo=swift&logoColor=white" alt="Swift 6.4">
  <img src="https://img.shields.io/badge/dependencies-1%20%28Sparkle%29-2ea44f" alt="Dependencies: 1">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="License: GPL-3.0"></a>
  <img src="https://img.shields.io/badge/status-beta-orange" alt="Status: beta">
</p>

Press ⌘P from any app, type a few letters, press ⏎: apps, files and folders in one ranked list, with their actions on
⌘K. Press ⌘⇧V for everything you've copied. Native AppKit, always resident, and free: no account, no telemetry, no AI.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/snapshots/recent-dark.png">
    <img src="docs/snapshots/recent-light.png" width="680" alt="The launcher open on its recent list: a large tile shows the selected file, Quarterly_Budget_Review.pdf, with Open ↩ and Actions ⌘K; below it a compact list of recent apps, files and folders.">
  </picture>
</p>

```sh
curl -fsSL https://pith.edoardobertoli.xyz/install.sh | sh
```

For macOS 26 Tahoe or later on Apple Silicon. Or download [Pith.dmg](https://pith.edoardobertoli.xyz/Pith.dmg); see
[Install](#install).

> Pith: the essential part, and nothing else.
>
> **Pith is in beta.** I use it every day, but expect rough edges. Fixes arrive on their own with each update; please
> [report what you find](https://github.com/Mediacom99/pith/issues).

[Why](#why) · [Features](#features) · [Install](#install) · [Keys](#keys) · [Configuration](#configuration) ·
[Privacy and permissions](#privacy-and-permissions) · [Updates](#updates) · [FAQ](#faq) · [Uninstall](#uninstall) ·
[Performance](#performance) · [Roadmap](#roadmap) · [Feedback](#feedback) · [Build from source](#build-from-source) ·
[License](#license)

## Why

I used Raycast, and I think they did a great job. But all I ever needed was the launcher. I don't need most of the
tools, I'm tired of AI being put into everything, and RAM isn't something I can hand out freely to my programs
anymore.

So this is a launcher for people who need a launcher. Not a whole app environment hidden behind one, built mostly to
justify a subscription.

- **Instant.** Everything is prepared at launch and kept in memory, so ⌘P only shows what's ready.
- **Keyboard only.** The row you want is usually the first.
- **Small.** Native AppKit and Swift, one dependency (Sparkle, for updates), about 0% CPU when idle.
- **Private.** No account, no telemetry, no AI. Your clipboard and files never leave your Mac.
- **Plain.** It follows the system's appearance, and its settings are one text file.

## Features

### Launcher

<table>
  <tr>
    <td width="50%" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/snapshots/search-dark.png">
        <img src="docs/snapshots/search-light.png" alt="Typing “te”: TextEdit on the tile with Open ↩ and Actions ⌘K, then Image Capture, Stickies and Quit Pith.">
      </picture>
      <p align="center"><sub><b>Type a few letters, press ⏎</b></sub></p>
    </td>
    <td width="50%" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/snapshots/actions-dark.png">
        <img src="docs/snapshots/actions-light.png" alt="⌘K on a file: the file stays on the tile, the list shows its actions.">
      </picture>
      <p align="center"><sub><b>⌘K</b>: the actions for what's selected</sub></p>
    </td>
  </tr>
</table>

- **Apps, files and folders** in one list. Every word you type must match, in any order, so `acme deploy` finds
  `deploy.sh` in a folder called Acme. What you open often comes first.
- **System Settings' pages** too: type `blue` and ⏎ opens Bluetooth. They're read from macOS, in its language.
- **By extension:** `*.pdf` lists your PDFs, newest first; `budget *.pdf` finds the ones about a budget.
- **Paths, as in a terminal:** start with `~/` or `/` and the list shows what's in that folder; ⇥ fills in the
  selected name.
- **Actions on ⌘K:** Open With…, Reveal in Finder, Copy Path, Copy File, Zip, Move to Trash, Open in Terminal; Quit
  and Force Quit for a running app (Force Quit asks for a second ⏎). ⌘Y, or Space on an empty field, is Quick Look.
- **Files stay current:** they're indexed in memory and updated as they change on disk.
- **Before you type,** it lists what you opened last, the apps that are open, or nothing at all: your choice.
- **No Dock or menu bar icon.** Pith's own commands are in the launcher: Clipboard History, Check for Updates, Open
  Config, Pause Clipboard Recording, Quit Pith.

### Clipboard

<table>
  <tr>
    <td width="50%" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/snapshots/clipboard-text-dark.png">
        <img src="docs/snapshots/clipboard-text-light.png" alt="The clipboard history: YAML copied from Terminal on the tile with Paste ↩ and Actions ⌘K, and below it a link, an image, a PDF and a pinned note.">
      </picture>
      <p align="center"><sub><b>⌘⇧V</b>: everything you copied, newest first</sub></p>
    </td>
    <td width="50%" valign="top">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="docs/snapshots/clipboard-image-dark.png">
        <img src="docs/snapshots/clipboard-image-light.png" alt="A copied screenshot of a bar chart on the tile, 1600 × 1000, PNG, 43 KB.">
      </picture>
      <p align="center"><sub>Images, files and links, each with a preview</sub></p>
    </td>
  </tr>
</table>

- **Everything you copy:** text, rich text, images, files and links, with the app they came from.
- **⏎ pastes** the selected clip into the app you were in. On ⌘K: Copy to Clipboard, Paste as Plain Text, Open Link,
  Reveal in Finder, Save as File, Pin, Delete.
- **Paste next:** each ⌃⌥V pastes the last clip you copied, then the one before it, and so on, without opening
  anything. Stop for 10 seconds, or copy something new, and it starts again from the newest.
- **Search** by the words in a clip or a file's name. Pinned clips come first, and are never dropped.
- **Passwords aren't recorded:** copies that password managers mark as concealed are skipped. Recording can be
  paused from the launcher.
- **Kept for 30 days, up to 2 GB,** whichever comes first; pins don't count. Both are settings.

## Install

Pith needs macOS 26 Tahoe or later, on a Mac with Apple Silicon. It's free.

**In Terminal** (recommended):

```sh
curl -fsSL https://pith.edoardobertoli.xyz/install.sh | sh
```

It downloads Pith, checks that it's signed with Pith's own certificate, copies it into Applications and opens it. A
file downloaded this way isn't marked as coming from the internet, so macOS opens Pith right away. Running it again
replaces Pith and keeps your settings and history.

**With the installer:** download [Pith.dmg](https://pith.edoardobertoli.xyz/Pith.dmg), open it, and drag Pith onto
Applications. Pith isn't notarized by Apple, so macOS stops it the first time you open it: press Done, then in System
Settings → Privacy & Security, scroll down, press Open Anyway and confirm.

Then press **⌘P**. Pith starts at login and updates itself. It asks for a permission only when a feature first needs
it: see [Privacy and permissions](#privacy-and-permissions).

Pith's downloads are on `pith.edoardobertoli.xyz` and in this repository's
[releases](https://github.com/Mediacom99/pith/releases).

## Keys

| Key | What it does |
|---|---|
| ⌘P | Open or close the launcher, from any app |
| ⌘⇧V, or Clipboard History in the launcher (type `c`) | Open the clipboard history; ⌫ on its empty field goes back to the launcher |
| ⌃⌥V | Paste next: the last clip copied, then the one before it at each press, from any app |
| ↑ ↓ or ⌃K ⌃J | Move the selection |
| ⏎ | Open the selected item, run the selected action, or paste the selected clip into the app you were in |
| ⌘K | Show the selected item's actions, or go back to the search |
| ⌘Q ⌘W ⌘E ⌘R ⌘T ⌘Y ⌘U | In ⌘K, run the 1st to 7th action (each row shows its letter) |
| ⎋ | Back one level, or close |
| ⌘Y, or Space with an empty field | Quick Look the selected file |

These are the defaults: every one can be changed in the config, under `[hotkeys]` and `[keys]`.

## Configuration

Pith's settings are in `~/.config/pith/config.toml`; Open Config in the launcher opens it. It's created on the first
launch with every setting at its default and explained, and a saved change applies right away. A mistake shows up as
a row at the top of the launcher, where ⏎ opens the file; until it's fixed, the settings it touches stay as they were.

Updates never touch the file. A setting added in a later version works with its default until you write it in.

```toml
[hotkeys]
launcher = "cmd+p"
clipboard = "cmd+shift+v"   # "" turns it off
paste_next = "ctrl+alt+v"   # the last clip copied, then the one before at each press; "" turns it off

[keys]                      # the keys inside Pith: one, or a list; [] turns one off
up = ["up", "ctrl+k"]
down = ["down", "ctrl+j"]
open = "return"
actions = "cmd+k"
back = "escape"
preview = ["cmd+y", "space"]
run_actions = ["cmd+q", "cmd+w", "cmd+e", "cmd+r", "cmd+t", "cmd+y", "cmd+u"]
to_launcher = "backspace"   # from the clipboard back to the launcher
complete = "tab"            # in a path (~/Documents/re), fills in the selected name

[launcher]
empty_state = "recent"      # "recent", "running" or "none"
clipboard_alias = "c"       # "c" lists Clipboard History first; "c " opens the clipboard
launch_at_login = true
system_settings = true      # System Settings' pages among the results
folders = ["~"]             # a folder here is searched even inside one ignore skips: "~/Dropbox", "~/.config"
ignore = [".*", "~/Library", "node_modules", ".build", "*.photoslibrary"]
max_depth = 6

[clipboard]
max_size_gb = 2             # whichever is reached first drops the oldest clips; pinned ones stay and don't count
max_age_days = 30

# The rest are examples, not defaults.
[actions]
terminal = "Ghostty"        # the app Open in Terminal uses; "Terminal" by default

[open_with]
pdf = "Preview"             # extension or type → app; other files open in their default app
"Visual Studio Code" = ["md", "txt", "json", "toml"]   # or an app → its list; toml is config.toml too

[open_links]
https = "Firefox"           # URL scheme → app, for links from the clipboard (https covers http)
```

## Privacy and permissions

Pith keeps everything on your Mac: the settings in `~/.config/pith/`, the clipboard and recent history in
`~/Library/Application Support/pith/`. It has no account and sends nothing about you. Its only network access is
checking `pith.edoardobertoli.xyz` for an update, at most once a day.

macOS asks for each permission the first time a feature needs it:

| Permission | Asked when | Used for | Without it |
|---|---|---|---|
| Accessibility | Your first paste from the clipboard, or first ⌃⌥V | Pressing ⌘V in the app you were in | ⏎ copies the clip instead, and you press ⌘V |
| Desktop, Documents, Downloads | The first launch, while files are indexed | Finding the files in those folders | Those folders' files don't show up; the rest do |
| Notifications | The first time Pith has something to say | Saying an update is in, a zip or a saved file is ready, or an action failed | Pith stays silent |

If macOS is set to keep Pith from reading the clipboard, the clipboard history says so, and ⏎ on that notice opens
the setting.

## Updates

Pith checks for an update at most once a day and downloads it in the background. Update Pith then appears in the
launcher and restarts into the new version; otherwise it installs when Pith quits. Check for Updates checks right
away. A notification says when Pith has updated, or why it couldn't. Settings, history and permissions carry over,
and the Quit Pith tile shows the version you have.

## FAQ

**⌘P prints in my apps. Can Pith use another key?** Yes: set `[hotkeys] launcher` in the config, for example
`"alt+space"`. If another app already holds the key you pick, the launcher says so. Opening Pith.app from Finder or
Spotlight opens the launcher too.

**⏎ copies a clip instead of pasting it.** Pith needs Accessibility access to press ⌘V for you. Turn Pith on in
System Settings → Privacy & Security → Accessibility; the clipboard shows a notice that opens it.

**macOS says Pith can't be opened.** That's the installer's first open, since Pith isn't notarized: use Open Anyway
in System Settings → Privacy & Security, or install with the Terminal line, which skips it.

**A file doesn't show up.** Pith searches `folders` (your home folder by default), skips what `ignore` lists (hidden
files and `~/Library` by default), and goes `max_depth` folders deep (6). For Desktop, Documents and Downloads, macOS
must allow it (System Settings → Privacy & Security → Files & Folders).

**Does an update change my config.toml?** No. Pith writes the file only when there isn't one.

**Where's the menu bar icon?** There isn't one. Pith's commands are in the launcher: type "quit" for Quit Pith,
"config" for Open Config.

**Notifications only show up in Notification Center, with no banner.** macOS holds back every app's banners while
your screen is shared or mirrored, or while a Focus is on. Stop sharing, or turn on "Allow notifications when
mirroring or sharing the display" in System Settings → Notifications.

**A notification has a blank icon.** That's macOS's icon cache, kept from an older Pith. Run this, then open Pith
again (it asks for your password):

```sh
sudo rm -rf /Library/Caches/com.apple.iconservices.store; sudo killall iconservicesd; killall iconservicesagent NotificationCenter usernoted
```

## Uninstall

1. Quit Pith: Quit Pith in the launcher.
2. To clear its permissions too, run `tccutil reset All dev.edoardo.pith` while Pith is still installed.
3. Move `Pith.app` from Applications to the Trash.
4. To remove its settings and history:

   ```sh
   rm -rf ~/.config/pith ~/Library/Application\ Support/pith ~/Library/Caches/dev.edoardo.pith
   defaults delete dev.edoardo.pith
   ```

If Pith is still listed in System Settings → General → Login Items, remove it there.

## Performance

The targets are requirements, and every change is measured against them. Each says what it measures and why
(`FEATURES.md` §1): on screen, from the key press to the panel drawn, typical (the median), with 19 times in 20 in
brackets; and the app's own work, which has to stay small as the number of files grows.

| | Target | Measured |
|---|---|---|
| ⌘P → panel | 16 ms (33 ms) on screen | 0.6–0.8 ms of the app's own work; 24–26 ms (28–29 ms) on screen, mostly the window server (being worked on) |
| Keystroke → results | 8 ms (16 ms) on screen; 5 ms of work up to 100,000 files | 2.3–2.9 ms of work over 110 apps and 35,800 files; on screen 10 ms (25–27 ms) typing at an average speed, 17 ms (27–28 ms) typing fast, the slow ones mostly keys typed in the first half second after the panel opens (being worked on) |
| ⌘⇧V with a month of clipboard | 16 ms (33 ms) on screen | 1.4 ms of work for 5,000 clips with 312 screenshots, and 26–27 ms (29–32 ms) on screen with a real history of a few hundred clips (being worked on); a keystroke in it 0.16 ms of work, 16–19 ms (20–24 ms) on screen |
| Clipboard search | 5 ms of work | 0.01–1.6 ms over 5,000 clips; 2.4 ms at worst, with every clip at 4,096 characters |
| Loading a month of clipboard at launch | | 5.8 ms |
| Idle CPU | 0% | 0%, about 7 wakeups a minute: no polling but the clipboard's change check, which macOS coalesces |
| Memory | as little as the features need | 43 MB at launch; 53 MB after searching, the clipboard and pasting; 63 MB after a first Quick Look, and up to 90 MB after scrolling a long PDF in it (being worked on). A month of clipboard adds 6.9 MB |

**Measured on** 24 November 2026 (on screen: 30 November, the released 0.4.0, on a 60 Hz display), on a MacBook Pro
(Mac16,8) with an Apple M4 Pro (12 cores: 8 performance, 4 efficiency) and 24 GB of memory, on macOS 27.2.1.

**How:**
- **Work** (`make bench`): Swift Testing benchmarks in a release build drive the real AppKit panel off screen, never
  on it, and average 20–50 rounds after a warm-up. The launcher's run over the Mac's installed apps and its real home
  folder with the default rules. The clipboard's run over a generated month: 5,000 clips, mostly short texts, some
  long, a few at the 4,096-character cap, and 312 screenshots stored as files with their thumbnails.
- **On screen** (`make latency`): Pith logs the time from the hotkey or key press to the panel drawn, while a fixed
  list is typed: 20 searches and 20 clipboard openings. A small tool types it the same way every time, at 52 words a
  minute (an average person) and at 100 (a fast typist), twice each; the ranges cover both runs.
- **Memory, CPU and threads** (`footprint` every 2 s, `heap` after each step, `top`): the installed app right after
  launch, then after each use in turn, 20 s apart. At launch 22.5 MB of the 43 MB is the heap and 5.8 MB the icon
  bitmaps. Quick Look runs inside Pith: its first preview adds 6 MB of heap that stays, and a long PDF scrolled in it
  peaks at 121 MB and leaves its freed memory scattered where macOS doesn't take it back.

Nothing blocks the main thread: file access, icon rendering and app launches run in the background. Icons are
rendered once, at their exact pixel size, and rows have fixed frames.

## Roadmap

- [x] Launcher: apps, files, folders, ⌘K actions, Quick Look, Zip
- [x] Stage, the visual design: the tile, compact rows, light and dark
- [x] Updates from `pith.edoardobertoli.xyz`, with Check for Updates in the launcher
- [x] Clipboard manager: history with previews, pins, search, paste into the previous app, paste next
- [x] Better search: System Settings pages, files by extension (`*.pdf`), paths with Tab completion, one app for a
  list of extensions
- [ ] Editing a clip's text, and Edit Image
- [ ] Calculator: math, units, currency and programmer expressions, as the top result
- [ ] On-screen latency down to the targets
- [ ] Lua scripting, later: your own commands, ⌘K actions, hotkeys and clipboard hooks in `~/.config/pith/init.lua`,
  through a small internal API, so the core stays minimal

## Feedback

Found a bug, or missing something? [Open an issue](https://github.com/Mediacom99/pith/issues) with what you did and
the version, which the Quit Pith tile in the launcher shows. Pull requests are welcome too: open them against
`staging`. Edoardo reviews each one before it's merged.

## Build from source

You need a Mac with Apple Silicon, macOS 26, and Xcode with Swift 6.4. The code is a Swift package; there's no Xcode
project.

```sh
git clone https://github.com/Mediacom99/pith.git
cd pith
make certificate   # once: a local signing certificate, so permissions survive reinstalls (asks for your password)
make install       # build, copy to /Applications and launch
```

`make install` replaces the Pith in /Applications, which takes ⌘P from every app; `make uninstall` quits and removes
it.

```sh
make            # list every target
make run        # build and launch a development copy
make test       # unit and AppKit tests (Swift Testing)
make lint       # swift-format, strict
make bench      # benchmarks, in a release build
make snapshots  # draw the panel's states, light and dark, into docs/snapshots/
```

- `Sources/LauncherCore`: the logic: scanning, the in-memory indexes, matching, ranking, FSEvents, the clipboard
  store, the config. It never imports AppKit.
- `Sources/Launcher`: the AppKit app.

More in the docs:
- [`FEATURES.md`](FEATURES.md): the spec.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md): the decision log, threads, icons and measurements.
- [`docs/RELEASING.md`](docs/RELEASING.md): publishing a version, and what people get.
- [`docs/DESIGN.md`](docs/DESIGN.md): the design system's short map, with the full text in
  [`docs/.impeccable/design-full.md`](docs/.impeccable/design-full.md).
- [`docs/PRODUCT.md`](docs/PRODUCT.md): who it's for.
- [`docs/BRIEF-CLIPBOARD.md`](docs/BRIEF-CLIPBOARD.md): the clipboard's design brief.

## License

Copyright © 2026 Edoardo Bertoli. Pith is free software: you can redistribute it and modify it under the terms of the
[GNU General Public License, version 3](LICENSE). Any version you distribute has to stay under the same license, with
its source. [Sparkle](https://github.com/sparkle-project/Sparkle), which Pith uses for updates, has its own MIT
license.
