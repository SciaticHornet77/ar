#!/bin/sh
# Install the `ar` picker from this repo: link it into ~/.local/bin and point the
# shell's `ar` at it (fish function and/or bash alias). Offers to install or upgrade fzf
# and Atuin first. Safe to re-run.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

for tool in python3 nc; do
    command -v "$tool" >/dev/null || { echo "missing: $tool" >&2; exit 1; }
done
nc -h 2>&1 | grep -q -- '-U' || { echo "nc cannot use Unix sockets (-U); install the OpenBSD netcat" >&2; exit 1; }

# fzf and Atuin: install or upgrade them if missing or too old, after asking.
version_ok() {  # version_ok "<text containing X.Y>" MAJOR MINOR
    echo "$1" | awk -v M="$2" -v m="$3" 'match($0, /[0-9]+\.[0-9]+/) {
        split(substr($0, RSTART, RLENGTH), v, "."); ok = v[1] > M || (v[1] == M && v[2] >= m) }
        END { exit !ok }'
}
ask() {  # ask "question" -> yes unless answered n; no terminal means no
    [ -t 0 ] || return 1
    printf '%s [Y/n] ' "$1"; read -r a || return 1  # end of input counts as no
    case "$a" in [nN]*) return 1;; esac
}
ensure() {  # ensure TOOL MAJOR MINOR "how to install without Homebrew"
    command -v "$1" >/dev/null && version_ok "$("$1" --version 2>/dev/null)" "$2" "$3" && return 0
    if command -v "$1" >/dev/null; then why="is older than $2.$3"; else why="is not installed"; fi
    if command -v brew >/dev/null && ask "$1 $why. Install it with Homebrew?"; then
        if brew list "$1" >/dev/null 2>&1; then brew upgrade "$1"; else brew install "$1"; fi
    elif [ "$1" = atuin ] && ask "atuin $why. Install it with Atuin's official installer (setup.atuin.sh)?"; then
        curl --proto '=https' --tlsv1.2 -LsSf https://setup.atuin.sh | sh
        PATH="$HOME/.atuin/bin:$PATH"
    fi
    command -v "$1" >/dev/null && version_ok "$("$1" --version 2>/dev/null)" "$2" "$3" ||
        { echo "$1 $why (needs $2.$3+). $4" >&2; exit 1; }
}
ensure fzf 0 75 "Install a recent release: https://github.com/junegunn/fzf/releases"
ensure atuin 18 25 "Install it: https://docs.atuin.sh/guide/installation/"

mkdir -p "$HOME/.local/bin" "$HOME/.config/atuin-ar"
ln -sfn "$here/atuin-ar" "$HOME/.local/bin/atuin-ar"
ln -sfn "$here/atuin-ar" "$HOME/.local/bin/atuin-ai-sessions"  # atuin ai-sessions [sync]
if [ ! -e "$HOME/.config/atuin-ar/devices.json" ]; then
    cp "$here/devices.example.json" "$HOME/.config/atuin-ar/devices.json"
    echo "Name your devices in ~/.config/atuin-ar/devices.json (see README)."
fi

if [ -d "$HOME/.config/fish" ]; then
    mkdir -p "$HOME/.config/fish/functions"
    ln -sfn "$here/ar.fish" "$HOME/.config/fish/functions/ar.fish"
fi
if [ -f "$HOME/.bashrc" ]; then
    line="alias ar='$HOME/.local/bin/atuin-ar'"
    if grep -q '^alias ar=' "$HOME/.bashrc"; then
        cp -p "$HOME/.bashrc" "$HOME/.bashrc.before-ar-picker"
        sed -i.tmp "s#^alias ar=.*#$line#" "$HOME/.bashrc" && rm -f "$HOME/.bashrc.tmp"
    else
        printf '\n%s\n' "$line" >>"$HOME/.bashrc"
    fi
fi
"$HOME/.local/bin/atuin-ar" --print >/dev/null && echo "ar installed; open a new shell and run: ar"
