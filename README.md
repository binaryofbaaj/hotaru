# hotaru 蛍

**Fireflies over a night river, one for each thing waiting for you.**

Each firefly is a loose end: a repo with changes you haven't committed or commits you haven't pushed, or a note you left yourself. They drift over the water, each pulsing to its own slow rhythm like the Genji fireflies of early summer, with their glow mirrored in the river below. The longer something has waited, the larger and brighter its firefly grows.

Commit and push, or tick off a note, and its firefly fades into the dark. When nothing is waiting, the river is quiet.

![six fireflies: three repos and three notes](docs/preview.png)

![a quiet night](docs/quiet.png)

## Install

**macOS 13 or later**, Apple Silicon or Intel, in Terminal:

```sh
curl -fsSL https://raw.githubusercontent.com/binaryofbaaj/hotaru/main/install.sh | sh
hotaru
```

**Windows 10 or 11**, in PowerShell or Windows Terminal:

```powershell
irm https://raw.githubusercontent.com/binaryofbaaj/hotaru/main/install.ps1 | iex
```

On Windows, git needs to be on your PATH ([Git for Windows](https://git-scm.com/download/win)).

**From source:** `git clone https://github.com/binaryofbaaj/hotaru && cd hotaru && make install` (on Windows, with [Swift](https://www.swift.org/install/windows/) installed: `.\build.ps1`)

**Uninstall:** `rm ~/.local/bin/hotaru && rm -rf ~/.config/hotaru ~/Library/Caches/hotaru` (on Windows: `Remove-Item -Recurse $env:LOCALAPPDATA\Programs\hotaru`)

## Use

```sh
hotaru                          # watch the river: ↑↓ choose, d lets a note go, q quits
hotaru add "water the basil"    # a new firefly
hotaru done 2                   # let note 2 fly off
hotaru list                     # everything waiting, as text
hotaru --line                   # ✦ 5 fireflies (3 repos, 2 notes), for a prompt or status bar
```

### Where it looks for repos

By default hotaru looks up to three folders deep in `~/Projects`, `~/Developer`, `~/code`, `~/src`, `~/dev`, `~/repos`, `~/work`, `~/Desktop` and `~/Documents/GitHub`, whichever exist. To choose your own folders:

```sh
hotaru watch ~/code ~/side-projects
hotaru watch --usual            # back to the defaults
```

It looks again every 30 seconds while open. Each repo gets three seconds to answer. A repo that doesn't (a very large one, or one whose files are still in iCloud) is left alone for a few hours, and `hotaru list` says which.

## Why not notifications

macOS doesn't let other apps read your notifications, and that's how it should be. hotaru keeps to things it can see without asking: your repos, and the notes you give it. Notes are kept in `~/.config/hotaru/settings.json`. Nothing leaves your Mac.

## Build

```sh
make            # .build/hotaru
make install    # ~/.local/bin/hotaru
make dist       # universal release package: dist/hotaru-macos.tar.gz
.\build.ps1 -Package   # Windows release package: dist\hotaru-windows-x64.zip
```
