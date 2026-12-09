#!/bin/sh
# Install the `ar` picker: from a git checkout, `./install.sh` links it into ~/.local/bin;
# installed with `uv tool install`, run `atuin-ar --setup`. Then it sets up `ar` for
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

# The program: in a git checkout, linked into ~/.local/bin; installed as a package (uv tool install),
# uv has put the commands on PATH already and `atuin-ar --setup` says where (AR_BIN).
mkdir -p "$HOME/.config/atuin-ar"
if [ -e "$here/atuin-ar" ]; then
    mkdir -p "$HOME/.local/bin"
    ln -sfn "$here/atuin-ar" "$HOME/.local/bin/atuin-ar"
    ln -sfn "$here/atuin-ar" "$HOME/.local/bin/atuin-ai-sessions"  # atuin ai-sessions [sync]
    bin="$HOME/.local/bin/atuin-ar"
else
    bin="${AR_BIN:?run this through: atuin-ar --setup}"
fi
if [ ! -e "$HOME/.config/atuin-ar/devices.json" ]; then
    cp "$here/devices.example.json" "$HOME/.config/atuin-ar/devices.json"
    echo "Name your devices in ~/.config/atuin-ar/devices.json (see README)."
fi

# agent-config (optional): keep agent configs and skills the same on every device, through Atuin.
if [ -e "$here/agent-config" ]; then
    ln -sfn "$here/agent-config" "$HOME/.local/bin/agent-config"
    ln -sfn "$here/agent-config" "$HOME/.local/bin/atuin-agent-config"  # atuin agent-config …
    acbin="$HOME/.local/bin/agent-config"
else
    acbin="$(dirname "$bin")/agent-config"  # installed beside atuin-ar by the package
fi
ask_no() {  # ask "question" -> no unless answered y
    [ -t 0 ] || return 1
    printf '%s [y/N] ' "$1"; read -r a || return 1
    case "$a" in [yY]*) return 0;; esac; return 1
}
acdir="$HOME/.config/agent-config"
if [ ! -s "$acdir/machine" ] && [ -x "$acbin" ] && [ -t 0 ]; then
    echo "agent-config can keep your agents' configs and skills (Claude Code, Codex, Pi) the same on"
    echo "every device, through Atuin's encrypted sync, every 15 minutes. On a device's first sync, what"
    echo "is already in sync wins (this device's files are backed up first)."
    if ask_no "Sync agent configs and skills on this device?"; then
        name=$(hostname -s 2>/dev/null | tr 'A-Z' 'a-z'); name=${name:-device}
        printf 'Name for this device [%s]: ' "$name"; read -r n || n=""; name=${n:-$name}
        mkdir -p "$acdir" "$HOME/.local/state/agent-config"
        echo "$name" > "$acdir/machine"
    fi
fi
if [ -s "$acdir/machine" ] && [ -x "$acbin" ]; then  # (re)write the 15-minute timer for this install
    P="$(dirname "$acbin"):$(dirname "$(command -v atuin)"):$(dirname "$(command -v fzf)"):/usr/local/bin:/usr/bin:/bin"
    LOG="$HOME/.local/state/agent-config/sync.log"; mkdir -p "$(dirname "$LOG")"
    if [ "$(uname -s)" = Darwin ]; then
        PL="$HOME/Library/LaunchAgents/local.agent-config.plist"; mkdir -p "$(dirname "$PL")"
        cat > "$PL" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>local.agent-config</string>
  <key>ProgramArguments</key><array><string>$acbin</string><string>sync</string></array>
  <key>EnvironmentVariables</key><dict><key>PATH</key><string>$P</string></dict>
  <key>StartInterval</key><integer>900</integer>
  <key>RunAtLoad</key><true/>
  <key>StandardOutPath</key><string>$LOG</string>
  <key>StandardErrorPath</key><string>$LOG</string>
</dict></plist>
EOF
        launchctl bootout "gui/$(id -u)/local.agent-config" 2>/dev/null || true
        launchctl bootstrap "gui/$(id -u)" "$PL"
    elif command -v systemctl >/dev/null; then
        U="$HOME/.config/systemd/user"; mkdir -p "$U"
        printf '[Unit]\nDescription=Sync agent configs and skills through Atuin\n\n[Service]\nType=oneshot\nEnvironment=PATH=%s\nExecStart=%s sync\nStandardOutput=append:%s\nStandardError=append:%s\n' \
            "$P" "$acbin" "$LOG" "$LOG" > "$U/agent-config.service"
        printf '[Unit]\nDescription=Sync agent configs every 15 minutes\n\n[Timer]\nOnBootSec=2min\nOnUnitActiveSec=15min\nPersistent=true\n\n[Install]\nWantedBy=timers.target\n' \
            > "$U/agent-config.timer"
        systemctl --user daemon-reload && systemctl --user enable --now agent-config.timer
    else
        echo "Note: no launchd or systemd here; run 'agent-config sync' yourself (or from cron) to sync configs."
    fi
    echo "agent-config syncs every 15 minutes as '$(cat "$acdir/machine")'. Browse it in ar > Configs & skills."
fi

# The `ar` command: a fish function, and an alias for bash and zsh. Not a program named `ar`:
# that name belongs to the system's archive tool, which compilers and make call.
if [ -d "$HOME/.config/fish" ]; then
    mkdir -p "$HOME/.config/fish/functions"
    fn="$HOME/.config/fish/functions/ar.fish"
    if [ -e "$here/ar.fish" ]; then
        ln -sfn "$here/ar.fish" "$fn"
    else
        rm -f "$fn"  # it may be a link into an old checkout: replace it, don't write through it
        printf "function ar --description 'Pick and resume an Atuin thread'\n    '%s' \$argv\nend\n" "$bin" >"$fn"
    fi
fi
line="alias ar='$bin'"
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
    *":$(dirname "$bin"):"*) ;;
    *) echo "Note: add $(dirname "$bin") to your PATH for 'atuin ar' (the ar command works without it).";;
esac

if out=$("$bin" --print 2>&1 >/dev/null); then
    echo "ar installed; open a new shell and run: ar"
else
    echo "ar is installed, but it can't list your sessions yet:"
    echo "$out" | sed 's/^/  /'
fi
