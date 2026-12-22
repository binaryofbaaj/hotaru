# hotaru 蛍

**Fireflies over a night river, one for each thing waiting for you.**

Each firefly is a loose end: a repo with changes you haven't committed or commits you haven't pushed, or a note you left yourself. They drift over the water, each pulsing to its own slow rhythm like the Genji fireflies of early summer, with their glow mirrored in the river below. The longer something has waited, the larger and brighter its firefly grows.

Commit and push, or tick off a note, and its firefly fades into the dark. When nothing is waiting, the river is quiet.

![six fireflies: three repos and three notes](docs/preview.png)

![a quiet night](docs/quiet.png)

## Install

**macOS 13 or later**, Apple Silicon or Intel:

```sh
curl -fsSL https://raw.githubusercontent.com/binaryofbaaj/hotaru/main/install.sh | sh
hotaru
```

**From source:** `git clone https://github.com/binaryofbaaj/hotaru && cd hotaru && make install`

**Uninstall:** `rm ~/.local/bin/hotaru && rm -rf ~/.config/hotaru ~/Library/Caches/hotaru`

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
```
