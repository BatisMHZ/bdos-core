#!/bin/bash
#
# make_package.sh - build dist/BDOS_v<version>.zip, a copy of BDOS that needs
# neither GitHub nor a network. Only the files listed here go in.
#
set -euo pipefail
LC_ALL=C
export LC_ALL
cd "$(dirname "$0")"
FILES="bdos.sh README.md CHANGELOG.md ROADMAP.md BDOS_PROJECTS.example.txt Brewfile.example
test_bdos.sh test_large.sh docs/NEW_MAC.md docs/DAILY_USE.md docs/terminal.svg"
VERSION="$(./bdos.sh --version)"
NAME="BDOS_v$VERSION"
COMMIT="$(git rev-parse HEAD 2>/dev/null || echo unknown)"
if [ -n "$(git status --porcelain 2>/dev/null || true)" ]; then COMMIT="$COMMIT, with changes that are not committed"; fi
BOX="$(mktemp -d "${TMPDIR:-/tmp}/bdos_package.XXXXXX")"
trap 'rm -rf "$BOX"' EXIT
mkdir -p "$BOX/$NAME/docs" dist
for f in $FILES; do cp "$f" "$BOX/$NAME/$f"; done
cat > "$BOX/$NAME/START_HERE.md" <<TEXT
# BDOS $VERSION

Built from commit $COMMIT.

1. Open Terminal and go into this folder: type \`cd \` and drag the folder into the window.
2. Check that nothing is damaged: \`shasum -a 256 -c SHA256SUMS\`. Every line has to end in OK.
3. Follow \`docs/NEW_MAC.md\`.

If macOS says "permission denied": \`chmod +x bdos.sh\`. If it says the file is from the internet: \`xattr -d com.apple.quarantine bdos.sh\`, but only after step 2.

The checksums show damage from copying. They do not prove who made the package; for that, compare with the release on https://github.com/BatisMHZ/bdos-core.
TEXT
chmod 755 "$BOX/$NAME"/*.sh
(
  cd "$BOX/$NAME"
  if command -v shasum > /dev/null 2>&1; then sum=(shasum -a 256); else sum=(sha256sum); fi
  find . -type f ! -name SHA256SUMS | sed 's|^\./||' | sort | tr '\n' '\0' | xargs -0 "${sum[@]}" > SHA256SUMS
)
# The same commit gives the same zip: fixed order, and the commit's own date.
STAMP="$(TZ=UTC0 git log -1 --date=format-local:%Y%m%d%H%M.%S --format=%cd 2>/dev/null || echo 202601010000.00)"
export TZ=UTC0
find "$BOX/$NAME" -exec touch -t "$STAMP" {} +
rm -f "dist/$NAME.zip" "dist/$NAME.zip.sha256"
(cd "$BOX" && find "$NAME" -type f | sort | zip -q -X "$NAME.zip" -@)
mv "$BOX/$NAME.zip" "dist/$NAME.zip"
if command -v shasum > /dev/null 2>&1; then sum=(shasum -a 256); else sum=(sha256sum); fi
(cd dist && "${sum[@]}" "$NAME.zip" > "$NAME.zip.sha256")
cat "dist/$NAME.zip.sha256"
