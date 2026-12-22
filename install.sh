#!/bin/sh
# hotaru installer. Usage:
#   curl -fsSL https://raw.githubusercontent.com/binaryofbaaj/hotaru/main/install.sh | sh
# Options (environment): PREFIX=~/.local (install location), HOTARU_FROM_SOURCE=1 (build instead of download).
set -eu

REPO="${HOTARU_REPO:-binaryofbaaj/hotaru}"
PREFIX="${PREFIX:-$HOME/.local}"

say() { printf '\033[38;5;218mhotaru\033[0m %s\n' "$1"; }
fail() { printf '\033[1;31mhotaru\033[0m %s\n' "$1" >&2; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "This installer is for macOS. On Windows, see install.ps1 in the README."
major=$(sw_vers -productVersion | cut -d. -f1)
[ "$major" -ge 13 ] || fail "hotaru needs macOS 13 Ventura or later (this Mac runs $(sw_vers -productVersion))."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [ "${HOTARU_FROM_SOURCE:-0}" != "1" ] &&
   curl -fsSL "https://github.com/$REPO/releases/latest/download/hotaru-macos.tar.gz" -o "$tmp/hotaru.tar.gz" 2>/dev/null; then
    tar -xzf "$tmp/hotaru.tar.gz" -C "$tmp"
    say "Downloaded the latest release."
else
    if ! xcrun --find swiftc >/dev/null 2>&1; then
        xcode-select --install 2>/dev/null || true
        fail "Building needs Apple's Command Line Tools. Finish their install, then run this again."
    fi
    say "Building from source..."
    curl -fsSL "https://github.com/$REPO/archive/refs/heads/main.tar.gz" | tar -xz -C "$tmp"
    src=$(find "$tmp" -maxdepth 1 -type d -name 'hotaru*' | head -n 1)
    (cd "$src" && make -s .build/hotaru) || fail "Build failed."
    mkdir -p "$tmp/hotaru/bin" && cp "$src/.build/hotaru" "$tmp/hotaru/bin/"
fi

[ -x "$tmp/hotaru/bin/hotaru" ] || fail "The download didn't contain hotaru."
mkdir -p "$PREFIX/bin"
cp "$tmp/hotaru/bin/hotaru" "$PREFIX/bin/hotaru"
xattr -d com.apple.quarantine "$PREFIX/bin/hotaru" 2>/dev/null || true
"$PREFIX/bin/hotaru" --help >/dev/null || fail "Installed, but hotaru didn't start. Try HOTARU_FROM_SOURCE=1."

case ":$PATH:" in
    *":$PREFIX/bin:"*) ;;
    *)
        rc="$HOME/.zshrc"
        [ "${SHELL##*/}" = "bash" ] && rc="$HOME/.bash_profile"
        line="export PATH=\"$PREFIX/bin:\$PATH\""
        if ! grep -qsF "$line" "$rc"; then
            printf '\n# Added by the hotaru installer\n%s\n' "$line" >> "$rc"
            say "Added $PREFIX/bin to your PATH in $rc. Open a new terminal tab to use it."
        fi
        ;;
esac

say "Installed. Run:  hotaru"
say "Leave a note for later:  hotaru add \"water the basil\""
say "Uninstall:  rm \"$PREFIX/bin/hotaru\" && rm -rf ~/.config/hotaru ~/Library/Caches/hotaru"
