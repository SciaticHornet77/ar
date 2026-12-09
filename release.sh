#!/bin/sh
# Build a release's files:  ./release.sh TAG OUTDIR
#   OUTDIR/ar.tar.gz          the program (atuin-ar, agent-config, their setup), in a folder `ar/`
#   OUTDIR/ar.tar.gz.sha256   its checksum, which the installer checks
#   OUTDIR/install.sh         the one-line installer (get.sh), set to this release
# Run by .github/workflows/release.yml; also fine to run locally to try a build.
set -eu
[ $# -eq 2 ] || { echo "usage: $0 TAG OUTDIR" >&2; exit 2; }
tag=$1; out=$2
here=$(cd "$(dirname "$0")" && pwd)
rm -rf "$out"; mkdir -p "$out/stage/ar"
for f in atuin-ar agent-config install.sh ar.fish devices.example.json LICENSE NOTICE README.md; do
    cp -p "$here/$f" "$out/stage/ar/"
done
echo "$tag" >"$out/stage/ar/VERSION"
COPYFILE_DISABLE=1 tar -czf "$out/ar.tar.gz" -C "$out/stage" ar  # COPYFILE_DISABLE: no macOS metadata files
(cd "$out" && { sha256sum ar.tar.gz 2>/dev/null || shasum -a 256 ar.tar.gz; } >ar.tar.gz.sha256)
sed "s/__VERSION__/$tag/" "$here/get.sh" >"$out/install.sh"
rm -rf "$out/stage"
ls -l "$out"
