#!/bin/sh
# Package the script for MPC OS 3.11 and later: readable source, no checksum.
#
#   script/package-311.sh <version> [outdir]      e.g. script/package-311.sh 1.5.0 dist
#
# MPC OS 3.11 runs a script without a valid checksum when the UNVERIFIED CONTROLLER SCRIPTS
# enhancement is on, so this release needs no signing, no MPC binary and no minifier: it ships
# script/LaunchControlXL3.lua as it is in the repository, and the .ini without its checksum line.
# (The signed, minified build for MPC OS 3.10 is script/build.sh and tools/make-release.sh; it is unchanged.)
#
# Output: <outdir>/mpc-launchcontrolxl-mk3-<version>-mpc311.zip with one folder, mpc-launchcontrolxl-mk3/,
# holding the .ini, the .lua, README.md, INSTALL.md and MANUAL.md; and its sha256 on stdout.
# The zip is reproducible (fixed times and order): the same files give the same sha256.
set -eu
cd "$(dirname "$0")/.."
VERSION=${1:?usage: script/package-311.sh <version> [outdir]}
OUT=${2:-dist}
case $VERSION in *[!0-9.]*|"") echo "package-311.sh: version must look like 1.5.0" >&2; exit 1;; esac
NAME=mpc-launchcontrolxl-mk3
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/$NAME" "$OUT"
grep -v '^checksum=' script/LaunchControlXL3.ini.in > "$STAGE/$NAME/LaunchControlXL3.ini"
cp script/LaunchControlXL3.lua "$STAGE/$NAME/"
cp README.md "$STAGE/$NAME/README.md"
cp docs/INSTALL.md "$STAGE/$NAME/INSTALL.md"
cp docs/MANUAL.md "$STAGE/$NAME/MANUAL.md"
# the .ini must start with [info], name this .lua, and carry no checksum
head -n 1 "$STAGE/$NAME/LaunchControlXL3.ini" | grep -q '^\[info\]' || { echo "package-311.sh: the .ini must start with [info]" >&2; exit 1; }
grep -q '^script=LaunchControlXL3.lua$' "$STAGE/$NAME/LaunchControlXL3.ini" || { echo "package-311.sh: the .ini does not name LaunchControlXL3.lua" >&2; exit 1; }
! grep -qi '^checksum' "$STAGE/$NAME/LaunchControlXL3.ini" || { echo "package-311.sh: a checksum line is left in the .ini" >&2; exit 1; }
if command -v luac5.4 >/dev/null 2>&1; then luac5.4 -p "$STAGE/$NAME/LaunchControlXL3.lua"; fi
ZIP="$OUT/$NAME-$VERSION-mpc311.zip"
rm -f "$ZIP"
python3 - "$STAGE" "$NAME" "$ZIP" <<'PY'
import os, sys, zipfile
stage, name, zip_path = sys.argv[1:4]
with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
    for f in sorted(os.listdir(os.path.join(stage, name))):
        zi = zipfile.ZipInfo("%s/%s" % (name, f), (2026, 1, 1, 0, 0, 0))
        zi.external_attr = 0o644 << 16
        zi.compress_type = zipfile.ZIP_DEFLATED
        z.writestr(zi, open(os.path.join(stage, name, f), "rb").read())
PY
sha256sum "$ZIP" | sed 's/ .*//'
echo "wrote $ZIP" >&2
