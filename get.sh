#!/bin/sh
set -eu
repo=SciaticHornet77/ar
version="${AR_VERSION:-__VERSION__}"
base="${AR_BASE_URL:-https://github.com/$repo/releases/download/$version}"
dest="${AR_HOME:-$HOME/.local/share/atuin-ar}"

case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*)
        echo "On Windows, ar runs inside WSL (Linux). In PowerShell: wsl --install" >&2
        echo "then open Ubuntu and run this installer there." >&2
        exit 1;;
esac
fetch() {
    if command -v curl >/dev/null; then curl -fsSL "$1"
    elif command -v wget >/dev/null; then wget -qO- "$1"
    else echo "ar: the installer needs curl or wget" >&2; exit 1
    fi
}
sha256() {
    if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
}

tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
echo "Downloading ar $version..."
fetch "$base/ar.tar.gz" >"$tmp/ar.tar.gz"
want=$(fetch "$base/ar.tar.gz.sha256" | cut -d' ' -f1)
[ -n "$want" ] && [ "$(sha256 "$tmp/ar.tar.gz")" = "$want" ] ||
    { echo "ar: the download doesn't match its checksum; nothing was installed" >&2; exit 1; }
mkdir "$tmp/new" && tar -xzf "$tmp/ar.tar.gz" -C "$tmp/new"
[ -f "$tmp/new/ar/atuin-ar" ] || { echo "ar: the download has no ar in it; nothing was installed" >&2; exit 1; }

mkdir -p "$(dirname "$dest")"
rm -rf "$dest.old"
if [ -e "$dest" ]; then mv "$dest" "$dest.old"; fi
mv "$tmp/new/ar" "$dest"
rm -rf "$dest.old"
echo "ar $version is in $dest"

# The setup asks questions: answers come from the terminal, not from this script's pipe.
if [ -n "${AR_NO_SETUP:-}" ]; then
    exit 0
elif (: </dev/tty) 2>/dev/null; then
    sh "$dest/install.sh" </dev/tty
else
    sh "$dest/install.sh" </dev/null
fi
