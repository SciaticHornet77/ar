#!/bin/sh
# Install the `ar` picker from this repo: link it into ~/.local/bin and set up `ar` for
# fish, bash and zsh. On macOS and Linux it offers to install anything missing (Python,
# netcat, fzf, Atuin), asking first. On Windows, run it inside WSL. Safe to re-run.
set -eu
here=$(cd "$(dirname "$0")" && pwd)

case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*)
        echo "On Windows, ar runs inside WSL (Linux). In PowerShell: wsl --install" >&2
        echo "then open Ubuntu, clone this repo there and run ./install.sh again." >&2
        exit 1;;
esac

ask() {  # ask "question" -> yes unless answered n; no terminal or end of input means no
    [ -t 0 ] || return 1
    printf '%s [Y/n] ' "$1"; read -r a || return 1
    case "$a" in [nN]*) return 1;; esac
}

# Python and netcat: from the system's package manager on Linux (they come with macOS).
pm=""; ncpkg=""; pypkg=python3
if [ "$(uname -s)" = Linux ]; then
    if command -v apt-get >/dev/null; then pm="sudo apt-get install -y"; ncpkg=netcat-openbsd
    elif command -v dnf >/dev/null; then pm="sudo dnf install -y"; ncpkg=nmap-ncat
    elif command -v pacman >/dev/null; then pm="sudo pacman -S --needed --noconfirm"; ncpkg=openbsd-netcat; pypkg=python
    elif command -v zypper >/dev/null; then pm="sudo zypper install -y"; ncpkg=netcat-openbsd
    elif command -v apk >/dev/null; then pm="sudo apk add"; ncpkg=netcat-openbsd
    fi
fi
need_pkg() {  # need_pkg "check command" PACKAGE "what is wrong"
    sh -c "$1" >/dev/null 2>&1 && return 0
    if [ -n "$pm" ] && ask "$3. Install it with: $pm $2 ?"; then $pm "$2"; fi
    sh -c "$1" >/dev/null 2>&1 || { echo "$3. Install ${2:-it}, then re-run." >&2; exit 1; }
}
need_pkg "command -v python3" "$pypkg" "Python 3 is not installed"
need_pkg "nc -h 2>&1 | grep -q -- -U" "$ncpkg" "netcat with Unix socket support (nc -U) is missing"

# fzf and Atuin: install or upgrade them if missing or too old, after asking.
version_ok() {  # version_ok "<text containing X.Y>" MAJOR MINOR
    echo "$1" | awk -v M="$2" -v m="$3" 'match($0, /[0-9]+\.[0-9]+/) {
        split(substr($0, RSTART, RLENGTH), v, "."); ok = v[1] > M || (v[1] == M && v[2] >= m) }
        END { exit !ok }'
}
fzf_release() {  # the latest fzf binary from GitHub, for this OS and CPU (distro fzf is often too old)
    case "$(uname -s)" in Linux) os=linux;; Darwin) os=darwin;; *) return 1;; esac
    case "$(uname -m)" in x86_64|amd64) cpu=amd64;; aarch64|arm64) cpu=arm64;; armv7l) cpu=armv7;; *) return 1;; esac
    v=$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/junegunn/fzf/releases/latest); v=${v##*/v}
    mkdir -p "$HOME/.local/bin"
    curl -fsSL "https://github.com/junegunn/fzf/releases/download/v$v/fzf-$v-${os}_$cpu.tar.gz" |
        tar -xzf - -C "$HOME/.local/bin" fzf
    PATH="$HOME/.local/bin:$PATH"
}
ensure() {  # ensure TOOL MAJOR MINOR "how to install it by hand"
    command -v "$1" >/dev/null && version_ok "$("$1" --version 2>/dev/null)" "$2" "$3" && return 0
    if command -v "$1" >/dev/null; then why="is older than $2.$3"; else why="is not installed"; fi
    if command -v brew >/dev/null && ask "$1 $why. Install it with Homebrew?"; then
        if brew list "$1" >/dev/null 2>&1; then brew upgrade "$1"; else brew install "$1"; fi
    elif [ "$1" = atuin ] && ask "atuin $why. Install it with Atuin's official installer (setup.atuin.sh)?"; then
        curl --proto '=https' --tlsv1.2 -LsSf https://setup.atuin.sh | sh
        PATH="$HOME/.atuin/bin:$PATH"
    elif [ "$1" = fzf ] && ask "fzf $why. Download the official release into ~/.local/bin?"; then
        fzf_release
    fi
    command -v "$1" >/dev/null && version_ok "$("$1" --version 2>/dev/null)" "$2" "$3" ||
        { echo "$1 $why (needs $2.$3+). $4" >&2; exit 1; }
}
ensure fzf 0 75 "Install a recent release: https://github.com/junegunn/fzf/releases"
ensure atuin 18 25 "Install it: https://docs.atuin.sh/guide/installation/"

# Atuin's own setup. ar lists sessions (threads), which need thread capture on and Atuin's daemon running.
atuin_ready() {  # sets $err to what Atuin said
    err=$(atuin threads list --style json 2>&1 >/dev/null) && ! echo "$err" | grep -qi 'capture is off'
}
if atuin_ready; then
    echo "Atuin is ready for ar. (Change Atuin's settings any time with: atuin setup)"
else
    echo "$err" | sed 's/^/  atuin: /'
    echo "Atuin needs setting up before ar can list your sessions:"
    echo "  1) Atuin's full setup (atuin setup): what to capture, your agents, search keys and sync."
    echo "     Best on a new install."
    echo "  2) Only what ar needs: session capture and the daemon (atuin setup --only --threads --daemon)."
    echo "  3) Skip for now."
    pick=3
    if [ -t 0 ]; then printf 'Choose 1, 2 or 3 [1]: '; read -r pick || pick=3; fi
    case "${pick:-1}" in
        1) atuin setup || true;;
        2) atuin setup --only --threads --daemon || true;;
        *) pick=3;;
    esac
    if [ "$pick" != 3 ] && ! atuin_ready; then  # e.g. capture was turned off in the full setup
        echo "$err" | sed 's/^/  atuin: /'
        if ask "ar needs session capture and Atuin's daemon. Turn them on (atuin setup --only --threads --daemon)?"; then
            atuin setup --only --threads --daemon || true
        fi
    fi
fi

mkdir -p "$HOME/.local/bin" "$HOME/.config/atuin-ar"
ln -sfn "$here/atuin-ar" "$HOME/.local/bin/atuin-ar"
ln -sfn "$here/atuin-ar" "$HOME/.local/bin/atuin-ai-sessions"  # atuin ai-sessions [sync]
if [ ! -e "$HOME/.config/atuin-ar/devices.json" ]; then
    cp "$here/devices.example.json" "$HOME/.config/atuin-ar/devices.json"
    echo "Name your devices in ~/.config/atuin-ar/devices.json (see README)."
fi

# The `ar` command: a fish function, and an alias for bash and zsh.
if [ -d "$HOME/.config/fish" ]; then
    mkdir -p "$HOME/.config/fish/functions"
    ln -sfn "$here/ar.fish" "$HOME/.config/fish/functions/ar.fish"
fi
line="alias ar='$HOME/.local/bin/atuin-ar'"
for rc in .bashrc .zshrc; do
    f="$HOME/$rc"
    if [ ! -f "$f" ]; then  # create .zshrc only when zsh is the login shell
        [ "$rc" = .zshrc ] && [ "${SHELL##*/}" = zsh ] || continue
    fi
    if grep -q '^alias ar=' "$f" 2>/dev/null; then
        grep -qxF "$line" "$f" && continue
        cp -p "$f" "$f.before-ar-picker"
        sed -i.tmp "s#^alias ar=.*#$line#" "$f" && rm -f "$f.tmp"
    else
        printf '\n%s\n' "$line" >>"$f"
    fi
done
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) echo "Note: add ~/.local/bin to your PATH for 'atuin ar' (the ar command works without it).";;
esac

if out=$("$HOME/.local/bin/atuin-ar" --print 2>&1 >/dev/null); then
    echo "ar installed; open a new shell and run: ar"
else
    echo "ar is installed, but it can't list your sessions yet:"
    echo "$out" | sed 's/^/  /'
fi
