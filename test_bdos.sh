#!/bin/bash
#
# test_bdos.sh - sandbox tests for bdos.sh
#
# Everything runs in a throwaway temp folder with HOME pointed at it.
# Your real BDOS and home folder are never touched.
#
set -u
LC_ALL=C
export LC_ALL

HERE="$(cd "$(dirname "$0")" && pwd)"
SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/bdos_test.XXXXXX")"
case "$SANDBOX" in
  */bdos_test.*) ;;
  *) echo "Could not create a sandbox folder."; exit 1 ;;
esac
trap 'rm -rf "$SANDBOX"' EXIT

export HOME="$SANDBOX/home"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$HOME/.gitconfig" # not this machine's Git settings
WORK="$SANDBOX/work"
mkdir -p "$HOME" "$WORK"
cp "$HERE/bdos.sh" "$WORK/"
printf '# test list\n201_FINLYFLOW\n205_BDOS_FMS\n' > "$WORK/BDOS_PROJECTS.txt"
RUN="$WORK/bdos.sh"
LIST="$WORK/BDOS_PROJECTS.txt"
OUT="$SANDBOX/out.txt"

PASS=0
FAIL=0
ok()  { PASS=$((PASS + 1)); echo "  ok    $1"; }
bad() { FAIL=$((FAIL + 1)); echo "  FAIL  $1"; }
check() { # check <description> <command...>
  local d="$1"; shift
  if "$@" > /dev/null 2>&1; then ok "$d"; else bad "$d"; fi
}
expect_exit() { # expect_exit <code> <description> <command...>
  local want="$1" d="$2" got; shift 2
  "$@" > "$OUT" 2>&1
  got=$?
  if [ "$got" -eq "$want" ]; then ok "$d"; else bad "$d (exit $got, wanted $want)"; fi
}
count() { find "$@" | wc -l | tr -d ' '; }
snapshot() { (cd "$1" && find . | sort); }
# Checksum and size of every file, wherever it sits (so moves do not matter).
content_sums() { find "$1" -type f ! -name .DS_Store ! -name '*_upgrade_*' ! -name '.bdos_upgrade_*' -exec cksum {} + | awk '{print $1, $2}' | sort; }

echo "BDOS tests (sandbox: $SANDBOX)"

echo "1. New Mac: no arguments installs to ~/BDOS"
expect_exit 0 "plain run succeeds" "$RUN"
B="$HOME/BDOS"
for z in 000_SYSTEM 100_BUSINESS 200_PROJECTS 300_PERSONAL 400_ASSETS 500_AGENTS 600_FINANCE 700_KNOWLEDGE 800_INBOX 900_ARCHIVE; do
  check "zone $z" test -d "$B/$z"
done
check "exactly 10 zones at the root" test "$(count "$B" -mindepth 1 -maxdepth 1 -type d)" -eq 10
check "50 folders in total (48 standard + 2 projects)" test "$(count "$B" -mindepth 1 -type d)" -eq 50
check "inbox is flat" test -z "$(ls -A "$B/800_INBOX")"
check "archive starts empty" test -z "$(ls -A "$B/900_ARCHIVE")"
check "current tax year" test -d "$B/600_FINANCE/650_TAX/$(date +%Y)"
check "project 201_FINLYFLOW, bare" test -d "$B/200_PROJECTS/201_FINLYFLOW" -a -z "$(ls -A "$B/200_PROJECTS/201_FINLYFLOW" 2>/dev/null)"
check "project 205_BDOS_FMS" test -d "$B/200_PROJECTS/205_BDOS_FMS"
check "README with the zone tests" grep -q "600_FINANCE.*money" "$B/README.md"
check "AGENTS.md" test -s "$B/AGENTS.md"
check "CLAUDE.md loads AGENTS.md" test "$(cat "$B/CLAUDE.md")" = "@AGENTS.md"
check "only three files at the root" test "$(count "$B" -maxdepth 1 -type f)" -eq 3
check "run log" test "$(count "$B/000_SYSTEM/030_CHANGELOG" -name '*_install_*')" -eq 1
expect_exit 0 "verify passes, strict" "$RUN" verify --strict
check "verify says clean" grep -q "complete and clean" "$OUT"

echo "2. Re-running changes nothing"
echo "notes" > "$B/800_INBOX/canary.txt"
echo "hand edit" >> "$B/README.md"
echo "hand edit" >> "$B/AGENTS.md"
cksum "$B/800_INBOX/canary.txt" "$B/README.md" "$B/AGENTS.md" > "$SANDBOX/s1"
find "$B" -type d | sort > "$SANDBOX/d1"
expect_exit 0 "second run" "$RUN" install
check "creates no folders" grep -q "Created 0 folder" "$OUT"
cksum "$B/800_INBOX/canary.txt" "$B/README.md" "$B/AGENTS.md" > "$SANDBOX/s2"
find "$B" -type d | sort > "$SANDBOX/d2"
check "files and hand edits untouched" cmp -s "$SANDBOX/s1" "$SANDBOX/s2"
check "folder set identical" cmp -s "$SANDBOX/d1" "$SANDBOX/d2"
"$RUN" > /dev/null 2>&1 & "$RUN" > /dev/null 2>&1 & wait
check "same-second runs keep separate logs" test "$(count "$B/000_SYSTEM/030_CHANGELOG" -name '*_install_*')" -eq 4

echo "3. Dry run creates nothing"
expect_exit 0 "dry run" "$RUN" --target "$SANDBOX/dry" --dry-run
check "target not created" test ! -e "$SANDBOX/dry"
cp "$LIST" "$SANDBOX/list_before"
expect_exit 0 "dry-run new project" "$RUN" new-project "Ghost" --dry-run
check "no folder" test ! -e "$B/200_PROJECTS/206_GHOST"
check "list unchanged" cmp -s "$LIST" "$SANDBOX/list_before"

echo "4. Verify"
mv "$B/400_ASSETS/430_FONTS" "$SANDBOX/fonts"
expect_exit 3 "missing folder -> exit 3" "$RUN" verify
check "names it" grep -q "MISSING.*400_ASSETS/430_FONTS" "$OUT"
snapshot "$B" > "$SANDBOX/v1"; "$RUN" verify > /dev/null 2>&1; snapshot "$B" > "$SANDBOX/v2"
check "verify changes nothing" cmp -s "$SANDBOX/v1" "$SANDBOX/v2"
expect_exit 0 "install repairs it" "$RUN"
check "folder is back" test -d "$B/400_ASSETS/430_FONTS"
mkdir "$B/Arrange later" "$B/100_BUSINESS/misc"
expect_exit 0 "out-of-place folders are warnings" "$RUN" verify
check "root stray reported" grep -q "STRAY.*Arrange later" "$OUT"
check "zone stray reported" grep -q "STRAY.*100_BUSINESS/misc" "$OUT"
expect_exit 4 "--strict -> exit 4" "$RUN" verify --strict
check "never removed" test -d "$B/Arrange later"
rmdir "$B/Arrange later" "$B/100_BUSINESS/misc"
mkdir -p "$B/800_INBOX/some download" "$B/900_ARCHIVE/100_BUSINESS/old" "$B/600_FINANCE/650_TAX/2019" "$B/400_ASSETS/420_MEDIA/IMAGES"
expect_exit 0 "inbox, archive, nested and older-year folders are fine" "$RUN" verify --strict
rmdir "$B/800_INBOX/some download"
expect_exit 1 "verify on a missing target" "$RUN" verify --target "$SANDBOX/nope"

echo "5. Projects"
expect_exit 0 "new project" "$RUN" new-project "The Hair Code"
check "numbered after the highest (206)" test -d "$B/200_PROJECTS/206_THE_HAIR_CODE"
check "added to the list" grep -qx "206_THE_HAIR_CODE" "$LIST"
expect_exit 1 "duplicate name refused" "$RUN" new-project "the hair code"
expect_exit 0 "explicit number" "$RUN" new-project "210_sotto"
check "210_SOTTO" test -d "$B/200_PROJECTS/210_SOTTO"
expect_exit 1 "taken number refused" "$RUN" new-project "210_OTHER"
expect_exit 2 "empty name refused" "$RUN" new-project "!!!"
expect_exit 0 "next is 211" "$RUN" new-project "After Sotto"
check "211_AFTER_SOTTO" test -d "$B/200_PROJECTS/211_AFTER_SOTTO"
check "no duplicate lines in the list" test -z "$(grep -v '^#' "$LIST" | grep -v '^$' | sort | uniq -d)"
N="$SANDBOX/newmac"
expect_exit 0 "a new Mac gets every listed project" "$RUN" --target "$N"
for p in 201_FINLYFLOW 205_BDOS_FMS 206_THE_HAIR_CODE 210_SOTTO 211_AFTER_SOTTO; do
  check "  $p" test -d "$N/200_PROJECTS/$p"
done
expect_exit 0 "and verifies strict" "$RUN" verify --target "$N" --strict
M="$SANDBOX/mixed"
mkdir -p "$M/200_PROJECTS/201_Finlyflow" "$M/000_SYSTEM"
expect_exit 0 "install over a mixed-case project" "$RUN" --target "$M"
check "no twin created" test "$(count "$M/200_PROJECTS" -mindepth 1 -maxdepth 1 -name '201_*')" -eq 1
expect_exit 0 "verify flags the name" "$RUN" verify --target "$M"
check "naming hint" grep -q "NAMING.*201_Finlyflow" "$OUT"
mkdir "$M/200_PROJECTS/207_HANDMADE"
expect_exit 0 "save-projects" "$RUN" save-projects --target "$M"
check "captured" grep -qx "207_HANDMADE" "$LIST"
printf 'not a project\n202_OK\n' > "$SANDBOX/custom.txt"
expect_exit 0 "custom list with a bad line" "$RUN" --target "$SANDBOX/custom" --projects-file "$SANDBOX/custom.txt"
check "good line created, bad skipped" test "$(count "$SANDBOX/custom/200_PROJECTS" -mindepth 1 -maxdepth 1)" -eq 1
expect_exit 0 "--no-projects --no-docs" "$RUN" --target "$SANDBOX/bare" --no-projects --no-docs
check "no files at all" test -z "$(find "$SANDBOX/bare" -type f)"

echo "6. Safety guards"
expect_exit 1 "refuses DDOS" "$RUN" --target "$HOME/DDOS/BDOS"
expect_exit 1 "refuses ddos in any case" "$RUN" --target "$HOME/ddos_old/x"
expect_exit 1 "refuses /" "$RUN" --target /
expect_exit 1 "refuses the home folder" "$RUN" --target "$HOME"
expect_exit 1 "refuses ~" "$RUN" --target "~"
expect_exit 1 "refuses /Volumes itself" "$RUN" --target /Volumes
expect_exit 1 "refuses Documents" "$RUN" --target "$HOME/Documents"
expect_exit 1 "refuses .. segments" "$RUN" --target "$SANDBOX/a/../b"
U="$SANDBOX/unrelated"; mkdir "$U"; echo x > "$U/thesis.docx"
expect_exit 1 "refuses an unrelated non-empty folder" "$RUN" --target "$U"
check "left untouched" test "$(ls -A "$U")" = "thesis.docx"
expect_exit 0 "--force allows it" "$RUN" --target "$U" --force
V="$SANDBOX/volume"; mkdir -p "$V/.Spotlight-V100" "$V/.fseventsd"; touch "$V/.DS_Store"
expect_exit 0 "fresh drive with macOS housekeeping needs no --force" "$RUN" --target "$V"
echo x > "$SANDBOX/afile"
expect_exit 1 "refuses a file as target" "$RUN" --target "$SANDBOX/afile"
C="$SANDBOX/clash"; mkdir -p "$C/000_SYSTEM"; echo x > "$C/800_INBOX"
expect_exit 1 "stops if a file sits where a zone belongs" "$RUN" --target "$C"
expect_exit 0 "spaces and trailing slash in the path" "$RUN" --target "$SANDBOX/My Drive/BDOS/"
check "created" test -d "$SANDBOX/My Drive/BDOS/700_KNOWLEDGE/740_CONTACTS"
(cd "$SANDBOX" && "$RUN" --target rel/BDOS > /dev/null 2>&1)
check "relative path" test -d "$SANDBOX/rel/BDOS/000_SYSTEM"

echo "7. Upgrade from v1"
# Build a v1 tree by hand, the way the v1.5.1 installer left it, with files in it.
O="$SANDBOX/old"
for d in 000_SYSTEM/01_README 000_SYSTEM/02_FOLDER_STRUCTURE 000_SYSTEM/03_NAMING_RULES 000_SYSTEM/04_SOPS \
  000_SYSTEM/05_TEMPLATES 000_SYSTEM/06_AUTOMATIONS 000_SYSTEM/07_BACKUPS 000_SYSTEM/08_SECURITY_PRIVACY 000_SYSTEM/09_CHANGELOG \
  001_PERSONAL/01_ID_AND_LEGAL 001_PERSONAL/02_HEALTH 001_PERSONAL/03_HOME 001_PERSONAL/04_VEHICLE 001_PERSONAL/05_EDUCATION \
  001_PERSONAL/06_TRAVEL 001_PERSONAL/07_PERSONAL_FINANCE 001_PERSONAL/99_ARCHIVE \
  100_BUSINESS/01_COMPANY_LEGAL 100_BUSINESS/02_TAX_ACCOUNTING 100_BUSINESS/03_BANKING_INSURANCE 100_BUSINESS/04_CLIENTS \
  100_BUSINESS/05_CONTRACTS 100_BUSINESS/06_OPERATIONS 100_BUSINESS/07_BRAND 100_BUSINESS/99_ARCHIVE \
  200_PROJECTS/201_Finlyflow/src 200_PROJECTS/205_BDOS_FMS \
  300_CONTENT/01_CHANNELS 300_CONTENT/02_CONTENT_PIPELINE/IDEAS 300_CONTENT/02_CONTENT_PIPELINE/PUBLISHED 300_CONTENT/99_ARCHIVE \
  400_ASSETS/01_BRAND_ASSETS 400_ASSETS/02_IMAGES 400_ASSETS/03_VIDEO 400_ASSETS/04_AUDIO 400_ASSETS/05_FONTS 400_ASSETS/06_TEMPLATES \
  400_ASSETS/07_LICENSES 400_ASSETS/99_ARCHIVE \
  500_AGENTS/00_AGENT_RULES 500_AGENTS/01_PROMPTS 500_AGENTS/02_WORKFLOWS 500_AGENTS/03_AGENT_OUTPUTS 500_AGENTS/04_TOOL_CONFIGS \
  500_AGENTS/05_MEMORY_AND_CONTEXT 500_AGENTS/99_ARCHIVE \
  600_FINANCE/01_PERSONAL_BUDGET 600_FINANCE/02_BUSINESS_BUDGET 600_FINANCE/03_INVOICES 600_FINANCE/04_RECEIPTS \
  600_FINANCE/05_TAX_YEAR/2026 600_FINANCE/99_ARCHIVE \
  700_REFERENCE/01_LEARNING 700_REFERENCE/02_TECHNOLOGY 700_REFERENCE/03_BUSINESS 700_REFERENCE/04_DESIGN \
  700_REFERENCE/05_MARKET_RESEARCH 700_REFERENCE/06_DOCUMENTATION 700_REFERENCE/99_ARCHIVE \
  750_VAULT/01_DECISIONS 750_VAULT/02_IDEAS 750_VAULT/03_NOTES 750_VAULT/04_CONTACTS 750_VAULT/05_PLAYBOOKS 750_VAULT/06_REUSABLE_RESOURCES \
  800_INBOX/01_TO_SORT 800_INBOX/02_FROM_AGENTS 800_INBOX/03_FROM_DOWNLOADS 800_INBOX/04_NEEDS_DECISION \
  900_ARCHIVE/01_COMPLETED_PROJECTS 900_ARCHIVE/05_MIGRATIONS 900_ARCHIVE/99_DO_NOT_DELETE; do
  mkdir -p "$O/$d"
done
printf '# BDOS\n\nInstalled by install_BDOS_v1.5.1.sh v1.5.1 on 2026-10-01.\n' > "$O/README.md"
echo "old structure doc" > "$O/000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md"
echo "log" > "$O/000_SYSTEM/09_CHANGELOG/install_log_20261001_120000_1.txt"
echo "sop" > "$O/000_SYSTEM/04_SOPS/weekly-review.md"
echo "pass" > "$O/001_PERSONAL/01_ID_AND_LEGAL/passport.pdf"
echo "pay" > "$O/001_PERSONAL/07_PERSONAL_FINANCE/payslip.pdf"
echo "loose" > "$O/001_PERSONAL/loose-note.txt"
mkdir "$O/001_PERSONAL/Family"; echo "f" > "$O/001_PERSONAL/Family/tree.txt"
echo "gmbh" > "$O/100_BUSINESS/01_COMPANY_LEGAL/register.pdf"
echo "bank" > "$O/100_BUSINESS/03_BANKING_INSURANCE/policy.pdf"
echo "acct" > "$O/100_BUSINESS/02_TAX_ACCOUNTING/chart.xlsx"
echo "logo" > "$O/100_BUSINESS/07_BRAND/logo.svg"
echo "logo2" > "$O/400_ASSETS/01_BRAND_ASSETS/logo.svg"
echo "client" > "$O/100_BUSINESS/04_CLIENTS/acme.md"
echo "code" > "$O/200_PROJECTS/201_Finlyflow/src/app.ts"
echo "idea" > "$O/300_CONTENT/02_CONTENT_PIPELINE/IDEAS/video.md"
echo "img" > "$O/400_ASSETS/02_IMAGES/hero.png"
echo "font" > "$O/400_ASSETS/05_FONTS/inter.ttf"
echo "rule" > "$O/500_AGENTS/00_AGENT_RULES/orchestration.md"
echo "prompt" > "$O/500_AGENTS/01_PROMPTS/review.md"
echo "run" > "$O/500_AGENTS/03_AGENT_OUTPUTS/run1.log"
echo "budget" > "$O/600_FINANCE/01_PERSONAL_BUDGET/2026.xlsx"
echo "inv" > "$O/600_FINANCE/03_INVOICES/2026-10_inv.pdf"
echo "tax" > "$O/600_FINANCE/05_TAX_YEAR/2026/steuer.pdf"
echo "oldtax" > "$O/600_FINANCE/99_ARCHIVE/2020.pdf"
echo "course" > "$O/700_REFERENCE/01_LEARNING/course.pdf"
echo "dec" > "$O/750_VAULT/01_DECISIONS/why-supabase.md"
echo "note" > "$O/750_VAULT/03_NOTES/thoughts.md"
echo "play" > "$O/750_VAULT/05_PLAYBOOKS/launch.md"
echo "res" > "$O/750_VAULT/06_REUSABLE_RESOURCES/snippet.md"
echo "sort" > "$O/800_INBOX/01_TO_SORT/scan1.pdf"
echo "agent" > "$O/800_INBOX/02_FROM_AGENTS/report.md"
echo "dup-a" > "$O/800_INBOX/01_TO_SORT/same.txt"
echo "dup-b" > "$O/800_INBOX/04_NEEDS_DECISION/same.txt"
echo "mig" > "$O/900_ARCHIVE/05_MIGRATIONS/ddos.txt"
touch "$O/400_ASSETS/03_VIDEO/.DS_Store"
FILES_BEFORE="$(count "$O" -type f ! -name .DS_Store)"
content_sums "$O" > "$SANDBOX/sum_before"

expect_exit 1 "install refuses to mix v2 into a v1 tree" "$RUN" --target "$O"
check "and points to upgrade" grep -q "upgrade" "$OUT"
expect_exit 3 "verify recognises v1" "$RUN" verify --target "$O"
snapshot "$O" > "$SANDBOX/u1"
expect_exit 0 "upgrade plan" "$RUN" upgrade --target "$O"
snapshot "$O" > "$SANDBOX/u2"
check "the plan changes nothing" cmp -s "$SANDBOX/u1" "$SANDBOX/u2"
check "plan shows moves" grep -q "move .*001_PERSONAL/01_ID_AND_LEGAL  ->  300_PERSONAL/310_ID_AND_LEGAL" "$OUT"
expect_exit 2 "--apply only with upgrade" "$RUN" verify --target "$O" --apply

expect_exit 5 "upgrade --apply reports its conflicts (exit 5)" "$RUN" upgrade --target "$O" --apply
check "no file lost" test "$(count "$O" -type f ! -name .DS_Store ! -name '*_upgrade_*' ! -name '.bdos_upgrade_*')" -ge "$FILES_BEFORE"
content_sums "$O" > "$SANDBOX/sum_after"
check "every file's content survived unchanged" test -z "$(comm -23 "$SANDBOX/sum_before" "$SANDBOX/sum_after")"
check "passport moved" test -f "$O/300_PERSONAL/310_ID_AND_LEGAL/passport.pdf"
check "loose personal file carried over" test -f "$O/300_PERSONAL/loose-note.txt"
check "custom personal folder carried over" test -f "$O/300_PERSONAL/Family/tree.txt"
check "personal finance parked in the inbox" test -f "$O/800_INBOX/FROM_V1_07_PERSONAL_FINANCE/payslip.pdf"
check "company legal renamed" test -f "$O/100_BUSINESS/110_COMPANY/register.pdf"
check "banking nested under company" test -f "$O/100_BUSINESS/110_COMPANY/BANKING_INSURANCE/policy.pdf"
check "accounting moved to finance" test -f "$O/600_FINANCE/660_ACCOUNTING/chart.xlsx"
check "clients renumbered" test -f "$O/100_BUSINESS/120_CLIENTS/acme.md"
check "brand merged into assets" test -f "$O/400_ASSETS/410_BRAND/logo.svg"
check "clashing logo not overwritten, left in place" test "$(cat "$O/400_ASSETS/01_BRAND_ASSETS/logo.svg")" = "logo2" -a "$(cat "$O/400_ASSETS/410_BRAND/logo.svg")" = "logo"
check "content became a numbered project" test "$(count "$O/200_PROJECTS" -path '*/2[0-9][0-9]_CONTENT/02_CONTENT_PIPELINE/IDEAS/video.md')" -eq 1
check "existing project untouched" test -f "$O/200_PROJECTS/201_Finlyflow/src/app.ts"
check "images under media" test -f "$O/400_ASSETS/420_MEDIA/IMAGES/hero.png"
check "fonts renumbered" test -f "$O/400_ASSETS/430_FONTS/inter.ttf"
check "agent rules" test -f "$O/500_AGENTS/510_RULES/orchestration.md"
check "agent outputs became logs" test -f "$O/500_AGENTS/560_LOGS/run1.log"
check "budget" test -f "$O/600_FINANCE/610_BUDGETS/PERSONAL/2026.xlsx"
check "invoices renumbered" test -f "$O/600_FINANCE/620_INVOICES/2026-10_inv.pdf"
check "tax year" test -f "$O/600_FINANCE/650_TAX/2026/steuer.pdf"
check "zone archive moved to the one archive" test -f "$O/900_ARCHIVE/600_FINANCE/2020.pdf"
check "reference" test -f "$O/700_KNOWLEDGE/710_REFERENCE/LEARNING/course.pdf"
check "decisions under notes" test -f "$O/700_KNOWLEDGE/720_NOTES/DECISIONS/why-supabase.md"
check "notes merged" test -f "$O/700_KNOWLEDGE/720_NOTES/thoughts.md"
check "SOPs and playbooks together" test -f "$O/700_KNOWLEDGE/730_PLAYBOOKS/weekly-review.md" -a -f "$O/700_KNOWLEDGE/730_PLAYBOOKS/launch.md"
check "inbox flattened" test -f "$O/800_INBOX/scan1.pdf" -a -f "$O/800_INBOX/report.md"
check "inbox name clash kept both files" test -f "$O/800_INBOX/same.txt" -a -f "$O/800_INBOX/04_NEEDS_DECISION/same.txt"
check "old archive left as it was" test -f "$O/900_ARCHIVE/05_MIGRATIONS/ddos.txt"
check "old changelog carried over" test -f "$O/000_SYSTEM/030_CHANGELOG/install_log_20261001_120000_1.txt"
check "v1 docs archived" test -f "$O/900_ARCHIVE/000_SYSTEM/BDOS_V1_DOCS/README.md" -a -f "$O/900_ARCHIVE/000_SYSTEM/BDOS_V1_DOCS/CANONICAL_STRUCTURE.md"
check "empty v1 zones are gone" test ! -e "$O/001_PERSONAL" -a ! -e "$O/750_VAULT" -a ! -e "$O/700_REFERENCE" -a ! -e "$O/300_CONTENT"
check "empty v1 subfolders are gone" test ! -e "$O/000_SYSTEM/07_BACKUPS" -a ! -e "$O/400_ASSETS/03_VIDEO" -a ! -e "$O/800_INBOX/01_TO_SORT"
check "the two conflicts are named" test "$(grep -c CONFLICT "$OUT")" -eq 2

# Resolve the two conflicts the way a person would, then finish.
mv "$O/400_ASSETS/01_BRAND_ASSETS/logo.svg" "$O/400_ASSETS/410_BRAND/logo-alt.svg"
mv "$O/800_INBOX/04_NEEDS_DECISION/same.txt" "$O/800_INBOX/same-2.txt"
expect_exit 0 "second upgrade run finishes the job" "$RUN" upgrade --target "$O" --apply
check "new README written" grep -q "Where does this file go" "$O/README.md"
check "upgrade log saved" test "$(count "$O/000_SYSTEM/030_CHANGELOG" -name '*_upgrade_*')" -ge 1
expect_exit 0 "verify passes after upgrade" "$RUN" verify --target "$O"
check "only the hand-made folders and the project name are flagged" test "$(grep -c -e STRAY -e NAMING "$OUT")" -eq 2
expect_exit 0 "a third upgrade run has nothing to do" "$RUN" upgrade --target "$O" --apply
check "says so" grep -q "Nothing to upgrade" "$OUT"

echo "8. Numbering"
check "every standard folder carries its zone's hundred" test -z "$(cd "$N" && find . -mindepth 2 -maxdepth 2 -type d ! -path './200_PROJECTS/*' ! -path './900_ARCHIVE/*' | awk -F/ '{ if (substr($2,1,1) != substr($3,1,1) || $3 !~ /^[0-9][1-9]0_[A-Z_]+$/) print }')"
check "no number is used twice" test -z "$(cd "$N" && find . -mindepth 1 -maxdepth 2 -type d | awk -F/ '{print substr($NF,1,3)}' | sort | uniq -d)"

echo "9. Status"
S="$SANDBOX/status"
"$RUN" --target "$S" > /dev/null 2>&1
snapshot "$S" > "$SANDBOX/st1"
expect_exit 0 "status on a fresh tree" "$RUN" status --target "$S"
check "inbox empty" grep -q "Inbox *empty" "$OUT"
check "structure clean" grep -q "Structure *complete and clean" "$OUT"
check "project count" grep -q "Projects .* active, 0 archived" "$OUT"
echo x > "$S/800_INBOX/new.pdf"; echo x > "$S/800_INBOX/old.pdf"; mkdir "$S/800_INBOX/old folder"
touch -t 202001010000 "$S/800_INBOX/old.pdf" "$S/800_INBOX/old folder"
mkdir "$S/Arrange later"
expect_exit 0 "status with a stale inbox and a stray folder" "$RUN" status --target "$S"
check "old files that just arrived are not stale" grep -q "3 item(s), none older than a week" "$OUT"
# Arrival time cannot be faked, so a stand-in find looks for recent items instead.
mkdir "$SANDBOX/shim"
{ echo '#!/bin/bash'; echo 'a=(); for x in "$@"; do if [ "$x" = "+7" ]; then x="-7"; fi; a+=("$x"); done'; echo "exec $(command -v find) \"\${a[@]}\""; } > "$SANDBOX/shim/find"
chmod +x "$SANDBOX/shim/find"
PATH="$SANDBOX/shim:$PATH" "$RUN" status --target "$S" > "$OUT" 2>&1
check "items waiting over a week are counted" grep -q "3 item(s), 3 older than a week" "$OUT"
"$RUN" status --target "$S" > "$OUT" 2>&1
check "counts out-of-place folders without listing them" grep -q "0 missing, 1 out of place" "$OUT"
check "no detail lines in status" test -z "$(grep -e STRAY -e MISSING "$OUT")"
rmdir "$S/Arrange later"; rm -r "$S/800_INBOX/new.pdf" "$S/800_INBOX/old.pdf" "$S/800_INBOX/old folder"
snapshot "$S" > "$SANDBOX/st2"
check "status changes nothing" cmp -s "$SANDBOX/st1" "$SANDBOX/st2"
mkdir -p "$SANDBOX/v1tree/001_PERSONAL/01_ID_AND_LEGAL" "$SANDBOX/v1tree/000_SYSTEM"
expect_exit 0 "status on a v1 tree" "$RUN" status --target "$SANDBOX/v1tree"
check "points to upgrade" grep -q "old v1 layout" "$OUT"

echo "10. Archive"
A="$SANDBOX/arch"
"$RUN" --target "$A" > /dev/null 2>&1
mkdir -p "$A/200_PROJECTS/201_FINLYFLOW/src" "$A/100_BUSINESS/120_CLIENTS/ACME"
echo code > "$A/200_PROJECTS/201_FINLYFLOW/src/app.ts"
echo deal > "$A/100_BUSINESS/120_CLIENTS/ACME/offer.pdf"
echo inv > "$A/600_FINANCE/620_INVOICES/old.pdf"
expect_exit 0 "dry run" "$RUN" archive 100_BUSINESS/120_CLIENTS/ACME --target "$A" --dry-run
check "dry run moved nothing" test -d "$A/100_BUSINESS/120_CLIENTS/ACME" -a ! -e "$A/900_ARCHIVE/100_BUSINESS"
expect_exit 0 "archive a folder by path inside the root" "$RUN" archive 100_BUSINESS/120_CLIENTS/ACME/ --target "$A"
check "path kept under 900_ARCHIVE" test -f "$A/900_ARCHIVE/100_BUSINESS/120_CLIENTS/ACME/offer.pdf"
check "gone from its old place" test ! -e "$A/100_BUSINESS/120_CLIENTS/ACME"
check "standard folder stays" test -d "$A/100_BUSINESS/120_CLIENTS"
expect_exit 0 "archive a single file by absolute path" "$RUN" archive "$A/600_FINANCE/620_INVOICES/old.pdf" --target "$A"
check "file archived" test "$(cat "$A/900_ARCHIVE/600_FINANCE/620_INVOICES/old.pdf")" = "inv"
(cd "$A/200_PROJECTS" && "$RUN" archive 201_FINLYFLOW --target "$A" > "$OUT" 2>&1)
check "archive a project from the current folder" test -f "$A/900_ARCHIVE/200_PROJECTS/201_FINLYFLOW/src/app.ts"
AL="$SANDBOX/alias"; "$RUN" --target "$SANDBOX/real" > /dev/null 2>&1; ln -s "$SANDBOX/real" "$AL"; echo n > "$SANDBOX/real/800_INBOX/n"; echo m > "$SANDBOX/real/800_INBOX/m"
expect_exit 0 "archive when the path is reached through a link" "$RUN" archive "$AL/800_INBOX/n" --target "$SANDBOX/real"
expect_exit 0 "archive when the path has a double slash" "$RUN" archive "$SANDBOX//real/800_INBOX/m" --target "$SANDBOX/real"
check "both archived" test -f "$SANDBOX/real/900_ARCHIVE/800_INBOX/n" -a -f "$SANDBOX/real/900_ARCHIVE/800_INBOX/m"
echo o > "$SANDBOX/o"; expect_exit 1 "a file outside the root is still refused" "$RUN" archive "$SANDBOX/o" --target "$SANDBOX/real"
check "archive logged" test "$(count "$A/000_SYSTEM/030_CHANGELOG" -name '*_archive_*')" -eq 3
expect_exit 0 "install afterwards" "$RUN" --target "$A"
check "archived project is not recreated" test ! -e "$A/200_PROJECTS/201_FINLYFLOW"
expect_exit 0 "verify does not miss it" "$RUN" verify --target "$A" --strict
expect_exit 1 "its number cannot be taken" "$RUN" new-project "201_NEW" --target "$A"
expect_exit 0 "status counts it" "$RUN" status --target "$A"
check "archived count" grep -q "Projects .* active, 1 archived" "$OUT"
echo again > "$A/600_FINANCE/620_INVOICES/old.pdf"
expect_exit 1 "never overwrites an archived item" "$RUN" archive 600_FINANCE/620_INVOICES/old.pdf --target "$A"
check "both copies intact" test "$(cat "$A/600_FINANCE/620_INVOICES/old.pdf")" = "again" -a "$(cat "$A/900_ARCHIVE/600_FINANCE/620_INVOICES/old.pdf")" = "inv"
expect_exit 1 "refuses a zone" "$RUN" archive 600_FINANCE --target "$A"
expect_exit 1 "refuses a standard folder" "$RUN" archive 600_FINANCE/620_INVOICES --target "$A"
expect_exit 1 "refuses things already archived" "$RUN" archive 900_ARCHIVE/600_FINANCE --target "$A"
expect_exit 1 "refuses paths outside BDOS" "$RUN" archive "$SANDBOX/afile" --target "$A"
expect_exit 1 "refuses a missing item" "$RUN" archive 800_INBOX/nothing --target "$A"
expect_exit 2 "refuses .. segments" "$RUN" archive "800_INBOX/../README.md" --target "$A"
expect_exit 1 "refuses root files" "$RUN" archive README.md --target "$A"
expect_exit 2 "archive without a path" "$RUN" archive

echo "11. Arguments"
expect_exit 2 "unknown argument" "$RUN" --nonsense
expect_exit 2 "--target without a value" "$RUN" --target
expect_exit 2 "two commands at once" "$RUN" verify upgrade
expect_exit 2 "new-project without a name" "$RUN" new-project
expect_exit 2 "missing custom project list" "$RUN" --target "$SANDBOX/x" --projects-file "$SANDBOX/none.txt"
expect_exit 0 "--help" "$RUN" --help
expect_exit 0 "--version" "$RUN" --version

echo "Documents of an older version"
D="$SANDBOX/docs"
"$RUN" --target "$D" > /dev/null 2>&1
expect_exit 0 "nothing to update on a fresh tree" "$RUN" update-docs --target "$D"
check "says so" grep -q "already up to date" "$OUT"
echo "my own rule" >> "$D/AGENTS.md"
"$RUN" verify --target "$D" > "$OUT" 2>&1
check "a hand edit is not outdated" grep -q " 0 notes" "$OUT"
for f in README.md AGENTS.md; do
  sed -e 's/structure v[0-9.]*\./structure v1.9.9./' "$D/$f" > "$SANDBOX/doc" && cat "$SANDBOX/doc" > "$D/$f"
done
expect_exit 0 "verify still passes, strict" "$RUN" verify --target "$D" --strict
check "verify points out both" test "$(grep -c "another BDOS version" "$OUT")" -eq 2
expect_exit 0 "install leaves them alone" "$RUN" --target "$D"
check "but points them out" test "$(grep -c "another BDOS version" "$OUT")" -eq 2
snapshot "$D" > "$SANDBOX/u1"; expect_exit 0 "dry run" "$RUN" update-docs --target "$D" --dry-run; snapshot "$D" > "$SANDBOX/u2"
check "dry run changes nothing" cmp -s "$SANDBOX/u1" "$SANDBOX/u2"
check "dry run kept the old text" grep -q "v1.9.9" "$D/AGENTS.md"
expect_exit 0 "update-docs" "$RUN" update-docs --target "$D"
check "new rules in place" grep -q "Where does it go" "$D/AGENTS.md"
check "no old version left" test -z "$(grep -l "v1.9.9" "$D/README.md" "$D/AGENTS.md")"
check "old ones archived, hand edit included" grep -rq "my own rule" "$D/900_ARCHIVE/000_SYSTEM/BDOS_DOCS"
expect_exit 0 "verify is clean afterwards" "$RUN" verify --target "$D" --strict
check "without notes" grep -q " 0 notes" "$OUT"
rm "$D/CLAUDE.md"; "$RUN" verify --target "$D" > "$OUT" 2>&1
check "a missing CLAUDE.md is pointed out" grep -q "no CLAUDE.md yet" "$OUT"
expect_exit 0 "update-docs adds it" "$RUN" update-docs --target "$D"
check "and it loads the rules" grep -q "^@AGENTS.md" "$D/CLAUDE.md"
echo "my own" > "$D/CLAUDE.md"
expect_exit 0 "a CLAUDE.md of your own" "$RUN" update-docs --target "$D"
check "is kept" test "$(cat "$D/CLAUDE.md")" = "my own"
check "with a hint" grep -q "add this line" "$OUT"
mkdir "$SANDBOX/other"; echo mine > "$SANDBOX/other/README.md"
expect_exit 1 "refuses a folder that is not BDOS" "$RUN" update-docs --target "$SANDBOX/other"
check "its README is untouched" test "$(cat "$SANDBOX/other/README.md")" = "mine"

echo "Links never lead outside the tree"
L="$SANDBOX/links"; OUTSIDE="$SANDBOX/outside"; mkdir -p "$OUTSIDE" "$L/000_SYSTEM/04_SOPS" "$L/750_VAULT"
echo keep > "$OUTSIDE/keep.md"; echo x > "$L/000_SYSTEM/04_SOPS/x.md"; ln -s "$OUTSIDE" "$L/750_VAULT/05_PLAYBOOKS"
expect_exit 5 "upgrade reports a linked folder" "$RUN" upgrade --apply --target "$L"
check "files behind the link stay" test -f "$OUTSIDE/keep.md"
L="$SANDBOX/links2"; "$RUN" --target "$L" > /dev/null 2>&1; rmdir "$L/900_ARCHIVE"; ln -s "$OUTSIDE" "$L/900_ARCHIVE"; echo f > "$L/800_INBOX/f"
expect_exit 1 "archive refuses a linked zone" "$RUN" archive 800_INBOX/f --target "$L"
expect_exit 1 "install refuses it too" "$RUN" --target "$L"
check "nothing arrived outside" test "$(ls "$OUTSIDE")" = "keep.md"
L="$SANDBOX/links3"; "$RUN" --target "$L" > /dev/null 2>&1; ln -s "$OUTSIDE" "$L/700_KNOWLEDGE/720_NOTES/ext"
expect_exit 1 "archive refuses a path through a link" "$RUN" archive 700_KNOWLEDGE/720_NOTES/ext/keep.md --target "$L"
check "the file is still there" test -f "$OUTSIDE/keep.md"

echo "Import from an old drive"
I="$SANDBOX/FSM-BDOS"; N="$SANDBOX/newmac"
mkdir -p "$I/750_VAULT/03_NOTES" "$I/750_VAULT/05_PLAYBOOKS" "$I/000_SYSTEM/04_SOPS" "$I/600_FINANCE/03_INVOICES/2025" "$I/001_PERSONAL/Family" \
  "$I/200_PROJECTS/201_Finlyflow/empty" "$I/200_PROJECTS/OLD NAME" "$I/300_CONTENT/clips" "$I/Arrange later" "$I/800_INBOX/01_TO_SORT" "$I/750_VAULT/02_IDEAS"
echo note > "$I/750_VAULT/03_NOTES/Größe & co.md"; echo sop > "$I/000_SYSTEM/04_SOPS/how.md"; echo play > "$I/750_VAULT/05_PLAYBOOKS/how.md"
echo inv > "$I/600_FINANCE/03_INVOICES/2025/a b.pdf"; echo tree > "$I/001_PERSONAL/Family/tree.txt"; echo app > "$I/200_PROJECTS/201_Finlyflow/app.ts"
echo old > "$I/200_PROJECTS/OLD NAME/o.txt"; echo clip > "$I/300_CONTENT/clips/1.mov"; echo later > "$I/Arrange later/l.txt"; echo readme > "$I/README.md"
echo scan > "$I/800_INBOX/01_TO_SORT/scan.pdf"; echo b > "$I/800_INBOX/back\\slash.txt"; echo dash > "$I/800_INBOX/-dash.txt"
echo meta > "$I/800_INBOX/01_TO_SORT/._scan.pdf"; touch "$I/.DS_Store"; ln -s app.ts "$I/200_PROJECTS/201_Finlyflow/link.ts"; ln -s "$OUTSIDE" "$I/750_VAULT/03_NOTES/ext"
touch -t 202001010000 "$I/600_FINANCE/03_INVOICES/2025/a b.pdf"
"$RUN" --target "$N" > /dev/null 2>&1
snapshot "$N" > "$SANDBOX/n1"; snapshot "$I" > "$SANDBOX/i1"; content_sums "$I" > "$SANDBOX/i1sum"
expect_exit 0 "plan" "$RUN" import "$I" --target "$N"
snapshot "$N" > "$SANDBOX/n2"; check "plan copies nothing" cmp -s "$SANDBOX/n1" "$SANDBOX/n2"
check "plan shows the mapping" grep -q "750_VAULT/03_NOTES  ->  700_KNOWLEDGE/720_NOTES" "$OUT"
expect_exit 0 "plan with every file" "$RUN" import "$I" --target "$N" --list
check "lists one file" grep -q "2025/a b.pdf  ->  600_FINANCE/620_INVOICES/2025/a b.pdf" "$OUT"
expect_exit 5 "apply: one clash to review" "$RUN" import "$I" --target "$N" --apply
check "no failures, no mismatches" grep -q "1 to review, 0 failed, 0 checksum mismatch" "$OUT"
check "notes" test -f "$N/700_KNOWLEDGE/720_NOTES/Größe & co.md"
check "invoice" test -f "$N/600_FINANCE/620_INVOICES/2025/a b.pdf"
check "file date kept" test -n "$(find "$N/600_FINANCE/620_INVOICES/2025/a b.pdf" -mtime +300)"
check "custom personal folder" test -f "$N/300_PERSONAL/Family/tree.txt"
check "project lands in the folder with its number" test -f "$N/200_PROJECTS/201_FINLYFLOW/app.ts"
check "empty project folder kept" test -d "$N/200_PROJECTS/201_FINLYFLOW/empty"
check "content became a project" test "$(find "$N/200_PROJECTS" -path "*/2[0-9][0-9]_CONTENT/clips/1.mov" | wc -l)" -eq 1
check "unknown folder goes to the inbox" test -f "$N/800_INBOX/FROM_FSM_BDOS/Arrange later/l.txt"
check "backslash and dash names" test -f "$N/800_INBOX/back\\slash.txt" -a -f "$N/800_INBOX/-dash.txt"
check "both clashing files kept" test "$(cat "$N/700_KNOWLEDGE/730_PLAYBOOKS/how.md" "$N/800_INBOX/IMPORT_REVIEW/750_VAULT/05_PLAYBOOKS/how.md" | sort | tr '\n' ' ')" = "play sop "
check "macOS side file left out" test ! -e "$N/800_INBOX/._scan.pdf"
check "links stay links" test -L "$N/200_PROJECTS/201_FINLYFLOW/link.ts" -a -L "$N/700_KNOWLEDGE/720_NOTES/ext"
check "root README not replaced" grep -q "structure v" "$N/README.md"
check "manifest with checksums" test "$(cat "$N"/000_SYSTEM/030_CHANGELOG/*_import_*.tsv | grep -c "^copied")" -ge 11
snapshot "$I" > "$SANDBOX/i2"; content_sums "$I" > "$SANDBOX/i2sum"
check "source unchanged" cmp -s "$SANDBOX/i1" "$SANDBOX/i2"
check "source content unchanged" cmp -s "$SANDBOX/i1sum" "$SANDBOX/i2sum"
echo "edited on the Mac" > "$N/300_PERSONAL/Family/tree.txt"
expect_exit 5 "importing again" "$RUN" import "$I" --target "$N" --apply
check "copies nothing twice" grep -q "^0 copied" "$OUT"
check "a newer edit is not overwritten" test "$(cat "$N/300_PERSONAL/Family/tree.txt")" = "edited on the Mac"
check "no half files" test -z "$(find "$N" -name '.bdos-staging*' -o -name '*.unfinished')"

echo "Import: interrupted, then repeated"
N="$SANDBOX/newmac2"; "$RUN" --target "$N" > /dev/null 2>&1
mkdir -p "$SANDBOX/kill"
{ echo '#!/bin/bash'; echo "echo x >> '$SANDBOX/kill/n'"; echo "if [ \"\$(wc -l < '$SANDBOX/kill/n')\" -eq 5 ]; then : > \"\${@: -1}\"; kill -9 \$PPID; exit 1; fi"; echo "exec $(command -v cp) \"\$@\""; } > "$SANDBOX/kill/cp"
chmod +x "$SANDBOX/kill/cp"
(PATH="$SANDBOX/kill:$PATH" "$RUN" import "$I" --target "$N" --apply) > "$OUT" 2>&1
check "it really stopped halfway" test -n "$(find "$N" -name '*.unfinished')" -a -n "$(find "$N" -maxdepth 1 -name '.bdos-staging*')"
expect_exit 5 "running it again finishes" "$RUN" import "$I" --target "$N" --apply
check "nothing failed" grep -q "0 failed, 0 checksum mismatch" "$OUT"
check "the left-over staging folder is gone" test -z "$(find "$N" -maxdepth 1 -name '.bdos-staging*')"
check "no journal left open" test -z "$(find "$N" -name '*.unfinished')"

echo "Import: damaged copies and unreadable files are noticed"
N="$SANDBOX/newmac3"; "$RUN" --target "$N" > /dev/null 2>&1
mkdir -p "$SANDBOX/bad"
{ echo '#!/bin/bash'; echo "$(command -v cp) \"\$@\""; echo 'case "$2" in *app.ts) chmod u+w "$3"; echo damaged > "$3" ;; esac'; } > "$SANDBOX/bad/cp"
chmod +x "$SANDBOX/bad/cp"
(PATH="$SANDBOX/bad:$PATH" "$RUN" import "$I" --target "$N" --apply) > "$OUT" 2>&1
check "a damaged copy is an error" test "$?" -eq 6 -a -n "$(grep "1 checksum mismatch" "$OUT")"
check "and never gets the real name" test ! -e "$N/200_PROJECTS/201_FINLYFLOW/app.ts"
check "but is in the manifest" grep -rq "^MISMATCH.*app.ts" "$N/000_SYSTEM/030_CHANGELOG"
expect_exit 5 "importing again repairs it" "$RUN" import "$I" --target "$N" --apply
check "with the right content" test "$(cat "$N/200_PROJECTS/201_FINLYFLOW/app.ts")" = "app"
if [ "$(id -u)" -ne 0 ]; then
  chmod 000 "$I/600_FINANCE/03_INVOICES/2025"
  N="$SANDBOX/newmac4"; "$RUN" --target "$N" > /dev/null 2>&1
  expect_exit 6 "an unreadable folder is an error" "$RUN" import "$I" --target "$N" --apply
  check "and named" grep -q "03_INVOICES/2025" "$OUT"
  check "and in the manifest" grep -rq "not imported (unreadable).*03_INVOICES/2025" "$N/000_SYSTEM/030_CHANGELOG"
  chmod 755 "$I/600_FINANCE/03_INVOICES/2025"
fi

echo "Import: read-only source, name case, metadata"
Q="$SANDBOX/rodrive"; N="$SANDBOX/newmac6"; mkdir -p "$Q/750_VAULT/05_PLAYBOOKS" "$Q/000_SYSTEM/04_SOPS" "$Q/800_INBOX"
echo one > "$Q/000_SYSTEM/04_SOPS/Plan.md"; echo two > "$Q/750_VAULT/05_PLAYBOOKS/plan.md"
echo tagged > "$Q/800_INBOX/tagged.pdf"; echo run > "$Q/800_INBOX/run.sh"; chmod 750 "$Q/800_INBOX/run.sh"
printf x > "$Q/800_INBOX/tab$(printf '\t')name"
if [ "$(uname)" = "Darwin" ]; then
  xattr -w com.example.note hello "$Q/800_INBOX/tagged.pdf"
  xattr -wx com.apple.ResourceFork 00010203 "$Q/800_INBOX/tagged.pdf"
fi
chmod -R a-w "$Q"; find "$Q" -exec ls -ldn {} + > "$SANDBOX/ro1"
"$RUN" --target "$N" > /dev/null 2>&1
expect_exit 6 "read-only source with one impossible name" "$RUN" import "$Q" --target "$N" --apply
check "that name is in the manifest" grep -rq "not imported (name).*tab?name" "$N/000_SYSTEM/030_CHANGELOG"
find "$Q" -exec ls -ldn {} + > "$SANDBOX/ro2"
check "source: names, sizes, dates and permissions unchanged" cmp -s "$SANDBOX/ro1" "$SANDBOX/ro2"
check "names that differ only in case: both kept" test "$(find "$N" -iname plan.md -exec cat {} + | sort | tr '\n' ' ')" = "one two "
check "permissions kept" test "$(ls -l "$N/800_INBOX/run.sh" | cut -c 1-10)" = "-r-xr-x---"
if [ "$(uname)" = "Darwin" ]; then
  check "extended attribute kept" test "$(xattr -p com.example.note "$N/800_INBOX/tagged.pdf")" = "hello"
  check "resource fork kept" test -n "$(xattr -px com.apple.ResourceFork "$N/800_INBOX/tagged.pdf")"
fi
chmod -R u+w "$Q"

echo "Import: full disk and disconnected drive"
N="$SANDBOX/newmac7"; "$RUN" --target "$N" > /dev/null 2>&1; snapshot "$N" > "$SANDBOX/f1"
mkdir -p "$SANDBOX/full" "$SANDBOX/enospc" "$SANDBOX/unplug"
{ echo '#!/bin/bash'; echo 'echo "Filesystem 1024-blocks Used Available Capacity Mounted"; echo "/dev/x 100 100 0 100% /"'; } > "$SANDBOX/full/df"
{ echo '#!/bin/bash'; echo 'echo half > "$3"; exit 1'; } > "$SANDBOX/enospc/cp"
{ echo '#!/bin/bash'; echo "echo x >> '$SANDBOX/unplug/n'"; echo "if [ \"\$(wc -l < '$SANDBOX/unplug/n')\" -eq 4 ]; then mv '$I' '$I.gone'; exit 1; fi"; echo "exec $(command -v cp) \"\$@\""; } > "$SANDBOX/unplug/cp"
chmod +x "$SANDBOX/full/df" "$SANDBOX/enospc/cp" "$SANDBOX/unplug/cp"
(PATH="$SANDBOX/full:$PATH" "$RUN" import "$I" --target "$N" --apply) > "$OUT" 2>&1
check "too little space: refused" test "$?" -eq 1 -a -n "$(grep "not enough free space" "$OUT")"
snapshot "$N" > "$SANDBOX/f2"; check "before copying anything" cmp -s "$SANDBOX/f1" "$SANDBOX/f2"
(PATH="$SANDBOX/enospc:$PATH" "$RUN" import "$I" --target "$N" --apply) > "$OUT" 2>&1
check "disk fills up while copying: an error" test "$?" -eq 6
check "no half files" test -z "$(find "$N" -maxdepth 1 -name '.bdos-staging*')"
(PATH="$SANDBOX/unplug:$PATH" "$RUN" import "$I" --target "$N" --apply) > "$OUT" 2>&1
check "drive disconnected: stops at once" test "$?" -eq 6 -a "$(grep -c "FAILED" "$OUT")" -eq 0 -a -n "$(grep "disconnected" "$OUT")"
mv "$I.gone" "$I"
expect_exit 5 "reconnected: finishes" "$RUN" import "$I" --target "$N" --apply
NT="$SANDBOX/exttarget"; "$RUN" --target "$NT" > /dev/null 2>&1; rm -f "$SANDBOX/unplug/n"
{ echo '#!/bin/bash'; echo "echo x >> '$SANDBOX/unplug/n'"; echo "if [ \"\$(wc -l < '$SANDBOX/unplug/n')\" -eq 3 ]; then mv '$NT' '$NT.gone'; exit 1; fi"; echo "exec $(command -v cp) \"\$@\""; } > "$SANDBOX/unplug/cp"
(PATH="$SANDBOX/unplug:$PATH" "$RUN" import "$I" --target "$NT" --apply) > "$OUT" 2>&1
check "the drive with the tree is disconnected: stops at once" test "$?" -eq 6 -a "$(grep -c "FAILED" "$OUT")" -eq 0 -a -n "$(grep "no longer there" "$OUT")"
check "and builds nothing in its place" test ! -e "$NT"
mv "$NT.gone" "$NT"; expect_exit 5 "tree reconnected: finishes" "$RUN" import "$I" --target "$NT" --apply
check "tree reconnected: nothing failed" grep -q "0 failed, 0 checksum mismatch" "$OUT"
expect_exit 5 "source and first target still agree" "$RUN" import "$I" --target "$N" --apply
check "with everything in place" grep -q "0 failed, 0 checksum mismatch" "$OUT"

echo "Import: Git repositories and refusals"
if command -v git > /dev/null 2>&1; then
  G="$SANDBOX/gitdrive"; N="$SANDBOX/newmac5"; R="$G/200_PROJECTS/210_REPO"; mkdir -p "$R"
  commit() { git -C "$1" add -A && git -C "$1" -c user.name=t -c user.email=t@example.com commit -qm x; }
  git -C "$R" init -q; echo a > "$R/a"; commit "$R"; git -C "$R" branch feature; git -C "$R" pack-refs --all
  echo stashed > "$R/a"; git -C "$R" -c user.name=t -c user.email=t@example.com stash -q
  echo uncommitted >> "$R/a"; echo new > "$R/untracked"
  gitstate() { git -C "$1" log --all --format=%H; git -C "$1" branch; git -C "$1" stash list; git -C "$1" status --porcelain; git -C "$1" diff; }
  gitstate "$R" > "$SANDBOX/g1"
  "$RUN" --target "$N" > /dev/null 2>&1
  expect_exit 0 "a repository" "$RUN" import "$G" --target "$N" --apply
  gitstate "$N/200_PROJECTS/210_REPO" > "$SANDBOX/g2" 2>&1
  check "history, branches, stash and uncommitted work kept" cmp -s "$SANDBOX/g1" "$SANDBOX/g2"
  check "git fsck finds nothing wrong" git -C "$N/200_PROJECTS/210_REPO" fsck --strict
  expect_exit 0 "again, unchanged" "$RUN" import "$G" --target "$N" --apply
  echo b > "$N/200_PROJECTS/210_REPO/b"; commit "$N/200_PROJECTS/210_REPO"
  expect_exit 5 "newer commits on the Mac: left alone" "$RUN" import "$G" --target "$N" --apply
  check "still intact" test -z "$(git -C "$N/200_PROJECTS/210_REPO" status --porcelain 2>&1)"
fi
if command -v git > /dev/null 2>&1; then
  N="$SANDBOX/newmac8"; "$RUN" --target "$N" > /dev/null 2>&1; cp -Rp "$R" "$N/200_PROJECTS/210_REPO"
  git -C "$R" tag only-on-the-drive; git -C "$N/200_PROJECTS/210_REPO" status > /dev/null 2>&1
  snapshot "$N/200_PROJECTS/210_REPO" > "$SANDBOX/r1"
  expect_exit 5 "something only on the drive's repository: left alone" "$RUN" import "$G" --target "$N" --apply
  snapshot "$N/200_PROJECTS/210_REPO" > "$SANDBOX/r2"; check "nothing was mixed in" cmp -s "$SANDBOX/r1" "$SANDBOX/r2"
  G="$SANDBOX/wtdrive"; mkdir -p "$G/200_PROJECTS/211_TREE"; echo "gitdir: /old/mac/repo/.git/worktrees/x" > "$G/200_PROJECTS/211_TREE/.git"
  N="$SANDBOX/newmac9"; "$RUN" --target "$N" > /dev/null 2>&1
  expect_exit 0 "a linked worktree" "$RUN" import "$G" --target "$N" --apply
  check "is pointed out" grep -q "git worktree repair" "$OUT"
  echo "gitdir: /new/mac/repo/.git/worktrees/x" > "$N/200_PROJECTS/211_TREE/.git"; echo f > "$G/200_PROJECTS/211_TREE/f"
  expect_exit 5 "a repaired worktree is left alone" "$RUN" import "$G" --target "$N" --apply
  check "as a whole" test ! -e "$N/200_PROJECTS/211_TREE/f"
fi

echo "Import: findings of the code review"
K="$SANDBOX/reviewdrive"; mkdir -p "$K/800_INBOX/tagged" "$K/300_PERSONAL/private/deep"; echo doc > "$K/800_INBOX/doc"; mkfifo "$K/800_INBOX/pipe"
echo s > "$K/300_PERSONAL/private/deep/s"; echo t > "$K/800_INBOX/tagged/t"; chmod 700 "$K/300_PERSONAL/private"
if [ "$(uname)" = "Darwin" ]; then
  xattr -wx com.apple.metadata:_kMDItemUserTags 62706C697374 "$K/800_INBOX/tagged"; echo lock > "$K/800_INBOX/locked"; chflags uchg "$K/800_INBOX/locked"
fi
touch -t 201901010000 "$K/300_PERSONAL/private/deep" "$K/300_PERSONAL/private" "$K/800_INBOX/tagged"
N="$SANDBOX/newmac10"; "$RUN" --target "$N" > /dev/null 2>&1; echo mine > "$N/800_INBOX/doc.bdos-part"; mkdir "$N/.bdos-staging.mine"; echo mine > "$N/.bdos-staging.mine/f"
expect_exit 0 "import" "$RUN" import "$K" --target "$N" --apply
check "a file of yours named .bdos-part is kept" test "$(cat "$N/800_INBOX/doc.bdos-part")" = "mine"
check "so is a folder that only looks like staging" test -f "$N/.bdos-staging.mine/f"
check "a pipe is reported" grep -q "800_INBOX/pipe" "$OUT"
check "and in the manifest" grep -rq "not imported (socket, pipe or device).*800_INBOX/pipe" "$N/000_SYSTEM/030_CHANGELOG"
check "folder dates kept" test -n "$(find "$N/300_PERSONAL/private" -maxdepth 0 -mtime +300)" -a -n "$(find "$N/300_PERSONAL/private/deep" -maxdepth 0 -mtime +300)"
check "a private folder stays private" test "$(ls -ld "$N/300_PERSONAL/private" | cut -c 1-10)" = "drwx------"
if [ "$(uname)" = "Darwin" ]; then
  check "folder tags kept" test "$(xattr -px com.apple.metadata:_kMDItemUserTags "$N/800_INBOX/tagged" | tr -d ' \n')" = "62706C697374"
  check "a locked file arrives, still locked" test "$(cat "$N/800_INBOX/locked")" = "lock" -a "$(stat -f %Sf "$N/800_INBOX/locked")" = "uchg"
  chflags uchg "$K/800_INBOX/locked"; chflags nouchg "$K/800_INBOX/locked" "$N/800_INBOX/locked"
fi
mkdir "$SANDBOX/race"
{ echo '#!/bin/bash'; echo "case \"\$2\" in */newmac11/800_INBOX/doc) echo other > \"\$(dirname \"\$2\")/doc\" ;; esac"; echo "exec $(command -v link) \"\$@\""; } > "$SANDBOX/race/link"; chmod +x "$SANDBOX/race/link"
N="$SANDBOX/newmac11"; "$RUN" --target "$N" > /dev/null 2>&1
(PATH="$SANDBOX/race:$PATH" "$RUN" import "$K" --target "$N" --apply) > "$OUT" 2>&1
check "a file that appears at the last moment wins" test "$(cat "$N/800_INBOX/doc")" = "other"
check "and ours goes to review" test "$(cat "$N/800_INBOX/IMPORT_REVIEW/800_INBOX/doc")" = "doc"
{ echo '#!/bin/bash'; echo 'exit 1'; } > "$SANDBOX/race/link"
N="$SANDBOX/newmac12"; "$RUN" --target "$N" > /dev/null 2>&1; snapshot "$N" > "$SANDBOX/h1"
(PATH="$SANDBOX/race:$PATH" "$RUN" import "$K" --target "$N" --apply) > "$OUT" 2>&1
check "a target without hard links is refused" test "$?" -eq 1 -a -n "$(grep "no hard links" "$OUT")"
snapshot "$N" > "$SANDBOX/h2"; check "before anything is copied" cmp -s "$SANDBOX/h1" "$SANDBOX/h2"
if [ "$(uname)" = "Darwin" ] && hdiutil create -quiet -size 40m -fs ExFAT -volname BDOSTEST "$SANDBOX/ex.dmg" > /dev/null 2>&1; then
  mkdir "$SANDBOX/exfat"; hdiutil attach -quiet -nobrowse -mountpoint "$SANDBOX/exfat" "$SANDBOX/ex.dmg"
  "$RUN" --target "$SANDBOX/exfat/tree" > "$OUT" 2>&1; code=$?
  check "real exFAT drive: install works or is refused, no crash" test "$code" -le 1
  if [ "$code" -eq 0 ]; then
    expect_exit 1 "real exFAT drive as target: import refused" "$RUN" import "$K" --target "$SANDBOX/exfat/tree" --apply
    check "nothing arrived there" test ! -e "$SANDBOX/exfat/tree/800_INBOX/doc"
  fi
  mkdir -p "$SANDBOX/exfat/old/800_INBOX"; echo "from exfat" > "$SANDBOX/exfat/old/800_INBOX/note.txt"
  N="$SANDBOX/newmac14"; "$RUN" --target "$N" > /dev/null 2>&1
  expect_exit 0 "real exFAT drive as source: import works" "$RUN" import "$SANDBOX/exfat/old" --target "$N" --apply
  check "with the file" test "$(cat "$N/800_INBOX/note.txt")" = "from exfat"
  "$RUN" --target "$SANDBOX/fromex" > /dev/null 2>&1; echo a > "$SANDBOX/exfat/old/Rechnung Größe.pdf"; cp "$SANDBOX/exfat/old/Rechnung Größe.pdf" "$SANDBOX/exfat/old/x copy.pdf"
  xattr -w com.example.note hi "$SANDBOX/exfat/old/Rechnung Größe.pdf"
  expect_exit 0 "real exFAT drive: collect works" "$RUN" collect "$SANDBOX/exfat/old" --target "$SANDBOX/fromex" --plain --apply
  check "one copy of each, no ._ files" test "$(grep -c "2 copied, 0 already here, 0 to review, 0 failed" "$OUT")" -eq 1 -a -z "$(find "$SANDBOX/fromex" -name '._*')"
  expect_exit 0 "and again" "$RUN" collect "$SANDBOX/exfat/old" --target "$SANDBOX/fromex" --plain --apply
  check "nothing twice" grep -q " 0 to copy" "$OUT"
  hdiutil detach -quiet -force "$SANDBOX/exfat" || true
fi

echo "Only our own staging folders are cleaned up"
N="$SANDBOX/staging"; "$RUN" --target "$N" > /dev/null 2>&1
mkdir -p "$N/.bdos-staging.1.1/f"; printf 'BDOS import staging\nname: .bdos-staging.1.1\nuser: %s\n' "$(id -u)" > "$N/.bdos-staging.1.1/owner"; echo mine > "$N/.bdos-staging.1.1/f/1"
for x in 2.2 3.3; do
  mkdir -p "$N/.bdos-staging.$x/f"; printf 'BDOS import staging\nname: .bdos-staging.%s\nuser: %s\n' "$x" "$(id -u)" > "$N/.bdos-staging.$x/owner"
  printf 'staging\t-\t-\t.bdos-staging.%s\n' "$x" >> "$N/000_SYSTEM/030_CHANGELOG/2020-01-01_000000_import_1.tsv.unfinished"
done
echo mine > "$N/.bdos-staging.2.2/letter"
expect_exit 0 "import next to look-alikes" "$RUN" import "$K" --target "$N" --apply
check "right mark but in no journal: kept" test -f "$N/.bdos-staging.1.1/f/1"
check "holds something else: kept" test -f "$N/.bdos-staging.2.2/letter"
check "really ours: removed" test ! -e "$N/.bdos-staging.3.3"

echo "The root itself"
X="$SANDBOX/rootcheck"; mkdir -p "$X/DDOS/200_PROJECTS" "$X/real" "$X/parent"; echo legacy > "$X/DDOS/old.txt"
ln -s "$X/DDOS" "$X/BDOS"; ln -s "$X/real" "$X/linked"; ln -s "$X/DDOS" "$X/parent/in"; ln -s "$X/nowhere" "$X/dead"; ln -s "$X/real" "$X/parent/ok"
snapshot "$X" > "$SANDBOX/x1"
for c in "install" "install --force" "new-project X" "update-docs" "archive old.txt" "save-projects" "upgrade --apply" "import $K --apply"; do
  # shellcheck disable=SC2086
  expect_exit 1 "root is a link to DDOS: $c" "$RUN" $c --target "$X/BDOS"
done
expect_exit 1 "root is a link to another folder" "$RUN" --target "$X/linked"
check "the real place is named" grep -q -- "--target \".*/real\"" "$OUT"
expect_exit 1 "root is a link that leads nowhere" "$RUN" --target "$X/dead"
expect_exit 1 "a folder above it is a link into DDOS" "$RUN" --target "$X/parent/in/tree"
expect_exit 1 "a folder above it leads nowhere" "$RUN" --target "$X/dead/tree"
expect_exit 1 "status through a link into DDOS" "$RUN" status --target "$X/BDOS"
snapshot "$X" > "$SANDBOX/x2"; check "nothing was created anywhere" cmp -s "$SANDBOX/x1" "$SANDBOX/x2"
expect_exit 0 "a link above it to a normal place is fine" "$RUN" --target "$X/parent/ok/tree"
check "and the real place is used" test -d "$X/real/tree/200_PROJECTS"
expect_exit 1 "import from a link into DDOS" "$RUN" import "$X/BDOS" --target "$X/real/tree"
ln -s "$HOME" "$X/home"; expect_exit 1 "a link to the home folder" "$RUN" --target "$X/home"
expect_exit 1 "Downloads through a link" "$RUN" --target "$X/home/Downloads"

echo "Links inside the tree's own folders"
for d in 000_SYSTEM/030_CHANGELOG 900_ARCHIVE/000_SYSTEM; do
  N="$SANDBOX/inner_${d%%/*}"; "$RUN" --target "$N" > /dev/null 2>&1; rm -rf "${N:?}/$d"; ln -s "$OUTSIDE" "$N/$d"
  for c in "install" "new-project X" "update-docs" "import $K --apply"; do
    # shellcheck disable=SC2086
    expect_exit 1 "$d is a link: ${c%% *} refuses" "$RUN" $c --target "$N"
  done
done
N="$SANDBOX/dangling"; mkdir "$N"; ln -s "$OUTSIDE/README.md" "$N/README.md"; "$RUN" --target "$N" --force > /dev/null 2>&1
check "a README link that leads nowhere is not followed" test "$(ls "$OUTSIDE")" = "keep.md"

echo "Import: leaving folders out, and logins"
SK="$SANDBOX/skipdrive"; mkdir -p "$SK/500_AGENTS/old" "$SK/200_PROJECTS/240_WEB/node_modules/x" "$SK/200_PROJECTS/240_WEB/src/node_modules" "$SK/750_VAULT/03_NOTES" "$SK/odd [x]*"
echo 1 > "$SK/500_AGENTS/old/a"; echo 2 > "$SK/200_PROJECTS/240_WEB/node_modules/x/b"; echo 3 > "$SK/200_PROJECTS/240_WEB/src/node_modules/c"; echo 4 > "$SK/200_PROJECTS/240_WEB/src/app.ts"
echo 5 > "$SK/750_VAULT/03_NOTES/500_AGENTS.md"; echo 6 > "$SK/odd [x]*/d"; echo KEY=1 > "$SK/200_PROJECTS/240_WEB/.env"; echo KEY= > "$SK/200_PROJECTS/240_WEB/.env.example"
echo m > "$SK/750_VAULT/03_NOTES/._lonely"
N="$SANDBOX/skipmac"; "$RUN" --target "$N" > /dev/null 2>&1
expect_exit 0 "plan warns of logins" "$RUN" import "$SK" --target "$N"
check "names the file" grep -q "  200_PROJECTS/240_WEB/.env$" "$OUT"
check "not the example" test -z "$(grep "env.example" "$OUT")"
expect_exit 2 "a folder that is not there" "$RUN" import "$SK" --target "$N" --skip 200_PROJECTS/nope
expect_exit 2 "a folder outside" "$RUN" import "$SK" --target "$N" --skip ../x
expect_exit 0 "leave out three" "$RUN" import "$SK" --skip 500_AGENTS/ --skip node_modules --skip "odd [x]*" --target "$N" --apply
check "the folder is not copied" test ! -e "$N/500_AGENTS/old"
check "nor any with that name" test -z "$(find "$N" -name node_modules)"
check "nor one with odd characters" test ! -e "$N/800_INBOX/FROM_SKIPDRIVE"
check "the rest is" test -f "$N/200_PROJECTS/240_WEB/src/app.ts" -a -f "$N/700_KNOWLEDGE/720_NOTES/500_AGENTS.md" -a -f "$N/700_KNOWLEDGE/720_NOTES/._lonely"
check "and the manifest says so" test "$(cat "$N"/000_SYSTEM/030_CHANGELOG/*_import_*.tsv | grep -c "^left out by --skip")" -eq 3
expect_exit 0 "later without --skip" "$RUN" import "$SK" --target "$N" --apply; check "brings the rest" test -f "$N/500_AGENTS/old/a" -a -f "$N/200_PROJECTS/240_WEB/node_modules/x/b"

echo "Import: killed at every stage"
J="$SANDBOX/killdrive"; mkdir -p "$J/750_VAULT/03_NOTES/sub" "$J/750_VAULT/05_PLAYBOOKS" "$J/000_SYSTEM/04_SOPS" "$J/200_PROJECTS/220_KILL/empty"
for f in 1 2 3 4 5 6; do echo "note $f" > "$J/750_VAULT/03_NOTES/sub/$f.md"; done
echo a > "$J/000_SYSTEM/04_SOPS/x.md"; echo b > "$J/750_VAULT/05_PLAYBOOKS/x.md"; ln -s 1.md "$J/750_VAULT/03_NOTES/sub/link.md"
touch -t 201901010000 "$J/750_VAULT/03_NOTES/sub"
result() { (cd "$1" && find . ! -path './000_SYSTEM/030_CHANGELOG/*' | sort; find . -type f ! -path './000_SYSTEM/030_CHANGELOG/*' ! -name README.md -exec cksum {} + | sort); }
N="$SANDBOX/killref"; "$RUN" --target "$N" > /dev/null 2>&1; "$RUN" import "$J" --target "$N" --apply > /dev/null 2>&1; result "$N" > "$SANDBOX/killref.txt"
hashtool=sha256sum; if command -v shasum > /dev/null 2>&1; then hashtool=shasum; fi
kill_at() { # kill_at <description> <tool> <which call> : kills BDOS when it makes that call
  local dir="$SANDBOX/killat" real; real="$(command -v "$2")"
  rm -rf "$dir"; mkdir "$dir"; N="$SANDBOX/killed"; rm -rf "$N"; "$RUN" --target "$N" > /dev/null 2>&1
  { echo '#!/bin/bash'; echo "echo x >> '$dir/n'"
    echo "if [ \"\$(wc -l < '$dir/n')\" -eq $3 ]; then touch '$dir/hit'; kill -9 \"\$(readlink '$N/.bdos-lock')\"; exit 1; fi"
    echo "exec '$real' \"\$@\""; } > "$dir/$2"
  chmod +x "$dir/$2"
  (PATH="$dir:$PATH" "$RUN" import "$J" --target "$N" --apply) > /dev/null 2>&1
  check "$1: killed there" test -f "$dir/hit" -a -L "$N/.bdos-lock"
  expect_exit 5 "$1: running it again finishes" "$RUN" import "$J" --target "$N" --apply
  result "$N" > "$SANDBOX/killed.txt"
  check "$1: same result as without the interruption" cmp -s "$SANDBOX/killref.txt" "$SANDBOX/killed.txt"
  check "$1: every file is in a manifest" test "$(cat "$N"/000_SYSTEM/030_CHANGELOG/*_import_*.tsv | awk -F'\t' '$1 ~ /^(copied|identical|review)$/ { print $3 }' | sort -u | wc -l)" -eq 8
  check "$1: folder date kept" test -n "$(find "$N/700_KNOWLEDGE/720_NOTES/sub" -maxdepth 0 -mtime +300)"
}
kill_at "while copying" cp 4
kill_at "copied, not yet checked" "$hashtool" 1
kill_at "checked, not yet named" link 2
kill_at "half of the names given" link 6
kill_at "during the last check" stat 4
kill_at "while setting folder dates" touch 1
kill_at "during the last checksums" "$hashtool" 4
kill_at "just before the manifest" mv 1

echo "Two commands at the same time"
N="$SANDBOX/two"; "$RUN" --target "$N" > /dev/null 2>&1; mkdir "$SANDBOX/slow"
{ echo '#!/bin/bash'; echo 'sleep 8'; echo "exec $(command -v cp) \"\$@\""; } > "$SANDBOX/slow/cp"; chmod +x "$SANDBOX/slow/cp"
(PATH="$SANDBOX/slow:$PATH" "$RUN" import "$J" --target "$N" --apply) > "$SANDBOX/two.txt" 2>&1 &
first=$!; tries=0
while [ ! -L "$N/.bdos-lock" ] && [ "$tries" -lt 50 ]; do sleep 0.1; tries=$((tries + 1)); done
expect_exit 1 "a second import is refused" "$RUN" import "$J" --target "$N" --apply
check "and says why" grep -q "another BDOS command" "$OUT"
expect_exit 1 "so is a new project" "$RUN" new-project "Second" --target "$N"
expect_exit 0 "looking is allowed" "$RUN" status --target "$N"
wait "$first"; check "the first one finishes undisturbed" test "$?" -eq 5
result "$N" > "$SANDBOX/two.res"; check "with the right result" cmp -s "$SANDBOX/killref.txt" "$SANDBOX/two.res"
check "the lock is gone" test ! -L "$N/.bdos-lock"
ln -s 999999 "$N/.bdos-lock"
expect_exit 0 "a lock left by a killed command does not block" "$RUN" --target "$N"
check "and is cleared away" test ! -L "$N/.bdos-lock" -a ! -e "$N/.bdos-lock.cleanup"
mkdir "$N/.bdos-lock"; expect_exit 1 "something else with that name is not touched" "$RUN" --target "$N"; rmdir "$N/.bdos-lock"
names="$SANDBOX/names"; "$RUN" --target "$names" > /dev/null 2>&1
ln -s 999999 "$names/.bdos-lock" # all of them find a dead lock first
for p in A B C D E F; do ("$RUN" new-project "Race $p" --target "$names" > "$SANDBOX/race_$p.txt" 2>&1 || echo "exit $?" >> "$SANDBOX/race_$p.txt") & done; wait
grep -h -E "ERROR|exit" "$SANDBOX"/race_?.txt
check "simultaneous new projects are all created" test "$(find "$names/200_PROJECTS" -name '*_RACE_*' | wc -l)" -eq 6
check "and never share a number" test -z "$(find "$names/200_PROJECTS" -mindepth 1 -maxdepth 1 -type d | sed 's|.*/||; s|_.*||' | sort | uniq -d)"

echo "Import leaves the standard folders usable"
Z="$SANDBOX/strictdrive"; mkdir -p "$Z/700_KNOWLEDGE/720_NOTES/mine" "$Z/300_PERSONAL/320_HEALTH"; echo n > "$Z/700_KNOWLEDGE/720_NOTES/mine/n"; echo h > "$Z/300_PERSONAL/320_HEALTH/h"
chmod 500 "$Z/700_KNOWLEDGE/720_NOTES/mine" "$Z/700_KNOWLEDGE/720_NOTES" "$Z/300_PERSONAL/320_HEALTH"; touch -t 201901010000 "$Z/300_PERSONAL/320_HEALTH"
N="$SANDBOX/newmac13"; "$RUN" --target "$N" > /dev/null 2>&1
modes() { (cd "$N" && find . -mindepth 1 -maxdepth 2 -type d ! -path './900_ARCHIVE/*' ! -path './800_INBOX/*' -exec ls -ldn {} + | awk '{ print $1, $3, $4, $NF }' | sort -k 4); }
modes > "$SANDBOX/m1"; expect_exit 0 "import from very strict folders" "$RUN" import "$Z" --target "$N" --apply; modes > "$SANDBOX/m2"
check "permissions of standard folders unchanged" cmp -s "$SANDBOX/m1" "$SANDBOX/m2"
check "their dates are not turned back" test -z "$(find "$N/300_PERSONAL/320_HEALTH" -maxdepth 0 -mtime +300)"
check "new folders stay writable for you, private for others" test "$(ls -ld "$N/700_KNOWLEDGE/720_NOTES/mine" | cut -c 1-10)" = "drwx------"
expect_exit 0 "maintenance still works" "$RUN" verify --target "$N" --strict
chmod -R u+w "$Z"

echo "The private project list"
Y="$SANDBOX/lists"; mkdir -p "$Y/tool"; cp "$RUN" "$Y/tool/bdos.sh"; N="$Y/tree"
expect_exit 0 "install without any list" "$Y/tool/bdos.sh" --target "$N"
check "no projects, no list invented" test -z "$(ls "$N/200_PROJECTS")" -a ! -e "$Y/tool/BDOS_PROJECTS.txt"
printf '201_ONE\n202_TWO\n' > "$Y/tool/BDOS_PROJECTS.txt"; "$Y/tool/bdos.sh" --target "$N" > /dev/null 2>&1
check "the tree keeps a copy" cmp -s "$Y/tool/BDOS_PROJECTS.txt" "$N/000_SYSTEM/BDOS_PROJECTS.txt"
rm "$Y/tool/BDOS_PROJECTS.txt"; rmdir "$N/200_PROJECTS/202_TWO"
expect_exit 0 "list lost, for example by switching branches" "$Y/tool/bdos.sh" --target "$N"
check "projects come from the copy" test -d "$N/200_PROJECTS/202_TWO"
"$Y/tool/bdos.sh" new-project Three --target "$N" > /dev/null 2>&1
check "new projects are still recorded" grep -q "^203_THREE" "$N/000_SYSTEM/BDOS_PROJECTS.txt"

echo "Look"
LK="$SANDBOX/look here"; BDOS_PRETTY=1 "$Y/tool/bdos.sh" --target "$LK" --no-projects > "$OUT" 2>&1
check "paths are shown short and whole" grep -q "[^/\"]AGENTS.md$" "$OUT"
check "no stray quotes or slashes" test -z "$(grep -E 'created|wrote' "$OUT" | grep -E '"|//')"
"$Y/tool/bdos.sh" status --target "$N" > "$OUT" 2>&1; check "plain text in a pipe" test -z "$(LC_ALL=C tr -d '\11\12\15\40-\176' < "$OUT")"
BDOS_PRETTY=1 "$Y/tool/bdos.sh" status --target "$N" > "$OUT" 2>&1; check "colour in a terminal" grep -q "$(printf '\033')\[1m" "$OUT"
BDOS_PRETTY=1 "$Y/tool/bdos.sh" status --target "$N" --plain > "$OUT" 2>&1; check "--plain switches it off" test -z "$(grep "$(printf '\033')" "$OUT")"
for c in status verify --help "import $J" "new-project Pretty" "archive 200_PROJECTS/202_TWO"; do
  # shellcheck disable=SC2086
  BDOS_PRETTY=1 "$Y/tool/bdos.sh" $c --target "$N" > "$OUT" 2>&1; check "pretty: ${c%% *}" test "$?" -eq 0 -a -s "$OUT"
done

expect_exit 1 "source inside the target" "$RUN" import "$N/200_PROJECTS" --target "$N"
expect_exit 1 "target inside the source" "$RUN" import "$SANDBOX" --target "$N"
expect_exit 1 "missing source" "$RUN" import "$SANDBOX/nope" --target "$N"
expect_exit 2 "import without a source" "$RUN" import

echo "Project templates"
mkdir "$SANDBOX/ttool"; cp "$RUN" "$SANDBOX/ttool/"; TR="$SANDBOX/ttool/bdos.sh" # no project list, so numbers start at 201
T="$SANDBOX/templates"; "$TR" --target "$T" --no-projects > /dev/null 2>&1; PZ="$T/200_PROJECTS"
for k in basic software content business; do
  expect_exit 0 "new project: $k" "$TR" new-project "T $k" --template "$k" --target "$T" --no-projects
done
check "basic is small" test "$(ls -A "$PZ/201_T_BASIC" | wc -l)" -eq 2
for f in PROJECT.md TASKS.md DECISIONS.md HANDOVER.md AGENTS.md CLAUDE.md; do check "software has $f" test -s "$PZ/202_T_SOFTWARE/$f"; done
check "name and date are filled in" test -z "$(grep -rl "{{" "$PZ")" -a -n "$(grep "202_T_SOFTWARE" "$PZ/202_T_SOFTWARE/PROJECT.md")"
check "project rules point to the root rules" grep -q "BDOS root come first" "$PZ/202_T_SOFTWARE/AGENTS.md"
check "CLAUDE.md loads them" grep -qx "@AGENTS.md" "$PZ/202_T_SOFTWARE/CLAUDE.md"
check "content has its steps in order" test "$(find "$PZ/203_T_CONTENT" -mindepth 1 -type d | wc -l)" -eq 4
"$TR" new-project Bare --target "$T" --no-projects > /dev/null 2>&1; check "without a template a project stays bare" test -z "$(ls -A "$PZ/205_BARE")"
expect_exit 2 "an unknown template" "$TR" new-project Odd --template nope --target "$T" --no-projects
check "creates nothing" test ! -e "$PZ/206_ODD"
echo "my tasks" > "$PZ/205_BARE/TASKS.md"
expect_exit 0 "add a template to an existing project" "$TR" template 205_BARE software --target "$T"
check "your file is kept" test "$(cat "$PZ/205_BARE/TASKS.md")" = "my tasks"
check "the rest is added" test -s "$PZ/205_BARE/HANDOVER.md"
snapshot "$PZ" > "$SANDBOX/t1"; "$TR" new-project Dry --template software --dry-run --target "$T" --no-projects > /dev/null 2>&1; snapshot "$PZ" > "$SANDBOX/t2"
check "dry run creates nothing" cmp -s "$SANDBOX/t1" "$SANDBOX/t2"
own="$T/400_ASSETS/440_TEMPLATES/PROJECT_PODCAST"; mkdir -p "$own/Episodes"; echo "Show: {{PROJECT}}" > "$own/show.md"; printf 'x{{PROJECT}}' > "$own/logo.bin"
expect_exit 0 "a template of your own" "$TR" new-project "Talk" --template podcast --target "$T" --no-projects
check "is copied and filled in" test "$(cat "$PZ/206_TALK/show.md")" = "Show: 206_TALK" -a -d "$PZ/206_TALK/Episodes"
check "other files are not altered" cmp -s "$own/logo.bin" "$PZ/206_TALK/logo.bin"
ln -s "$OUTSIDE" "$PZ/207_LINK"; expect_exit 1 "a linked project is refused" "$TR" template 207_LINK software --target "$T"
check "nothing arrived outside" test "$(ls "$OUTSIDE")" = "keep.md"
expect_exit 2 "template without a name" "$TR" template 205_BARE

echo "Setup"
M="$SANDBOX/mac"; mkdir "$M"; E="$SANDBOX/setuptree"; "$RUN" --target "$E" > /dev/null 2>&1
fake() { { echo '#!/bin/bash'; echo "$2"; } > "$M/$1"; chmod +x "$M/$1"; }
fake uname 'echo Darwin'; fake sw_vers 'echo 26.2'; fake fdesetup 'echo "FileVault is On."'; fake tmutil 'echo "Name : Backup"'; fake xcode-select 'echo /tools'
fake brew "echo \"\$*\" >> '$M/calls'; if [ \"\$2\" = check ]; then [ -f '$M/done' ]; exit; fi; touch '$M/done'"
fake df 'echo x; echo "/dev/x 1 1 104857600 1% /"'
printf 'cask "firefox"\nbrew "ripgrep"\n' > "$M/Brewfile"
# shellcheck disable=SC2120
mac() { PATH="$M:$PATH" "$RUN" setup --target "$E" --brewfile "$M/Brewfile" "$@"; }
snapshot "$E" > "$SANDBOX/e1"; expect_exit 0 "check only" mac
check "finds the apps to install" grep -q "todo  Apps .*not all 2" "$OUT"
check "installs nothing without --apply" test ! -e "$M/done"
snapshot "$E" > "$SANDBOX/e2"; check "and changes nothing" cmp -s "$SANDBOX/e1" "$SANDBOX/e2"
expect_exit 0 "with --apply" mac --apply; check "installs from the Brewfile" test -e "$M/done"
expect_exit 0 "a second time" mac --apply; check "finds nothing to do" grep -q "This Mac is ready" "$OUT"
check "installed only once" test "$(grep -c "^bundle --file" "$M/calls")" -eq 1
fake fdesetup 'echo "FileVault is Off."'; fake tmutil 'echo "tmutil: No destinations configured."'; fake xcode-select 'exit 2'
mac > "$OUT" 2>&1; check "points out what is missing" test "$(grep -c "^  todo" "$OUT")" -eq 3
expect_exit 1 "a Brewfile that is not there" "$RUN" setup --target "$E" --brewfile "$M/none"
fake fdesetup 'echo "FileVault is On."'; rm -f "$M/calls" "$M/done"
brewline() { printf 'brew "git"\n%s\n' "$1" > "$M/Brewfile"; rm -f "$M/calls"; mac > "$OUT" 2>&1; }
for l in 'system "touch /tmp/x"' 'brew "a#{`id`}"' 'brew "x"; system("id")' '`id`' 'brew "x", postinstall: "rm -rf ~"' 'puts 1' 'brew ENV["X"]' 'brew "x" if system "id"' 'cask_args appdir: `id`' 'eval "1"'; do
  brewline "$l"; check "Brewfile with code is not run: $l" test ! -e "$M/calls" -a -n "$(grep "line 2: " "$OUT")"
done
for l in '# comment `id`' 'cask "firefox", args: { appdir: "/Applications" }' 'brew "mysql", restart_service: :changed, link: true, args: ["with-x", "y"]' 'mas "Magnet: a & b (c)", id: 441258766' 'vscode "a.b-c"' 'tap "x/y", "https://example.com/y.git"' 'cask_args appdir: "~/Applications", require_sha: true' "brew 'ripgrep' # fast"; do
  brewline "$l"; check "plain entry accepted: $l" test -e "$M/calls"
done
expect_exit 0 "before BDOS is installed" "$RUN" setup --target "$SANDBOX/notyet"
check "creates nothing" test ! -e "$SANDBOX/notyet"

echo "Inbox suggestions"
Q="$SANDBOX/inboxtree"; "$TR" --target "$Q" > /dev/null 2>&1; "$TR" new-project "Garden Plan" --target "$Q" --no-projects > /dev/null 2>&1; IN="$Q/800_INBOX"
echo r > "$IN/2025-03-01_Rechnung_Telekom.pdf"; echo p > "$IN/Gehaltsabrechnung 20241130.pdf"; echo s > "$IN/Steuererklärung.pdf"; touch -t 202302010000 "$IN/Steuererklärung.pdf"
echo g > "$IN/garden-plan sketch.png"; echo f > "$IN/Nice.otf"; echo u > "$IN/scan0001.pdf"; echo l > "$IN/letter.pdf"; echo m > "$IN/mixed.pdf"
echo t > "$IN/Rechnung garden plan 2026.pdf"; mkdir "$IN/FROM_DRIVE" "$IN/Bordkarten"; ln -s "$OUTSIDE" "$IN/Rechnung_link"; echo b > "$IN/Bordkarte.pdf"; touch "$IN/.DS_Store"
mkdir "$SANDBOX/spot"; { echo '#!/bin/bash'; echo "case \"\$3\" in *krankenkasse*) echo '$IN/letter.pdf'; echo '$IN/mixed.pdf' ;; *mietvertrag*) echo '$IN/mixed.pdf' ;; esac"; } > "$SANDBOX/spot/mdfind"; chmod +x "$SANDBOX/spot/mdfind"
inbox() { PATH="$SANDBOX/spot:$PATH" "$TR" inbox --target "$Q" "$@"; }
echo n > "$IN/new scan.pdf"; echo n > "$IN/photo.jpg"
{ echo '#!/bin/bash'; echo "echo '    kMDItemKind = x;'; case \"\$3\" in *'new scan.pdf') echo '    kMDItemTextContent = \"Ihr\\nMietvertrag vom Montag\";' ;; *photo.jpg) echo '    kMDItemTextContent = \"Reisepass\";' ;; esac"; } > "$SANDBOX/spot/mdimport"; chmod +x "$SANDBOX/spot/mdimport"
snapshot "$Q" > "$SANDBOX/q1"; expect_exit 0 "suggest" inbox --plain; snapshot "$Q" > "$SANDBOX/q2"
check "suggesting moves nothing" cmp -s "$SANDBOX/q1" "$SANDBOX/q2"
says() { check "$1" grep -qF -- "$2" "$OUT"; }
says "invoice, year from the name" "2025-03-01_Rechnung_Telekom.pdf  ->  600_FINANCE/620_INVOICES/2025"
says "payslip, year from a compact date" "Gehaltsabrechnung 20241130.pdf  ->  600_FINANCE/640_STATEMENTS/2024"
says "umlaut, year from the file" "Steuererklärung.pdf  ->  600_FINANCE/650_TAX/2023"
says "project by name" "garden-plan sketch.png  ->  200_PROJECTS/201_GARDEN_PLAN"
says "money before project" "Rechnung garden plan 2026.pdf  ->  600_FINANCE/620_INVOICES/2026"
says "a font" "Nice.otf  ->  400_ASSETS/430_FONTS"
says "by its text" "letter.pdf  ->  300_PERSONAL/320_HEALTH  (text: krankenkasse)"
says "a new file Spotlight has not indexed is read directly" "new scan.pdf  ->  300_PERSONAL/330_HOME  (text: mietvertrag)"
says "pictures are not read" "photo.jpg  ->  ?"
says "text that fits two places is unsure" "mixed.pdf  ->  ?"
says "unknown is unsure" "scan0001.pdf  ->  ?"
says "an import folder is left to you" "FROM_DRIVE  ->  ?"
says "a link is left to you" "Rechnung_link  ->  ?"
rm "$IN/new scan.pdf" "$IN/photo.jpg"; echo z > "$IN/scan0001.pdf"
# Asked in this order: 2025.., Bordkarte.pdf, Bordkarten, FROM_DRIVE, Gehalts.., Nice.otf, then stop
printf 'y\n\n\n\n800_INBOX\n../x\n600_FINANCE/650_TAX/\nq\n' > "$SANDBOX/answers"
inbox --apply < "$SANDBOX/answers" > "$OUT" 2>&1; check "answering" test "$?" -eq 0
check "yes moves it" test "$(cat "$Q/600_FINANCE/620_INVOICES/2025/2025-03-01_Rechnung_Telekom.pdf" 2>/dev/null)" = "r" -a ! -e "$IN/2025-03-01_Rechnung_Telekom.pdf"
check "Enter leaves it" test -f "$IN/Bordkarte.pdf"
check "after two wrong folders, the typed one is used" test "$(find "$Q/600_FINANCE/650_TAX" -maxdepth 1 -type f | wc -l)" -eq 1
check "q stops" test -f "$IN/scan0001.pdf" -a -f "$IN/letter.pdf"
check "saying yes to everything ends, and moves only suggestions" test "$(yes y | PATH="$SANDBOX/spot:$PATH" "$TR" inbox --apply --target "$Q" 2>&1 | grep -c "Left in the inbox")" -ge 1 -a -f "$IN/scan0001.pdf"
check "moves are logged" grep -rq "Moved: 800_INBOX/2025-03-01_Rechnung" "$Q/000_SYSTEM/030_CHANGELOG"
inbox --apply < /dev/null > "$OUT" 2>&1; check "without answers nothing moves" test "$?" -eq 0 -a -n "$(grep "0 moved" "$OUT")"
rm -rf "${IN:?}"/*; echo new > "$IN/Rechnung 2025.pdf"; echo old > "$Q/600_FINANCE/620_INVOICES/2025/Rechnung 2025.pdf"
echo y | inbox --apply > "$OUT" 2>&1; check "never replaces a file" test "$(cat "$Q/600_FINANCE/620_INVOICES/2025/Rechnung 2025.pdf")" = "old" -a -f "$IN/Rechnung 2025.pdf"
rm "$IN/Rechnung 2025.pdf"; echo x > "$IN/Telekom brief.pdf"; echo x > "$IN/evil.pdf"; echo x > "$IN/Quittung 2025.pdf"
printf '# mine\nTelekom, vodafone | 300_PERSONAL/330_HOME\nevil|../../outside\nevil|/etc\nquittung|900_ARCHIVE\n' > "$Q/000_SYSTEM/010_RULES/INBOX_RULES.txt"
expect_exit 0 "with rules of your own" inbox --plain
says "your rule works" "Telekom brief.pdf  ->  300_PERSONAL/330_HOME"
says "a rule that leads outside is ignored" "evil.pdf  ->  ?"
says "yours come before the built-in ones" "Quittung 2025.pdf  ->  900_ARCHIVE"
rm -rf "$Q/300_PERSONAL/330_HOME"; ln -s "$OUTSIDE" "$Q/300_PERSONAL/330_HOME"; printf '\n\ny\n' | inbox --apply > "$OUT" 2>&1
check "a linked destination is refused" test -f "$IN/Telekom brief.pdf" -a "$(ls "$OUTSIDE")" = "keep.md"
rm -rf "${IN:?}"/*; expect_exit 0 "an empty inbox" inbox --plain; says "says so" "inbox is empty"

echo "Status overview"
V2="$SANDBOX/overview"; "$TR" --target "$V2" > /dev/null 2>&1; "$TR" new-project Shop --template software --target "$V2" --no-projects > /dev/null 2>&1; "$TR" new-project Plain --target "$V2" --no-projects > /dev/null 2>&1
printf '## Now\n- [ ] one\n- [x] done\n  - [ ] two\n- [ ]\n' > "$V2/200_PROJECTS/201_SHOP/TASKS.md"
mkdir "$SANDBOX/tm" "$SANDBOX/FSM-TEST"; tm() { { echo '#!/bin/bash'; echo "$1"; } > "$SANDBOX/tm/tmutil"; chmod +x "$SANDBOX/tm/tmutil"; }
over() { PATH="$SANDBOX/tm:$PATH" BDOS_DRIVE="$SANDBOX/FSM-TEST" "$TR" status --target "$V2" --plain; }
tm "echo /Volumes/.timemachine/x/$(date +%Y-%m-%d)-101500.backup/$(date +%Y-%m-%d)-101500.backup"
snapshot "$V2" > "$SANDBOX/v1"; expect_exit 0 "overview" over; snapshot "$V2" > "$SANDBOX/v2"; check "changes nothing" cmp -s "$SANDBOX/v1" "$SANDBOX/v2"
says "backup of today" "Backup     last one on $(date +%Y-%m-%d)"
says "drive" "FSM-TEST is connected"
says "agent rules" "Rules      up to date"
says "open tasks and handover" "2 open task(s), handover $(date +%Y-%m-%d)"
check "a bare project is not listed" test -z "$(grep "202_PLAIN" "$OUT")"
tm 'echo /x/2020-02-28-101500.backup'; expect_exit 0 "an old backup" over; says "is pointed out" "days ago. Run: tmutil startbackup"
tm 'if [ "$1" = destinationinfo ]; then echo "Name : B"; else exit 1; fi'; expect_exit 0 "macOS does not tell" over; says "said honestly" "not readable from here"
rm "$V2/AGENTS.md"; expect_exit 0 "rules missing" over; says "with the command that fixes it" "Run: ./bdos.sh update-docs"

echo "Drive comparison"
H="$SANDBOX/cmpmac"; O2="$SANDBOX/CMP-DRIVE"; "$TR" --target "$H" > /dev/null 2>&1
mkdir -p "$O2/750_VAULT/03_NOTES" "$O2/200_PROJECTS/230_REPO/.git" "$O2/600_FINANCE/03_INVOICES"
echo same > "$O2/750_VAULT/03_NOTES/same.md"; cp -p "$O2/750_VAULT/03_NOTES/same.md" "$H/700_KNOWLEDGE/720_NOTES/same.md"
echo x > "$O2/200_PROJECTS/230_REPO/.git/x"
drv() { "$TR" drive "$O2" --target "$H" --plain "$@"; }
rm -f "$H/README.md" "$H/AGENTS.md" "$H/CLAUDE.md"
expect_exit 0 "an old v1 drive that matches" drv; says "says so" "Both sides match"
echo "only there" > "$O2/600_FINANCE/03_INVOICES/a.pdf"; echo "only here" > "$H/800_INBOX/b.txt"
echo long > "$O2/750_VAULT/03_NOTES/d.md"; echo longer > "$H/700_KNOWLEDGE/720_NOTES/d.md"
echo AAAA > "$O2/750_VAULT/03_NOTES/u.md"; echo BBBB > "$H/700_KNOWLEDGE/720_NOTES/u.md"; touch -t 202001010000 "$H/700_KNOWLEDGE/720_NOTES/u.md"
echo CCCC > "$O2/750_VAULT/03_NOTES/v.md"; echo CCCC > "$H/700_KNOWLEDGE/720_NOTES/v.md"; touch -t 202001010000 "$H/700_KNOWLEDGE/720_NOTES/v.md"
{ snapshot "$H"; snapshot "$O2"; } > "$SANDBOX/c1"; expect_exit 5 "differences" drv
says "are counted" "1 the same, 1 only on the drive, 1 only here, 1 different, 2 to check."
says "are named by their place here" "  600_FINANCE/620_INVOICES/a.pdf"
expect_exit 5 "with --full" drv --full; says "contents decide" "2 the same, 1 only on the drive, 1 only here, 2 different, 0 to check."
{ snapshot "$H"; snapshot "$O2"; } > "$SANDBOX/c2"; check "neither side is changed" cmp -s "$SANDBOX/c1" "$SANDBOX/c2"
H2="$SANDBOX/CMP-COPY"; cp -Rp "$H" "$H2"; "$TR" update-docs --target "$H" > /dev/null 2>&1
expect_exit 0 "a v2 copy that matches" "$TR" drive "$H2" --target "$H" --plain
expect_exit 1 "no drive" "$TR" drive "$SANDBOX/nodrive" --target "$H"; says "asks whether it is connected" "Is the drive connected"

echo "Duplicates"
expect_exit 0 "none" "$TR" duplicates --target "$O2" --plain; says "says so" "No two files"
U2="$SANDBOX/dup"; "$TR" --target "$U2" > /dev/null 2>&1; mkdir -p "$U2/800_INBOX/node_modules"
printf '%02000d' 7 > "$U2/800_INBOX/big one.bin"; cp "$U2/800_INBOX/big one.bin" "$U2/700_KNOWLEDGE/Kopie ü.bin"; cp "$U2/800_INBOX/big one.bin" "$U2/800_INBOX/node_modules/c.bin"
printf '%02000d' 8 > "$U2/800_INBOX/other.bin"; echo a > "$U2/800_INBOX/s1"; echo a > "$U2/800_INBOX/s2"; echo a > "$U2/800_INBOX/s3"; : > "$U2/800_INBOX/e1"; : > "$U2/800_INBOX/e2"
snapshot "$U2" > "$SANDBOX/d1x"; expect_exit 0 "find them" "$TR" duplicates --target "$U2" --plain; snapshot "$U2" > "$SANDBOX/d2x"
check "delete nothing" cmp -s "$SANDBOX/d1x" "$SANDBOX/d2x"
says "two groups" "2 group(s) of equal files"
says "umlauts and spaces" "  700_KNOWLEDGE/Kopie ü.bin"
check "same size is not enough" test -z "$(grep "other.bin" "$OUT")"
check "caches and empty files are left out" test -z "$(grep -E "node_modules|/e1" "$OUT")"
check "largest first" test "$(grep -n "big one" "$OUT" | cut -d: -f1)" -lt "$(grep -n "INBOX/s1" "$OUT" | cut -d: -f1)"

echo "Search"
F="$SANDBOX/find"; "$TR" --target "$F" > /dev/null 2>&1; echo "The Boiler needs service" > "$F/700_KNOWLEDGE/720_NOTES/house.md"; echo x > "$F/300_PERSONAL/330_HOME/Boiler manual.pdf"; echo x > "$F/600_FINANCE/620_INVOICES/scan.pdf"; mkdir -p "$F/800_INBOX/.git"; echo boiler > "$F/800_INBOX/.git/boiler.md"
mkdir "$SANDBOX/spot2"; { echo '#!/bin/bash'; echo "case \"\$3\" in kMDItemTextContent*service*) ;; kMDItemTextContent*) echo '$(cd "$F" && pwd -P)/600_FINANCE/620_INVOICES/scan.pdf'; echo '/elsewhere/secret.pdf' ;; esac"; } > "$SANDBOX/spot2/mdfind"; chmod +x "$SANDBOX/spot2/mdfind"
look() { PATH="$SANDBOX/spot2:$PATH" "$TR" search "$@" --target "$F" --plain; }
expect_exit 0 "search" look BOILER; says "by name" "  300_PERSONAL/330_HOME/Boiler manual.pdf"; says "in a note" "  700_KNOWLEDGE/720_NOTES/house.md"; says "in a PDF, through Spotlight" "  600_FINANCE/620_INVOICES/scan.pdf"
says "each once" "1 by name, 2 by text."
check "nothing from outside, nothing from .git" test -z "$(grep -E "secret|\.git" "$OUT")"
expect_exit 0 "two words" look service boiler; says "both have to be there" "0 by name, 1 by text."
expect_exit 0 "nothing there" look zebra; expect_exit 0 "odd characters" look '*"[\' ; says "are no problem" "Nothing found"; says "and the limit is named" "document(s) was NOT searched"
mkdir "$SANDBOX/spotoff"; printf '#!/bin/bash\n' > "$SANDBOX/spotoff/mdfind"; printf '#!/bin/bash\necho "/x:"; echo "	Indexing disabled."\n' > "$SANDBOX/spotoff/mdutil"; chmod +x "$SANDBOX/spotoff"/*
off() { PATH="$SANDBOX/spotoff:$PATH" "$TR" search "$@" --target "$F" --plain; }
expect_exit 0 "Spotlight off" off zebra; says "nothing found is not claimed for documents" "2 PDF, Word and other document(s) was NOT searched: Spotlight is off"
expect_exit 0 "names and notes without Spotlight" off boiler; says "are still found" "1 by name, 1 by text."
printf '#!/bin/bash\necho "/x:"; echo "	Indexing enabled."\n' > "$SANDBOX/spotoff/mdutil"
expect_exit 0 "new documents" off zebra; says "are pointed out" "2 document(s) arrived in the last 10 minutes"
expect_exit 2 "search without a word" "$TR" search

echo "Agent rules check"
A2="$SANDBOX/agentcheck"; "$TR" --target "$A2" > /dev/null 2>&1; for x in Good Lonely Old Bare; do "$TR" new-project "$x" --target "$A2" --no-projects > /dev/null 2>&1; done
"$TR" template 201_GOOD software --target "$A2" > /dev/null 2>&1; echo rules > "$A2/200_PROJECTS/202_LONELY/CLAUDE.md"; echo rules > "$A2/200_PROJECTS/203_OLD/AGENTS.md"; echo mine > "$A2/200_PROJECTS/203_OLD/CLAUDE.md"
mkdir "$SANDBOX/bin2"; printf '#!/bin/bash\n' > "$SANDBOX/bin2/claude"; chmod +x "$SANDBOX/bin2/claude"
ag() { PATH="$SANDBOX/bin2:$PATH" "$TR" agents --target "$A2" --plain; }
expect_exit 0 "check" ag; says "a project in order" "201_GOOD       rules in place"; says "only a CLAUDE.md" "202_LONELY     has only a CLAUDE.md"; says "a CLAUDE.md that hides the rules" "203_OLD        its CLAUDE.md does not load"
says "projects without rules" "1 project(s) without rules"; says "Claude Code without the ask list" "not told to ask before Bash(rm *), Bash(mv *), Bash(git push *)"
mkdir -p "$HOME/.claude"; echo '{ "permissions": { "ask": ["Bash(rm *)", "Bash(mv *)", "Bash(git push *)"] } }' > "$HOME/.claude/settings.json"
expect_exit 0 "with the ask list" ag; says "is seen" "settings.json names rm, mv and git push"; rm -r "$HOME/.claude"
rm "$A2/CLAUDE.md"; expect_exit 0 "root rules missing" ag; says "with the fix" "CLAUDE.md      missing. Run: ./bdos.sh update-docs"

mkdir -p "$HOME/.hermes" "$A2/500_AGENTS/590_TO_DELETE"; head -c 3000000 /dev/zero > "$HOME/.hermes/big"
ag > "$OUT" 2>&1; says "agents: shows the space of hidden folders" "3 MB  "
AGENT_SPACE_LIMIT_MB=2 ag > "$OUT" 2>&1; says "and points out a large one" "has become large"; rm -rf "$HOME/.hermes"
check "the rules for shared work are in AGENTS.md" grep -q "580_SHARED/TEMP" "$B/AGENTS.md"

echo "Collect: one copy of each file from a messy drive"
CS="$SANDBOX/BATIS"; CT="$SANDBOX/collected"; "$TR" --target "$CT" > /dev/null 2>&1; "$TR" new-project "Garden Plan" --target "$CT" --no-projects > /dev/null 2>&1
mkdir -p "$CS/Desktop" "$CS/backup old/Desktop" "$CS/Rechnungen/alt" "$CS/Fotos" "$CS/SSD/600_FINANCE/04_RECEIPTS/2024" "$CS/SSD/001_PERSONAL/02_HEALTH" "$CS/code/app/src" "$CS/code/app/node_modules/x" "$CS/Garden Plan/design" "$CS/.hidden" "$CS/My.app/Contents" "$CS/skipme"
echo inv > "$CS/Desktop/Rechnung Telekom 01.03.2025.pdf"
cp "$CS/Desktop/Rechnung Telekom 01.03.2025.pdf" "$CS/backup old/Desktop/Rechnung Telekom 01.03.2025.pdf"
cp "$CS/Desktop/Rechnung Telekom 01.03.2025.pdf" "$CS/Desktop/Rechnung Telekom 01.03.2025 copy.pdf"; cp "$CS/Desktop/Rechnung Telekom 01.03.2025.pdf" "$CS/Desktop/Rechnung Telekom (1).pdf"
echo nvi > "$CS/Desktop/same size.pdf"; echo s1 > "$CS/Rechnungen/alt/Strom 2024.pdf"; echo i1 > "$CS/Fotos/IMG_1.JPG"; echo i2 > "$CS/Desktop/IMG_1.jpg"; echo sc > "$CS/Desktop/scan 0001.pdf"
echo rr > "$CS/SSD/600_FINANCE/04_RECEIPTS/2024/bon 1.pdf"; echo hh > "$CS/SSD/001_PERSONAL/02_HEALTH/Größe.pdf"; echo d > "$CS/Garden Plan/design/logo.png"; echo no > "$CS/Desktop/Rechnung Kunde 1202503011.pdf"
echo '{}' > "$CS/code/app/package.json"; echo s > "$CS/code/app/src/i.ts"; echo n > "$CS/code/app/node_modules/x/i.js"; echo h > "$CS/.hidden/h"; echo z > "$CS/My.app/Contents/z"; : > "$CS/Desktop/empty.txt"; echo sk > "$CS/skipme/s.pdf"; echo t > "$CS/Fotos/Thumbs.db"; printf "\0\5\26\7" > "$CS/Fotos/._IMG_1.JPG"; echo ds > "$CS/Fotos/.DS_Store"; echo nd > "$CS/Desktop/Rechnung 31.02.2024.pdf"
if [ "$(uname)" = "Darwin" ]; then xattr -wx com.apple.metadata:_kMDItemUserTags 62706C697374 "$CS/Rechnungen/alt/Strom 2024.pdf"; fi; touch -t 201905060708 "$CS/Rechnungen/alt/Strom 2024.pdf"
mkdir -p "$CS/old/000_SYSTEM/010_RULES"; echo "x|600_FINANCE" > "$CS/old/000_SYSTEM/010_RULES/INBOX_RULES.txt"; echo "{ }" > "$CS/Desktop/package.json"
col() { "$TR" collect "$CS" --skip skipme --target "$CT" --plain "$@"; }
snapshot "$CT" > "$SANDBOX/k1"; find "$CS" -exec ls -ldn {} + > "$SANDBOX/k3"
expect_exit 0 "plan" col --list; snapshot "$CT" > "$SANDBOX/k2"; check "copies nothing" cmp -s "$SANDBOX/k1" "$SANDBOX/k2"
says "three extra copies found" "12 to copy, 3 extra copies, 0 already here, 1 empty."
says "projects and apps are not taken apart" "  code/app  (3 files)"
says "nor is an old BDOS system folder" "  old/000_SYSTEM  (1 files)"
expect_exit 0 "copy" col --apply
says "all of it checked" "12 copied, 0 already here, 0 to review, 0 failed, 0 checksum mismatch(es)."
at() { check "$1" test "$(cat "$CT/$2" 2>/dev/null)" = "$3"; }
at "invoice: clean name with its date in front" "600_FINANCE/620_INVOICES/2025/2025-03-01_Rechnung-Telekom.pdf" inv
check "only one of the four" test "$(grep -rlx inv "$CT" | wc -l)" -eq 1
at "sorted by the folder it was in" "600_FINANCE/620_INVOICES/2024/Strom-2024.pdf" s1
check "its date is kept" test "$CT/600_FINANCE/620_INVOICES/2024/Strom-2024.pdf" -ot "$CT/AGENTS.md" -a -n "$(find "$CT/600_FINANCE/620_INVOICES/2024/Strom-2024.pdf" -mtime +2000)"
if [ "$(uname)" = "Darwin" ]; then check "and its Finder tags" test "$(xattr -px com.apple.metadata:_kMDItemUserTags "$CT/600_FINANCE/620_INVOICES/2024/Strom-2024.pdf" | tr -d " \n")" = "62706C697374"; fi
at "31 February is not a date" "600_FINANCE/620_INVOICES/2024/Rechnung-31.02.2024.pdf" nd
check "no Thumbs.db, ._ or .DS_Store files" test -z "$(find "$CT" -name Thumbs.db -o -name "._*" -o -name .DS_Store)"
check "a long number is not a date" test -n "$(find "$CT/600_FINANCE/620_INVOICES" -name 'Rechnung-Kunde-1202503011.pdf')"
at "an old BDOS place and its subfolder are kept" "600_FINANCE/630_RECEIPTS/2024/bon 1.pdf" rr
at "umlauts" "300_PERSONAL/320_HEALTH/Größe.pdf" hh
at "a project keeps its folders" "200_PROJECTS/201_GARDEN_PLAN/design/logo.png" d
at "unsure goes to SORT, name unchanged" "800_INBOX/SORT/DOCUMENTS/scan 0001.pdf" sc
check "two different pictures with one name are both kept" test "$(cat "$CT"/800_INBOX/SORT/PICTURES/* | sort | tr '\n' ' ')" = "i1 i2 "
check "no code, hidden, app or skipped files" test -z "$(find "$CT" -name 'i.ts' -o -name h -o -name z -o -name 's.pdf' -o -name empty.txt)"
check "the manifest accounts for every copy" test "$(cat "$CT"/000_SYSTEM/030_CHANGELOG/*_import_*.tsv | grep -c "^copy of the same file.*Rechnung Telekom 01.03.2025.pdf$")" -eq 3
find "$CS" -exec ls -ldn {} + > "$SANDBOX/k4"; check "the drive is unchanged" cmp -s "$SANDBOX/k3" "$SANDBOX/k4"
printf 'y\n300_PERSONAL/330_HOME\n=\n\nq\n' > "$SANDBOX/answers"; "$TR" inbox SORT --apply --target "$CT" --plain < "$SANDBOX/answers" > "$OUT" 2>&1
check "SORT: a typed folder is used" test "$(find "$CT/300_PERSONAL/330_HOME" -type f | wc -l)" -ge 1
says "and = repeats it" "2 moved"
mv "$CT/600_FINANCE/620_INVOICES/2025/2025-03-01_Rechnung-Telekom.pdf" "$CT/300_PERSONAL/330_HOME/phone.pdf"
expect_exit 0 "again, after moving and renaming" col --apply; says "nothing comes twice" "0 to copy"
echo "late" > "$CS/Desktop/Rechnung Telekom 01.03.2025.pdf"; expect_exit 0 "a changed file" col --apply; says "is new" "1 copied"
echo AAAA > "$CS/Desktop/twin1.pdf"; echo AAAA > "$CS/Fotos/twin2.pdf"; touch -t 202001010000 "$CS/Desktop/twin1.pdf" "$CS/Fotos/twin2.pdf"; col > "$OUT" 2>&1
says "two equal files are one" "1 to copy, 1 extra copies"
sleep 1; echo BBBB > "$CS/Fotos/twin2.pdf"; touch -t 202001010000 "$CS/Fotos/twin2.pdf"; col > "$OUT" 2>&1
says "replaced by another file of the same size and date: noticed" "2 to copy, 0 extra copies"
check "the manifest says why" grep -q "^copied.*Strom-2024.pdf${TAB:-	}folder: Rechnungen$" "$CT"/000_SYSTEM/030_CHANGELOG/*_import_*.tsv
expect_exit 2 "inbox with a path" "$TR" inbox ../x --target "$CT"; expect_exit 1 "inbox folder that is not there" "$TR" inbox NOPE --target "$CT"
CT="$SANDBOX/collected2"; "$TR" --target "$CT" > /dev/null 2>&1; expect_exit 0 "with --keep-names" col --keep-names --apply
check "names stay" test -n "$(find "$CT/600_FINANCE" -name 'Rechnung Kunde 1202503011.pdf')"
CT="$SANDBOX/collected3"; "$TR" --target "$CT" > /dev/null 2>&1; rm -rf "$HOME/.cache/bdos" "$HOME/Library/Caches/BDOS" "$SANDBOX/killat"; mkdir "$SANDBOX/killat"
{ echo '#!/bin/bash'; echo "echo x >> '$SANDBOX/killat/n'"; echo "if [ \"\$(wc -l < '$SANDBOX/killat/n')\" -eq 4 ]; then kill -9 \"\$(readlink '$CT/.bdos-lock')\"; exit 1; fi"; echo "exec $(command -v cp) \"\$@\""; } > "$SANDBOX/killat/cp"; chmod +x "$SANDBOX/killat/cp"
(PATH="$SANDBOX/killat:$PATH" col --apply) > /dev/null 2>&1
check "killed while copying" test -L "$CT/.bdos-lock"
expect_exit 0 "again" col --apply; check "every different file once" test "$(find "$CT" -type f ! -path '*/000_SYSTEM/*' -mindepth 2 -exec cat {} + | sort | uniq -d | wc -l)" -eq 0 -a "$(find "$CT" -mindepth 2 -type f ! -path '*/000_SYSTEM/*' | wc -l)" -eq 15

echo "Collect: folders that belong together"
K="$SANDBOX/oldtree"; CT="$SANDBOX/together"; "$TR" --target "$CT" > /dev/null 2>&1
mkdir -p "$K"/{Downloads,"01_HOME/Case X/Scans",01_HOME/Health,02_FIRM,"BACKUP/01_HOME/Case X"}
echo p1 > "$K/01_HOME/Case X/Passport copy.pdf"; echo p1 > "$K/Downloads/Passport.pdf"; echo p1 > "$K/BACKUP/01_HOME/Case X/Passport copy.pdf"
echo r1 > "$K/01_HOME/Case X/Rechnung 01.02.2024.pdf"; echo i > "$K/01_HOME/Case X/Scans/1.jpg"; echo h > "$K/01_HOME/Health/b.pdf"; echo o > "$K/02_FIRM/M&M (a).txt"; echo rules > "$K/01_HOME/AGENTS.md"; echo rc > "$K/Downloads/github-recovery-codes.txt"
tog() { "$TR" collect "$K" --target "$CT" --plain "$@"; }
own="$CT/000_SYSTEM/010_RULES/COLLECT_FOLDERS.txt"; mkdir -p "${own%/*}"
for i in "01_HOME" "01_HOME|/etc" "01_HOME|../x" "01_HOME|800_INBOX" "|600_FINANCE" "a|300_PERSONAL|b"; do echo "$i" > "$own"; expect_exit 2 "wrong line stops it: $i" tog; done
printf '# mine\n\n 01_HOME | 300_PERSONAL\n01_HOME/Case X|300_PERSONAL/310_ID_AND_LEGAL/Case X/\r\n01_HOME/Health|300_PERSONAL/320_HEALTH\n02_FIRM|100_BUSINESS/FIRM\n' > "$own"
expect_exit 0 "copy" tog --apply; says "recovery codes are pointed out" "Downloads/github-recovery-codes.txt"
F="$CT/300_PERSONAL/310_ID_AND_LEGAL/Case X"
check "together, names unchanged" test -f "$F/Passport copy.pdf" -a -f "$F/Rechnung 01.02.2024.pdf" -a -f "$F/Scans/1.jpg"
check "the copy in the known folder was kept, once" test "$(grep -rlx p1 "$CT" | wc -l)" -eq 1
check "the longer line wins" test -f "$CT/300_PERSONAL/320_HEALTH/b.pdf"; check "special characters" test -f "$CT/100_BUSINESS/FIRM/M&M (a).txt"
check "old rules for agents do not become active" test -f "$CT/800_INBOX/SORT/AGENT_RULES/AGENTS.md" -a ! -e "$CT/300_PERSONAL/AGENTS.md"
expect_exit 0 "again" tog --apply; says "nothing new" " 0 to copy"

echo "Collect: nothing is left out in silence"
L="$SANDBOX/leftovers"; mkdir -p "$L"/{.ssh,.config/tool,.claude,.stuff,a,b,code/.git,web/node_modules/z,Library/Mail,node_modules/q,"$(printf 'line\nbreak')"}
for i in .ssh/id .config/tool/c .claude/s .stuff/s code/.git/g web/package.json web/node_modules/z/z Library/Mail/m node_modules/q/q a/.env; do echo "$i" > "$L/$i"; done
echo r > "$L/a/Rechnung 01.02.2024.pdf"; ln -s ../a "$L/a/loop"; ln -s /nowhere "$L/a/dead"; ln -s x "$L/.stuff/l"; mkfifo "$L/a/pipe"
CT="$SANDBOX/left1"; "$TR" --target "$CT" > /dev/null 2>&1
lef() { "$TR" collect "$L" --target "$CT" --plain "$@"; }
manifest() { cat "$CT"/000_SYSTEM/030_CHANGELOG/*_import_*.tsv; }
expect_exit 0 "plan with a line break in a name" lef; says "says so" "contains a line break or tab"; rmdir "$L"/line*
expect_exit 0 "plan" lef; for i in "  .ssh  (1 files)" "  .config  (1 files)" "  .claude  (1 files)" "  a/.env  (1 files)" "  .stuff  (2 files)" "  Library  (1 files)" "  node_modules  (1 files)" "  a/loop  (points to ../a)" "  a/dead  (points to /nowhere)" "  a/pipe" "  web  (2 files)"; do says "shown: ${i#  }" "$i"; done
expect_exit 0 "copy" lef --apply
check "only the document was copied" test -z "$(grep -rlxE "$(cd "$L" && find . -type f ! -name "*.pdf" | sed "s|^./||" | tr "\n" "|" | sed "s/|$//")" "$CT")" -a "$(manifest | grep -c "^copied")" -eq 1
for i in .ssh .config .claude a/.env .stuff Library node_modules a/loop a/dead a/pipe web code; do check "in the manifest: $i" test "$(manifest | awk -F'\t' -v p="$i" '$3 == p' | wc -l)" -eq 1; done
check "logins are marked" test "$(manifest | grep -c "may hold logins or keys")" -eq 4
check "a link keeps its goal in the manifest" test -n "$(manifest | grep "a/dead.*points to /nowhere")"

echo "Collect: changes while it is working"
wrap() { # wrap <tool> <line of shell that runs first> : puts a changed tool in front
  rm -rf "$SANDBOX/wrap"; mkdir "$SANDBOX/wrap"; printf '#!/bin/bash\n%s\n' "$2" > "$SANDBOX/wrap/$1"; chmod +x "$SANDBOX/wrap/$1"
}
fresh() { L="$SANDBOX/chg"; CT="$SANDBOX/chgt"; rm -rf "$L" "$CT"; mkdir -p "$L/a" "$L/b"; "$TR" --target "$CT" > /dev/null 2>&1; echo "12345" > "$L/a/Rechnung A.pdf"; echo "other" > "$L/a/Rechnung B.pdf"; }
wlef() { (PATH="$SANDBOX/wrap:$PATH" lef --apply); }
real="$(command -v link)"; fresh
wrap link "$real \"\$@\" || exit 1; case \"\$2\" in *Rechnung-A.pdf) echo 54321 > \"\$2\" ;; esac"
expect_exit 6 "a copy changed to other content of the same length, after it was checked" wlef
says "is named" "CHANGED  600_FINANCE/620_INVOICES"; check "and never called complete" test -z "$(grep "Every copy matches" "$OUT")"
check "and in the manifest" test "$(manifest | grep -c "^CHANGED.*Rechnung A.pdf")" -eq 1
fresh; wrap link "$real \"\$@\" || exit 1; case \"\$2\" in *Rechnung-A.pdf) rm -f \"\$2\" ;; esac"
expect_exit 6 "a copy that vanished" wlef; says "is named" "MISSING  600_FINANCE/620_INVOICES"
fresh; cp "$L/a/Rechnung A.pdf" "$L/b/Rechnung A copy.pdf"; real="$(command -v cp)"
wrap cp "case \"\$*\" in *'a/Rechnung A.pdf'*) echo 99999 > '$L/a/Rechnung A.pdf' ;; esac; exec $real \"\$@\""
expect_exit 6 "original changed, its duplicate not" wlef; says "the duplicate is named" "b/Rechnung A copy.pdf: counted as a copy of"
rm -rf "$SANDBOX/wrap"; expect_exit 0 "running it again" lef --apply
check "brings the duplicate over" test "$(grep -rlx 12345 "$CT/600_FINANCE" | wc -l)" -eq 1
fresh; echo "12345" > "$CT/300_PERSONAL/330_HOME/mine.pdf"; real="$(command -v cp)"
wrap cp "echo 88888 > '$CT/300_PERSONAL/330_HOME/mine.pdf'; exec $real \"\$@\""
sleep 1; expect_exit 6 "a file that was already here changes" wlef; says "is named" "a/Rechnung A.pdf: counted as already here, but"
fresh; echo "12345" > "$CT/300_PERSONAL/330_HOME/mine.pdf"; sleep 1; wrap cp "touch '$CT/300_PERSONAL/330_HOME/mine.pdf'; exec $real \"\$@\""
expect_exit 0 "only its date changes: no false alarm" wlef
# The next five: same length, and for the first one also the same dates.
fresh; echo "12345" > "$CT/300_PERSONAL/330_HOME/mine.pdf"; touch -t 202001010000 "$CT/300_PERSONAL/330_HOME/mine.pdf"
wrap cp "echo 88888 > '$CT/300_PERSONAL/330_HOME/mine.pdf'; touch -t 202001010000 '$CT/300_PERSONAL/330_HOME/mine.pdf'; exec $real \"\$@\""
printf '#!/bin/bash\nset -o pipefail; %s "$@" | sed -E "s#^([0-9]+.[0-9]+)/[0-9]+/#\\\\1/1/#"\n' "$(command -v stat)" > "$SANDBOX/wrap/stat"; chmod +x "$SANDBOX/wrap/stat"
expect_exit 6 "already here, changed without any trace in size and dates" wlef; says "is named" "a/Rechnung A.pdf: counted as already here, but 300_PERSONAL/330_HOME/mine.pdf has changed"
check "the manifest does not call it safe" test "$(manifest | grep -c "^NOT DONE.*a/Rechnung A.pdf")" -eq 1 -a "$(manifest | grep -c "^already here")" -eq 0
real="$(command -v link)"
after() { wrap link "$real \"\$@\" || exit 1; case \"\$2\" in *$1) $2 ;; esac"; } # after <copy> <command>
fresh; after Rechnung-A.pdf "echo 54321 > '$L/a/Rechnung A.pdf'"
expect_exit 6 "original changes after its copy was checked" wlef; says "is named" "SOURCE CHANGED  a/Rechnung A.pdf"
check "and in the manifest" test "$(manifest | grep -c "^SOURCE CHANGED.*a/Rechnung A.pdf")" -eq 1 -a "$(manifest | grep -c "^copied.*a/Rechnung A.pdf")" -eq 0
rm -rf "$SANDBOX/wrap"; expect_exit 0 "again" lef --apply; check "both versions are there" test "$(grep -rlx -e 12345 -e 54321 "$CT/600_FINANCE" | wc -l)" -eq 2
fresh; after Rechnung-A.pdf "rm -f '$L/a/Rechnung A.pdf'"
expect_exit 6 "original vanishes after its copy was checked" wlef; says "is named" "SOURCE GONE  a/Rechnung A.pdf"
fresh; echo "12345" > "$CT/300_PERSONAL/330_HOME/mine.pdf"; after Rechnung-B.pdf "echo 54321 > '$L/a/Rechnung A.pdf'"
expect_exit 6 "original of a file already here changes" wlef; says "is named" "a/Rechnung A.pdf: the original has changed"
check "the manifest does not call it safe" test "$(manifest | grep -c "^NOT DONE.*a/Rechnung A.pdf")" -eq 1 -a "$(manifest | grep -c "^already here")" -eq 0
fresh; cp "$L/a/Rechnung A.pdf" "$L/b/Rechnung A copy.pdf"; after Rechnung-A.pdf "echo 54321 > '$L/b/Rechnung A copy.pdf'"
expect_exit 6 "a duplicate changes" wlef; says "is named" "b/Rechnung A copy.pdf: the original has changed"
check "the manifest does not call it safe" test "$(manifest | grep -c "^NOT DONE.*b/Rechnung A copy.pdf")" -eq 1 -a "$(manifest | grep -c "^copy of")" -eq 0
IL="$SANDBOX/impl"; rm -rf "$IL" "$CT"; mkdir -p "$IL/800_INBOX"; "$TR" --target "$CT" > /dev/null 2>&1; echo 12345 > "$IL/800_INBOX/same.pdf"; echo 12345 > "$CT/800_INBOX/same.pdf"; echo new > "$IL/800_INBOX/new.pdf"
wimp() { (PATH="$SANDBOX/wrap:$PATH" "$TR" import "$IL" --target "$CT" --plain --apply); }
after new.pdf "echo 54321 > '$IL/800_INBOX/same.pdf'"
expect_exit 6 "import: original of an identical file changes" wimp; says "is named" "SOURCE CHANGED  800_INBOX/same.pdf"
echo 12345 > "$IL/800_INBOX/same.pdf"; rm -f "$CT/800_INBOX/new.pdf"; after new.pdf "echo wen > '$IL/800_INBOX/new.pdf'"
expect_exit 6 "import: original of a copy changes" wimp; says "is named" "SOURCE CHANGED  800_INBOX/new.pdf"
echo 99999 > "$IL/800_INBOX/same.pdf"; echo new > "$IL/800_INBOX/new.pdf"; rm -f "$CT/800_INBOX/new.pdf"; after same.pdf "echo 11111 > '$IL/800_INBOX/same.pdf'"
expect_exit 6 "import: original of a file to review changes" wimp; says "is named" "SOURCE CHANGED  800_INBOX/same.pdf"

echo "Something appears on the source during the copy"
rm -rf "$IL" "$CT"; mkdir -p "$IL/800_INBOX"; "$TR" --target "$CT" > /dev/null 2>&1; echo new > "$IL/800_INBOX/new.pdf"; ln -s here "$IL/800_INBOX/goto"
after new.pdf "echo late > '$IL/800_INBOX/late.pdf'"
expect_exit 6 "import: a new file" wimp; says "is named" "800_INBOX/late.pdf: appeared while"; check "and never called complete" test -z "$(grep "Every copy matches" "$OUT")"
check "and in the manifest" test "$(manifest | grep -c "^NEW ON SOURCE.*800_INBOX/late.pdf")" -eq 1
rm -rf "$SANDBOX/wrap"; expect_exit 0 "again" wimp; check "brings it over" test "$(cat "$CT/800_INBOX/late.pdf")" = late
echo more > "$IL/800_INBOX/more.pdf"; after more.pdf "ln -sfn there '$IL/800_INBOX/goto'"
expect_exit 6 "import: a link gets another goal" wimp; says "is named" "800_INBOX/goto: a link that was changed"
for i in a/late.pdf .late/f a/.hid2 proj/late.ts "a/$(printf 'la\nte')"; do
  fresh; mkdir -p "$L/.late" "$L/proj"; echo '{}' > "$L/proj/package.json"; after Rechnung-A.pdf "echo late > '$L/$i'"
  j="$(printf '%s' "$i" | tr '\n' '?')"; expect_exit 6 "collect: a new file, $j" wlef; says "is named" "  $j: appeared while"; check "and in the manifest" test "$(manifest | grep -cF "NEW ON SOURCE	-	$j	")" -eq 1
done
fresh; : > "$L/a/empty.pdf"; after Rechnung-A.pdf "echo filled > '$L/a/empty.pdf'"
expect_exit 6 "collect: an empty file gets content" wlef; says "is named" "a/empty.pdf: was empty and has content now"
check "and in the manifest, not as empty" test "$(manifest | grep "a/empty.pdf" | cut -f 1)" = "SOURCE CHANGED"
rm -rf "$SANDBOX/wrap"; expect_exit 0 "again" lef --apply; check "brings it over" test "$(grep -rlx filled "$CT/800_INBOX" | wc -l)" -eq 1

fresh; mkdir -p "$L/.hid/deep" "$L/proj" "$L/node_modules"; echo '{}' > "$L/proj/package.json"
for i in .hid/deep proj node_modules; do echo x > "$L/$i/$(printf 'invoice\ndraft.pdf')"; done; echo y > "$L/.hid/plain"; echo z > "$L/.hid/$(printf 'tab\there')"
expect_exit 0 "unsafe names inside folders that are left anyway" lef --apply
says "counted with the hidden folder" "  .hid  (3 files)"; says "and with the project" "  proj  (2 files)"
for i in .hid/deep/invoice?draft.pdf .hid/tab?here proj/invoice?draft.pdf node_modules/invoice?draft.pdf; do check "in the manifest: $i" test "$(manifest | awk -F'\t' -v p="$i" '$3 == p' | wc -l)" -eq 1; done
echo x > "$L/a/$(printf 'open\nname.pdf')"; expect_exit 6 "in an ordinary folder: not complete" lef --apply; says "named on one line" "  ./a/open?name.pdf"
check "every manifest line is whole" test "$(manifest | awk -F'\t' 'NF < 4' | wc -l)" -eq 0

fresh; echo x > "$L/a/gone.pdf"; real="$(command -v xargs)"; wrap xargs "rm -f '$L/a/gone.pdf'; exec $real \"\$@\""
expect_exit 6 "a file that vanishes during the search" wlef; says "is named" "a/gone.pdf: could not be examined"
if [ "$(id -u)" -ne 0 ]; then
  fresh; mkdir "$L/shut"; echo s > "$L/shut/s.pdf"; chmod 000 "$L/shut" "$L/a/Rechnung B.pdf"
  expect_exit 6 "unreadable file and folder" lef --apply; says "the file" "FAILED   a/Rechnung B.pdf"; says "the folder" "shut"
  chmod 755 "$L/shut"; chmod 644 "$L/a/Rechnung B.pdf"; expect_exit 0 "readable again" lef --apply
  check "now all are there" test "$(grep -rlx -e 12345 -e other -e s "$CT/600_FINANCE" "$CT/800_INBOX" | wc -l)" -eq 3
fi
fresh; printf 'nfc\n' > "$L/a/$(printf 'Gr\303\266\303\237e.pdf')"; printf 'nfd\n' > "$L/b/$(printf 'Gro\314\210\303\237e.pdf')"
lef --apply > "$OUT" 2>&1; code=$?
check "one name written in two ways (ö and o¨), two contents: both arrive" test "$(grep -rlx -e nfc -e nfd "$CT/800_INBOX" | wc -l)" -eq 2 -a \( "$code" -eq 0 -o "$code" -eq 5 \)

if [ "$(uname)" = "Darwin" ] && hdiutil create -quiet -size 80m -fs APFS -volname BDOSAPFS "$SANDBOX/apfs.dmg" > /dev/null 2>&1; then
  echo "A tree on an external APFS drive"
  X2="$SANDBOX/apfs"; mkdir "$X2"; hdiutil attach -quiet -nobrowse -mountpoint "$X2" "$SANDBOX/apfs.dmg"
  expect_exit 0 "install at the top of the drive" "$TR" --target "$X2"
  expect_exit 0 "verify, strict" "$TR" verify --target "$X2" --strict
  expect_exit 0 "new project with a template" "$TR" new-project Ext --template software --target "$X2" --no-projects
  expect_exit 0 "import onto it" "$TR" import "$K" --target "$X2" --apply
  echo r > "$X2/800_INBOX/Rechnung 2025.pdf"; yes y | "$TR" inbox --apply --target "$X2" > "$OUT" 2>&1
  check "inbox moves on it" test -f "$X2/600_FINANCE/620_INVOICES/2025/Rechnung 2025.pdf"
  expect_exit 0 "archive on it" "$TR" archive 200_PROJECTS/201_EXT --target "$X2"
  hdiutil detach -quiet -force "$X2"
  expect_exit 1 "disconnected: status does not pretend" "$TR" status --target "$X2/200_PROJECTS"
  hdiutil attach -quiet -nobrowse -mountpoint "$X2" "$SANDBOX/apfs.dmg"
  expect_exit 0 "connected again: all there" "$TR" verify --target "$X2"; says "nothing is missing" " 0 missing"
  hdiutil detach -quiet -force "$X2" || true
fi

if [ -f "$HERE/make_package.sh" ] && command -v zip > /dev/null 2>&1 && command -v unzip > /dev/null 2>&1; then
  echo "Installation package"
  K2="$SANDBOX/pack"; mkdir "$K2"; (cd "$HERE" && tar cf - *.sh *.md *.example* docs) | (cd "$K2" && tar xf -)
  mark="private$$mark"; for f in BDOS_PROJECTS.txt Brewfile notes.md; do echo "$mark" > "$K2/$f"; done
  expect_exit 0 "build it" "$K2/make_package.sh"
  mkdir "$SANDBOX/unpacked"; unzip -q "$K2"/dist/BDOS_v*.zip -d "$SANDBOX/unpacked"; PK="$(echo "$SANDBOX"/unpacked/BDOS_v*)"
  check "nothing private in it" test -z "$(grep -rl "$mark" "$PK")"
  sumtool="sha256sum"; if command -v shasum > /dev/null 2>&1; then sumtool="shasum -a 256"; fi
  # shellcheck disable=SC2086
  check "checksums match" bash -c "cd '$PK' && $sumtool -c SHA256SUMS"
  echo x >> "$PK/README.md"
  # shellcheck disable=SC2086
  if (cd "$PK" && $sumtool -c SHA256SUMS > /dev/null 2>&1); then bad "damage is noticed"; else ok "damage is noticed"; fi
  expect_exit 0 "installs from the package alone" "$PK/bdos.sh" --target "$SANDBOX/frompack"
  one="$(cat "$K2"/dist/*.sha256)"; sleep 2; "$K2/make_package.sh" > /dev/null 2>&1
  check "built twice, the package is the same" test "$one" = "$(cat "$K2"/dist/*.sha256)"
  # shellcheck disable=SC2086
  check "with a checksum of its own" bash -c "cd '$K2/dist' && $sumtool -c ./*.sha256"
  check "starts with START_HERE" test -s "$PK/START_HERE.md"
fi

echo ""
echo "Passed: $PASS   Failed: $FAIL"
if [ "$FAIL" -gt 0 ]; then exit 1; fi
exit 0
