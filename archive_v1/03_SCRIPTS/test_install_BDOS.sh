#!/bin/bash
#
# test_install_BDOS.sh
#
# Sandbox test suite for the BDOS installer. Everything runs inside a
# throwaway temp folder with HOME pointed at it; your real BDOS, DDOS and
# home folder are never touched.
#
#   ./test_install_BDOS.sh
#
set -u
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
INSTALLER="$HERE/install_BDOS_v1.6.0.sh"
TEMPLATE="$HERE/../02_SYSTEM_TEMPLATES/AGENTS.md"

SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/bdos_test.XXXXXX")"
case "$SANDBOX" in
  */bdos_test.*) ;;
  *) echo "Could not create a sandbox folder."; exit 1 ;;
esac
trap 'rm -rf "$SANDBOX"' EXIT

export HOME="$SANDBOX/home"
mkdir -p "$HOME"
WORK="$SANDBOX/work"
mkdir -p "$WORK"
cp "$INSTALLER" "$WORK/"
cp "$HERE/BDOS_PROJECTS.txt" "$WORK/"
RUN="$WORK/$(basename "$INSTALLER")"
LIST="$WORK/BDOS_PROJECTS.txt"

PASS=0
FAIL=0
ok()   { PASS=$((PASS + 1)); echo "  ok    $1"; }
bad()  { FAIL=$((FAIL + 1)); echo "  FAIL  $1"; }
check() { # check <description> <command...>
  local d="$1"; shift
  if "$@" > /dev/null 2>&1; then ok "$d"; else bad "$d"; fi
}
expect_exit() { # expect_exit <code> <description> <command...>
  local want="$1" d="$2" got; shift 2
  "$@" > "$SANDBOX/out.txt" 2>&1
  got=$?
  if [ "$got" -eq "$want" ]; then ok "$d"; else bad "$d (exit $got, wanted $want)"; fi
}
snapshot() { (cd "$1" && find . | sort); }

echo "BDOS installer tests (sandbox: $SANDBOX)"

echo "1. Fresh Mac: no arguments installs to ~/BDOS"
expect_exit 0 "plain run succeeds" "$RUN"
B="$HOME/BDOS"
for z in 000_SYSTEM 001_PERSONAL 100_BUSINESS 200_PROJECTS 300_CONTENT 400_ASSETS 500_AGENTS 600_FINANCE 700_REFERENCE 750_VAULT 800_INBOX 900_ARCHIVE; do
  check "zone $z" test -d "$B/$z"
done
check "12 zones, nothing else at the root" test "$(find "$B" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')" -eq 12
check "94 folders in total (92 standard + 2 projects)" test "$(find "$B" -mindepth 1 -type d | wc -l | tr -d ' ')" -eq 94
check "content pipeline stages" test -d "$B/300_CONTENT/02_CONTENT_PIPELINE/PERFORMANCE"
check "current tax year" test -d "$B/600_FINANCE/05_TAX_YEAR/$(date +%Y)"
check "project 201_FINLYFLOW" test -d "$B/200_PROJECTS/201_FINLYFLOW"
check "project 205_BDOS_FMS" test -d "$B/200_PROJECTS/205_BDOS_FMS"
check "projects are bare (no subfolders)" test -z "$(ls -A "$B/200_PROJECTS/201_FINLYFLOW")"
check "root README" test -s "$B/README.md"
check "root AGENTS.md" test -s "$B/AGENTS.md"
check "agent rules copy" test -s "$B/500_AGENTS/00_AGENT_RULES/AGENTS.md"
check "naming rules" test -s "$B/000_SYSTEM/03_NAMING_RULES/NAMING_RULES.md"
check "canonical structure doc" test -s "$B/000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md"
check "install log" test -n "$(ls "$B/000_SYSTEM/09_CHANGELOG"/install_log_* 2>/dev/null)"
if [ -f "$TEMPLATE" ]; then
  check "AGENTS.md matches the project template" cmp -s "$TEMPLATE" "$B/AGENTS.md"
fi
expect_exit 0 "verify passes on a fresh install" "$RUN" --verify
check "verify reports a clean tree" grep -q "complete and clean" "$SANDBOX/out.txt"

echo "2. Re-running changes nothing"
echo "my notes" > "$B/800_INBOX/01_TO_SORT/canary.txt"
echo "hand edit" >> "$B/000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md"
echo "hand edit" >> "$B/AGENTS.md"
cksum "$B/800_INBOX/01_TO_SORT/canary.txt" "$B/000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md" "$B/AGENTS.md" "$B/README.md" > "$SANDBOX/sums1"
find "$B" -type d | sort > "$SANDBOX/dirs1"
expect_exit 0 "second run succeeds" "$RUN"
check "second run creates no folders" grep -q "Created 0 folder" "$SANDBOX/out.txt"
cksum "$B/800_INBOX/01_TO_SORT/canary.txt" "$B/000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md" "$B/AGENTS.md" "$B/README.md" > "$SANDBOX/sums2"
find "$B" -type d | sort > "$SANDBOX/dirs2"
check "user file and hand-edited docs untouched" cmp -s "$SANDBOX/sums1" "$SANDBOX/sums2"
check "folder set identical" cmp -s "$SANDBOX/dirs1" "$SANDBOX/dirs2"
"$RUN" > /dev/null 2>&1 & "$RUN" > /dev/null 2>&1 & wait
check "same-second runs keep separate logs" test "$(find "$B/000_SYSTEM/09_CHANGELOG" -name 'install_log_*' | wc -l | tr -d ' ')" -ge 4

echo "3. Dry run creates nothing"
D="$SANDBOX/dry"
expect_exit 0 "dry run succeeds" "$RUN" --target "$D" --dry-run
check "target not created" test ! -e "$D"
mkdir "$D"
expect_exit 0 "dry run on an empty folder" "$RUN" --target "$D" --dry-run
check "folder still empty" test -z "$(ls -A "$D")"
cp "$LIST" "$SANDBOX/list_before"
expect_exit 0 "dry-run new project" "$RUN" --new-project "Ghost" --dry-run
check "no folder from dry-run project" test ! -e "$B/200_PROJECTS/206_GHOST"
check "project list unchanged by dry run" cmp -s "$LIST" "$SANDBOX/list_before"

echo "4. Verify finds problems"
mv "$B/400_ASSETS/05_FONTS" "$SANDBOX/removed_fonts"
expect_exit 3 "missing folder -> exit 3" "$RUN" --verify
check "names the missing folder" grep -q "MISSING.*400_ASSETS/05_FONTS" "$SANDBOX/out.txt"
snapshot "$B" > "$SANDBOX/snap1"
"$RUN" --verify > /dev/null 2>&1
snapshot "$B" > "$SANDBOX/snap2"
check "verify itself creates nothing" cmp -s "$SANDBOX/snap1" "$SANDBOX/snap2"
expect_exit 0 "re-run repairs the gap" "$RUN"
check "folder is back" test -d "$B/400_ASSETS/05_FONTS"
mkdir "$B/Arrange later" "$B/100_BUSINESS/misc"
expect_exit 0 "stray folders are warnings by default" "$RUN" --verify
check "root stray reported" grep -q "STRAY.*Arrange later" "$SANDBOX/out.txt"
check "zone stray reported" grep -q "STRAY.*100_BUSINESS/misc" "$SANDBOX/out.txt"
expect_exit 4 "--strict turns strays into exit 4" "$RUN" --verify --strict
check "strays are never removed" test -d "$B/Arrange later"
rmdir "$B/Arrange later" "$B/100_BUSINESS/misc"
mkdir "$B/600_FINANCE/05_TAX_YEAR/2019"
expect_exit 0 "older tax years are fine" "$RUN" --verify --strict
rmdir "$B/600_FINANCE/05_TAX_YEAR/2019"
expect_exit 1 "verify on a missing target fails" "$RUN" --target "$SANDBOX/nope" --verify

echo "5. Projects"
expect_exit 0 "new project" "$RUN" --new-project "The Hair Code"
check "numbered after the highest (206)" test -d "$B/200_PROJECTS/206_THE_HAIR_CODE"
check "bare by default" test -z "$(ls -A "$B/200_PROJECTS/206_THE_HAIR_CODE")"
check "added to the project list" grep -qx "206_THE_HAIR_CODE" "$LIST"
expect_exit 1 "duplicate name refused" "$RUN" --new-project "the hair code"
expect_exit 0 "explicit number + scaffold" "$RUN" --new-project "210_sotto" --scaffold
check "explicit number used" test -d "$B/200_PROJECTS/210_SOTTO/00_PROJECT_CONTROL"
check "scaffold has 10 subfolders" test "$(find "$B/200_PROJECTS/210_SOTTO" -mindepth 1 -maxdepth 1 -type d | wc -l | tr -d ' ')" -eq 10
expect_exit 1 "taken number refused" "$RUN" --new-project "210_OTHER"
expect_exit 2 "empty name refused" "$RUN" --new-project "!!!"
expect_exit 0 "next number skips to 211" "$RUN" --new-project "After Sotto"
check "211 created" test -d "$B/200_PROJECTS/211_AFTER_SOTTO"
check "list has no duplicate lines" test -z "$(grep -v '^#' "$LIST" | grep -v '^$' | sort | uniq -d)"
N="$SANDBOX/newmac"
expect_exit 0 "new Mac gets every listed project" "$RUN" --target "$N"
for p in 201_FINLYFLOW 205_BDOS_FMS 206_THE_HAIR_CODE 210_SOTTO 211_AFTER_SOTTO; do
  check "  $p" test -d "$N/200_PROJECTS/$p"
done
expect_exit 0 "verify the new Mac" "$RUN" --target "$N" --verify --strict
M="$SANDBOX/mixed"
mkdir -p "$M/200_PROJECTS/201_Finlyflow" "$M/000_SYSTEM"
expect_exit 0 "install over an existing mixed-case project" "$RUN" --target "$M"
check "existing 201_Finlyflow kept, no twin created" test "$(find "$M/200_PROJECTS" -mindepth 1 -maxdepth 1 -name '201_*' | wc -l | tr -d ' ')" -eq 1
expect_exit 0 "verify flags the mixed-case name" "$RUN" --target "$M" --verify
check "naming hint shown" grep -q "NAMING.*201_Finlyflow" "$SANDBOX/out.txt"
mkdir "$M/200_PROJECTS/207_HANDMADE"
expect_exit 0 "save-projects" "$RUN" --target "$M" --save-projects
check "hand-made project captured" grep -qx "207_HANDMADE" "$LIST"
printf 'not a project\n202_OK\n' > "$SANDBOX/custom.txt"
expect_exit 0 "custom list with a bad line" "$RUN" --target "$SANDBOX/custom" --projects-file "$SANDBOX/custom.txt"
check "good line created" test -d "$SANDBOX/custom/200_PROJECTS/202_OK"
check "bad line skipped" test "$(find "$SANDBOX/custom/200_PROJECTS" -mindepth 1 -maxdepth 1 | wc -l | tr -d ' ')" -eq 1
expect_exit 0 "--no-projects --no-docs" "$RUN" --target "$SANDBOX/bare" --no-projects --no-docs
check "no projects" test -z "$(ls -A "$SANDBOX/bare/200_PROJECTS")"
check "no files at all" test -z "$(find "$SANDBOX/bare" -type f)"
expect_exit 1 "new project needs an installed BDOS" "$RUN" --target "$SANDBOX/nope" --new-project "X"

echo "6. Safety guards"
expect_exit 1 "refuses DDOS" "$RUN" --target "$HOME/DDOS/BDOS"
expect_exit 1 "refuses ddos in any case" "$RUN" --target "$HOME/ddos_old/x"
check "DDOS path not created" test ! -e "$HOME/DDOS"
expect_exit 1 "refuses /" "$RUN" --target /
expect_exit 1 "refuses the home folder" "$RUN" --target "$HOME"
expect_exit 1 "refuses ~ spelled out" "$RUN" --target "~"
expect_exit 1 "refuses /Volumes itself" "$RUN" --target /Volumes
expect_exit 1 "refuses Documents" "$RUN" --target "$HOME/Documents"
expect_exit 1 "refuses .. segments" "$RUN" --target "$SANDBOX/a/../b"
U="$SANDBOX/unrelated"
mkdir "$U"; echo x > "$U/thesis.docx"
expect_exit 1 "refuses an unrelated non-empty folder" "$RUN" --target "$U"
check "unrelated folder untouched" test "$(ls -A "$U")" = "thesis.docx"
expect_exit 0 "--force allows it" "$RUN" --target "$U" --force
check "its file is still there" test -s "$U/thesis.docx"
V="$SANDBOX/volume"
mkdir -p "$V/.Spotlight-V100" "$V/.fseventsd"; touch "$V/.DS_Store"
expect_exit 0 "fresh drive with macOS housekeeping needs no --force" "$RUN" --target "$V"
F="$SANDBOX/afile"; echo x > "$F"
expect_exit 1 "refuses a target that is a file" "$RUN" --target "$F"
C="$SANDBOX/clash"
mkdir -p "$C/000_SYSTEM"; echo x > "$C/800_INBOX"
expect_exit 1 "stops if a file sits where a zone belongs" "$RUN" --target "$C"
check "that file is untouched" test -f "$C/800_INBOX"
expect_exit 0 "trailing slash and spaces in the path" "$RUN" --target "$SANDBOX/My Drive/BDOS/"
check "path with spaces created" test -d "$SANDBOX/My Drive/BDOS/900_ARCHIVE/99_DO_NOT_DELETE"
(cd "$SANDBOX" && "$RUN" --target rel/BDOS > /dev/null 2>&1)
check "relative path resolves against the current folder" test -d "$SANDBOX/rel/BDOS/000_SYSTEM"

echo "7. Arguments"
expect_exit 2 "unknown flag" "$RUN" --nonsense
expect_exit 2 "--target without a value" "$RUN" --target
expect_exit 2 "two modes at once" "$RUN" --verify --save-projects
expect_exit 2 "missing custom project list" "$RUN" --target "$SANDBOX/x" --projects-file "$SANDBOX/none.txt"
expect_exit 0 "--help" "$RUN" --help
expect_exit 0 "--version" "$RUN" --version

echo ""
echo "Passed: $PASS   Failed: $FAIL"
if [ "$FAIL" -gt 0 ]; then exit 1; fi
exit 0
