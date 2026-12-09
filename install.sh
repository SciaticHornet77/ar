#!/bin/sh
# Install the `ar` picker from this repo: link it into ~/.local/bin and point the
# shell's `ar` at it (fish function and/or bash alias). Safe to re-run.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

for tool in python3 fzf nc; do
    command -v "$tool" >/dev/null || { echo "missing: $tool" >&2; exit 1; }
done
fzf --help | grep -q -- '--listen-unsafe' || { echo "fzf is too old (needs --listen-unsafe; 0.75 tested)" >&2; exit 1; }
nc -h 2>&1 | grep -q -- '-U' || { echo "nc cannot use Unix sockets (-U); install the OpenBSD netcat" >&2; exit 1; }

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
