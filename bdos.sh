#!/bin/bash
#
# bdos.sh - BDOS (Batis Digital Operating System), structure v2
#
# New Mac, one command:
#   ./bdos.sh                       build the complete BDOS tree at ~/BDOS
#
# Everyday:
#   ./bdos.sh verify                check nothing is missing or out of place
#   ./bdos.sh new-project "Name"    add the next numbered project folder
#   ./bdos.sh status                inbox, projects and structure at a glance
#   ./bdos.sh archive <folder>      move something to 900_ARCHIVE, path kept
#   ./bdos.sh save-projects         record project folders into BDOS_PROJECTS.txt
#   ./bdos.sh upgrade               show how a v1 tree would be reorganised
#   ./bdos.sh upgrade --apply       do it
#
# install, verify, status, new-project and save-projects never delete,
# overwrite, move or rename anything. archive moves the one item you name.
# upgrade moves folders into their v2 homes. Neither ever overwrites a
# file, and upgrade removes only folders that are empty.
#
# Numbering: a zone is a hundred (600_FINANCE) and its standard folders
# are the tens inside it (610_BUDGETS, 620_INVOICES ...), so every number
# appears once in the whole tree. Projects are 201-299.
#
# Written for the bash that ships with macOS (3.2).
#
# Exit codes: 0 ok | 1 safety abort | 2 bad arguments | 3 verify: missing
#             4 verify --strict: out-of-place folders | 5 upgrade: conflicts
#
set -euo pipefail
LC_ALL=C
export LC_ALL

BDOS_VERSION="2.0.0"
SCRIPT_NAME="$(basename "$0")"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# ---------------------------------------------------------------------------
# The structure. One line per zone: ZONE|SUB,SUB,...
# install, verify and the generated README are all built from this list.
# @YEAR becomes the current year.
# ---------------------------------------------------------------------------
read -r -d '' STRUCTURE_SPEC <<'EOF' || true
000_SYSTEM|010_RULES,020_AUTOMATIONS,030_CHANGELOG
100_BUSINESS|110_COMPANY,120_CLIENTS,130_CONTRACTS,140_OPERATIONS
200_PROJECTS|
300_PERSONAL|310_ID_AND_LEGAL,320_HEALTH,330_HOME,340_VEHICLE,350_EDUCATION,360_TRAVEL
400_ASSETS|410_BRAND,420_MEDIA,430_FONTS,440_TEMPLATES,450_LICENSES
500_AGENTS|510_RULES,520_PROMPTS,530_WORKFLOWS,540_CONFIGS,550_MEMORY,560_LOGS
600_FINANCE|610_BUDGETS,620_INVOICES,630_RECEIPTS,640_STATEMENTS,650_TAX,650_TAX/@YEAR,660_ACCOUNTING
700_KNOWLEDGE|710_REFERENCE,720_NOTES,730_PLAYBOOKS,740_CONTACTS
800_INBOX|
900_ARCHIVE|
EOF

# One sentence per zone: the test a file must pass to live there.
read -r -d '' ZONE_TESTS <<'EOF' || true
000_SYSTEM|It describes or runs BDOS itself.
100_BUSINESS|It is a standing record of the company (not money, not a project).
200_PROJECTS|It belongs to something you are building that has a goal.
300_PERSONAL|It is a record of your private life (not money).
400_ASSETS|It is a file you reuse across projects.
500_AGENTS|It tells AI agents how to work, or records how they ran.
600_FINANCE|It is about money, personal or business.
700_KNOWLEDGE|It is something to learn from or look up.
800_INBOX|You have not decided yet. Empty it weekly.
900_ARCHIVE|It is finished or superseded and kept for the record.
EOF

# Zones whose inside is free-form (verify does not police their subfolders).
FREE_ZONES="200_PROJECTS,800_INBOX,900_ARCHIVE"

PROJECTS_ZONE="200_PROJECTS"
PROJECT_MIN=201
PROJECT_MAX=299

# ---------------------------------------------------------------------------
# v1 -> v2 upgrade map. SOURCE|DESTINATION, applied top to bottom.
# Destination "INBOX" means: not guessable, park it in the inbox to file.
# ---------------------------------------------------------------------------
read -r -d '' UPGRADE_SPEC <<'EOF' || true
000_SYSTEM/01_README|000_SYSTEM/010_RULES
000_SYSTEM/02_FOLDER_STRUCTURE|000_SYSTEM/010_RULES
000_SYSTEM/03_NAMING_RULES|000_SYSTEM/010_RULES
000_SYSTEM/08_SECURITY_PRIVACY|000_SYSTEM/010_RULES
000_SYSTEM/04_SOPS|700_KNOWLEDGE/730_PLAYBOOKS
000_SYSTEM/05_TEMPLATES|400_ASSETS/440_TEMPLATES
000_SYSTEM/06_AUTOMATIONS|000_SYSTEM/020_AUTOMATIONS
000_SYSTEM/07_BACKUPS|INBOX
000_SYSTEM/09_CHANGELOG|000_SYSTEM/030_CHANGELOG
001_PERSONAL/07_PERSONAL_FINANCE|INBOX
001_PERSONAL/99_ARCHIVE|900_ARCHIVE/300_PERSONAL
001_PERSONAL/01_ID_AND_LEGAL|300_PERSONAL/310_ID_AND_LEGAL
001_PERSONAL/02_HEALTH|300_PERSONAL/320_HEALTH
001_PERSONAL/03_HOME|300_PERSONAL/330_HOME
001_PERSONAL/04_VEHICLE|300_PERSONAL/340_VEHICLE
001_PERSONAL/05_EDUCATION|300_PERSONAL/350_EDUCATION
001_PERSONAL/06_TRAVEL|300_PERSONAL/360_TRAVEL
001_PERSONAL|300_PERSONAL
100_BUSINESS/02_TAX_ACCOUNTING|600_FINANCE/660_ACCOUNTING
100_BUSINESS/07_BRAND|400_ASSETS/410_BRAND
100_BUSINESS/99_ARCHIVE|900_ARCHIVE/100_BUSINESS
100_BUSINESS/01_COMPANY_LEGAL|100_BUSINESS/110_COMPANY
100_BUSINESS/03_BANKING_INSURANCE|100_BUSINESS/110_COMPANY/BANKING_INSURANCE
100_BUSINESS/04_CLIENTS|100_BUSINESS/120_CLIENTS
100_BUSINESS/05_CONTRACTS|100_BUSINESS/130_CONTRACTS
100_BUSINESS/06_OPERATIONS|100_BUSINESS/140_OPERATIONS
300_CONTENT|PROJECT:CONTENT
400_ASSETS/99_ARCHIVE|900_ARCHIVE/400_ASSETS
400_ASSETS/01_BRAND_ASSETS|400_ASSETS/410_BRAND
400_ASSETS/02_IMAGES|400_ASSETS/420_MEDIA/IMAGES
400_ASSETS/03_VIDEO|400_ASSETS/420_MEDIA/VIDEO
400_ASSETS/04_AUDIO|400_ASSETS/420_MEDIA/AUDIO
400_ASSETS/05_FONTS|400_ASSETS/430_FONTS
400_ASSETS/06_TEMPLATES|400_ASSETS/440_TEMPLATES
400_ASSETS/07_LICENSES|400_ASSETS/450_LICENSES
500_AGENTS/99_ARCHIVE|900_ARCHIVE/500_AGENTS
500_AGENTS/00_AGENT_RULES|500_AGENTS/510_RULES
500_AGENTS/01_PROMPTS|500_AGENTS/520_PROMPTS
500_AGENTS/02_WORKFLOWS|500_AGENTS/530_WORKFLOWS
500_AGENTS/04_TOOL_CONFIGS|500_AGENTS/540_CONFIGS
500_AGENTS/05_MEMORY_AND_CONTEXT|500_AGENTS/550_MEMORY
500_AGENTS/03_AGENT_OUTPUTS|500_AGENTS/560_LOGS
600_FINANCE/99_ARCHIVE|900_ARCHIVE/600_FINANCE
600_FINANCE/01_PERSONAL_BUDGET|600_FINANCE/610_BUDGETS/PERSONAL
600_FINANCE/02_BUSINESS_BUDGET|600_FINANCE/610_BUDGETS/BUSINESS
600_FINANCE/03_INVOICES|600_FINANCE/620_INVOICES
600_FINANCE/04_RECEIPTS|600_FINANCE/630_RECEIPTS
600_FINANCE/05_TAX_YEAR|600_FINANCE/650_TAX
700_REFERENCE/99_ARCHIVE|900_ARCHIVE/700_KNOWLEDGE
700_REFERENCE/01_LEARNING|700_KNOWLEDGE/710_REFERENCE/LEARNING
700_REFERENCE/02_TECHNOLOGY|700_KNOWLEDGE/710_REFERENCE/TECHNOLOGY
700_REFERENCE/03_BUSINESS|700_KNOWLEDGE/710_REFERENCE/BUSINESS
700_REFERENCE/04_DESIGN|700_KNOWLEDGE/710_REFERENCE/DESIGN
700_REFERENCE/05_MARKET_RESEARCH|700_KNOWLEDGE/710_REFERENCE/MARKET_RESEARCH
700_REFERENCE/06_DOCUMENTATION|700_KNOWLEDGE/710_REFERENCE/DOCUMENTATION
700_REFERENCE|700_KNOWLEDGE/710_REFERENCE
750_VAULT/01_DECISIONS|700_KNOWLEDGE/720_NOTES/DECISIONS
750_VAULT/02_IDEAS|700_KNOWLEDGE/720_NOTES/IDEAS
750_VAULT/03_NOTES|700_KNOWLEDGE/720_NOTES
750_VAULT/04_CONTACTS|700_KNOWLEDGE/740_CONTACTS
750_VAULT/05_PLAYBOOKS|700_KNOWLEDGE/730_PLAYBOOKS
750_VAULT/06_REUSABLE_RESOURCES|INBOX
750_VAULT|700_KNOWLEDGE/720_NOTES
800_INBOX/01_TO_SORT|800_INBOX
800_INBOX/02_FROM_AGENTS|800_INBOX
800_INBOX/03_FROM_DOWNLOADS|800_INBOX
800_INBOX/04_NEEDS_DECISION|800_INBOX
EOF

# Generated v1 documents: moved to the archive so the v2 ones can be written.
V1_DOCS="000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md 000_SYSTEM/03_NAMING_RULES/NAMING_RULES.md"
V1_DOCS_ARCHIVE="900_ARCHIVE/000_SYSTEM/BDOS_V1_DOCS"

CURRENT_YEAR="$(date +%Y)"

# ---------------------------------------------------------------------------
# Arguments
# ---------------------------------------------------------------------------
TARGET="$HOME/BDOS"
PROJECTS_FILE="$SCRIPT_DIR/BDOS_PROJECTS.txt"
PROJECTS_FILE_EXPLICIT=0
COMMAND=""
NEW_PROJECT_NAME=""
ARCHIVE_ITEM=""
DRY_RUN=0
APPLY=0
WITH_DOCS=1
WITH_PROJECTS=1
FORCE=0
STRICT=0

usage() {
  cat <<USAGE
$SCRIPT_NAME - BDOS v$BDOS_VERSION

New Mac, one command:
  ./$SCRIPT_NAME                     Build the complete BDOS tree at ~/BDOS

Commands:
  install                 (default) Create whatever is missing. Safe to re-run.
  verify                  Report missing and out-of-place folders. Changes nothing.
  status                  Inbox, projects and structure at a glance.
  new-project "Name"      Create the next numbered project folder.
  archive <folder>        Move a file or folder to 900_ARCHIVE, keeping its path
                          (200_PROJECTS/203_X -> 900_ARCHIVE/200_PROJECTS/203_X).
  save-projects           Record project folders found on disk in BDOS_PROJECTS.txt.
  upgrade                 Show how a v1 tree would be moved into the v2 layout.
                          Add --apply to do it.

Options:
  --target <path>         BDOS root. Default: ~/BDOS
                          (external drive: --target /Volumes/FSM-BDOS)
  --dry-run               install / new-project / archive: show, change nothing.
  --apply                 upgrade: actually move things.
  --strict                verify: exit 4 if anything is out of place.
  --projects-file <file>  Project list. Default: BDOS_PROJECTS.txt next to this script.
  --no-projects           install: skip the project list.
  --no-docs               install: skip README.md, AGENTS.md and the run log.
  --force                 install: allow a non-empty folder that is not a BDOS root.
  --version, --help
USAGE
}

need_value() {
  if [ "$#" -lt 2 ] || [ -z "${2:-}" ]; then
    echo "ERROR: $1 needs a value." >&2
    exit 2
  fi
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --target)        need_value "$@"; TARGET="$2"; shift 2 ;;
    --projects-file) need_value "$@"; PROJECTS_FILE="$2"; PROJECTS_FILE_EXPLICIT=1; shift 2 ;;
    --dry-run)       DRY_RUN=1; shift ;;
    --apply)         APPLY=1; shift ;;
    --strict)        STRICT=1; shift ;;
    --no-projects)   WITH_PROJECTS=0; shift ;;
    --no-docs)       WITH_DOCS=0; shift ;;
    --force)         FORCE=1; shift ;;
    --version)       echo "$BDOS_VERSION"; exit 0 ;;
    --help|-h|help)  usage; exit 0 ;;
    install|verify|status|save-projects|upgrade)
      if [ -n "$COMMAND" ]; then echo "ERROR: one command at a time." >&2; exit 2; fi
      COMMAND="$1"; shift ;;
    new-project)
      if [ -n "$COMMAND" ]; then echo "ERROR: one command at a time." >&2; exit 2; fi
      need_value "$@"; COMMAND="new-project"; NEW_PROJECT_NAME="$2"; shift 2 ;;
    archive)
      if [ -n "$COMMAND" ]; then echo "ERROR: one command at a time." >&2; exit 2; fi
      need_value "$@"; COMMAND="archive"; ARCHIVE_ITEM="$2"; shift 2 ;;
    *)
      echo "Unknown argument: $1" >&2
      echo "Run ./$SCRIPT_NAME --help for usage." >&2
      exit 2
      ;;
  esac
done
[ -n "$COMMAND" ] || COMMAND="install"

if [ "$APPLY" -eq 1 ] && [ "$COMMAND" != "upgrade" ]; then
  echo "ERROR: --apply only goes with upgrade." >&2
  exit 2
fi
if [ "$COMMAND" = "upgrade" ] && [ "$DRY_RUN" -eq 1 ] && [ "$APPLY" -eq 1 ]; then
  echo "ERROR: --dry-run and --apply contradict each other." >&2
  exit 2
fi

# ---------------------------------------------------------------------------
# Normalise the target path
# ---------------------------------------------------------------------------
# shellcheck disable=SC2088  # a literal, unexpanded ~ is exactly what is matched here
case "$TARGET" in
  "~")   TARGET="$HOME" ;;
  "~/"*) TARGET="$HOME/${TARGET:2}" ;;
esac
case "$TARGET" in
  /*) ;;
  *)  TARGET="$PWD/$TARGET" ;;
esac
while [ "$TARGET" != "/" ] && [ "${TARGET%/}" != "$TARGET" ]; do
  TARGET="${TARGET%/}"
done
[ -n "$TARGET" ] || TARGET="/"

# ---------------------------------------------------------------------------
# Safety guards
# ---------------------------------------------------------------------------
TARGET_UPPER="$(printf '%s' "$TARGET" | tr '[:lower:]' '[:upper:]')"
case "$TARGET_UPPER" in
  */DDOS*)
    echo "SAFETY ABORT: target '$TARGET' touches the legacy DDOS tree." >&2
    exit 1
    ;;
esac
case "$TARGET" in
  */..|*/../*|*/.|*/./*)
    echo "SAFETY ABORT: target '$TARGET' contains '.' or '..' segments. Give the plain path." >&2
    exit 1
    ;;
esac
HOME_CLEAN="${HOME%/}"
case "$TARGET" in
  /|"$HOME_CLEAN"|/Users|/Volumes|/System|/System/*|/Library|/Library/*|/Applications|/Applications/*|/usr|/usr/*|/bin|/sbin|/etc|/var|/private|/tmp|/home|/root|"$HOME_CLEAN"/Library|"$HOME_CLEAN"/Library/*|"$HOME_CLEAN"/Desktop|"$HOME_CLEAN"/Documents|"$HOME_CLEAN"/Downloads)
    echo "SAFETY ABORT: refusing to use '$TARGET' as a BDOS root." >&2
    echo "Use a dedicated folder such as ~/BDOS or /Volumes/<drive>." >&2
    exit 1
    ;;
esac
if [ -e "$TARGET" ] && [ ! -d "$TARGET" ]; then
  echo "SAFETY ABORT: target '$TARGET' exists and is not a folder." >&2
  exit 1
fi
if [ "$COMMAND" != "install" ] && [ ! -d "$TARGET" ]; then
  echo "ERROR: '$TARGET' does not exist. Run ./$SCRIPT_NAME first to install BDOS." >&2
  exit 1
fi
if [ "$PROJECTS_FILE_EXPLICIT" -eq 1 ] && [ ! -f "$PROJECTS_FILE" ] && [ "$COMMAND" != "save-projects" ]; then
  echo "ERROR: project list '$PROJECTS_FILE' not found." >&2
  exit 2
fi

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
CREATED_COUNT=0
PRESENT_COUNT=0
MISSING_COUNT=0
STRAY_COUNT=0
NOTE_COUNT=0
MOVED_COUNT=0
REMOVED_COUNT=0
CONFLICT_COUNT=0
UPGRADE_LOG=""

log()  { printf '%s\n' "$1"; }
detail() { if [ "$COMMAND" != "status" ]; then printf '%s\n' "$1"; fi; } # findings; status only counts them
warn() { printf '%s\n' "$1" >&2; }
timestamp() { date '+%Y-%m-%d %H:%M %Z'; }

# Things macOS creates on its own; they never count as content.
is_housekeeping() {
  # shellcheck disable=SC2016
  case "$1" in
    .DS_Store|.Spotlight-V100|.fseventsd|.Trashes|.TemporaryItems|.DocumentRevisions-V100|.VolumeIcon.icns|.localized|.apdisk|.com.apple.timemachine.donotpresent|'$RECYCLE.BIN'|'System Volume Information')
      return 0 ;;
  esac
  return 1
}

in_csv() { # in_csv <item> <comma,separated,list>
  case ",$2," in
    *",$1,"*) return 0 ;;
  esac
  return 1
}

zone_names() {
  local zone rest
  while IFS='|' read -r zone rest; do
    if [ -n "$zone" ]; then printf '%s\n' "$zone"; fi
  done <<< "$STRUCTURE_SPEC"
}

zone_subfolders() { # top-level standard subfolders of a zone, as CSV
  local want="$1" zone subs sub out=""
  while IFS='|' read -r zone subs; do
    if [ "$zone" = "$want" ] && [ -n "$subs" ]; then
      local -a parts
      IFS=',' read -ra parts <<< "$subs"
      for sub in "${parts[@]}"; do
        case "$sub" in
          */*) ;;
          *)   out="$out,$sub" ;;
        esac
      done
    fi
  done <<< "$STRUCTURE_SPEC"
  printf '%s' "${out#,}"
}

looks_like_bdos_root() {
  local zone
  while IFS= read -r zone; do
    if [ -d "$TARGET/$zone" ]; then return 0; fi
  done <<< "$(zone_names)"
  if [ -d "$TARGET/001_PERSONAL" ] || [ -d "$TARGET/750_VAULT" ]; then return 0; fi
  return 1
}

# True if the tree still has the v1 layout somewhere.
has_v1_layout() {
  local src dst
  while IFS='|' read -r src dst; do
    if [ -n "$src" ] && [ -d "$TARGET/$src" ]; then return 0; fi
  done <<< "$UPGRADE_SPEC"
  return 1
}

target_has_foreign_content() {
  local entry
  for entry in "$TARGET"/* "$TARGET"/.[!.]* "$TARGET"/..?*; do
    if [ ! -e "$entry" ] && [ ! -L "$entry" ]; then continue; fi
    if is_housekeeping "${entry##*/}"; then continue; fi
    return 0
  done
  return 1
}

ensure_dir() {
  local dir="$1"
  if [ -d "$dir" ]; then
    PRESENT_COUNT=$((PRESENT_COUNT + 1))
    return 0
  fi
  if [ -e "$dir" ] || [ -L "$dir" ]; then
    warn "SAFETY ABORT: '$dir' exists but is not a folder. Nothing was changed there."
    exit 1
  fi
  if [ "$COMMAND" = "verify" ] || [ "$COMMAND" = "status" ]; then
    MISSING_COUNT=$((MISSING_COUNT + 1))
    detail "  MISSING  $dir"
    return 0
  fi
  CREATED_COUNT=$((CREATED_COUNT + 1))
  if [ "$DRY_RUN" -eq 1 ]; then
    log "  would create  $dir"
  else
    mkdir -p "$dir"
    log "  created  $dir"
  fi
}

# Write a file only if it does not exist yet. Content comes from stdin.
write_once() {
  local file="$1"
  if [ -e "$file" ] || [ "$DRY_RUN" -eq 1 ]; then
    cat > /dev/null
    if [ ! -e "$file" ]; then log "  would write   $file"; fi
    return 0
  fi
  cat > "$file"
  log "  wrote    $file"
}

write_run_log() { # write_run_log <kind> ; extra lines on stdin
  local kind="$1" dir="$TARGET/000_SYSTEM/030_CHANGELOG" file
  if [ "$WITH_DOCS" -ne 1 ] || [ "$DRY_RUN" -eq 1 ] || [ ! -d "$dir" ]; then
    cat > /dev/null
    return 0
  fi
  # The process ID keeps the name unique even for two runs in one second.
  file="$dir/$(date +%Y-%m-%d_%H%M%S)_${kind}_$$.txt"
  {
    echo "BDOS $kind: $(timestamp)"
    echo "Tool: $SCRIPT_NAME v$BDOS_VERSION"
    echo "Target: $TARGET"
    cat
  } > "$file"
  log "  wrote    $file"
}

# ---------------------------------------------------------------------------
# Projects
# ---------------------------------------------------------------------------
normalise_project_name() {
  printf '%s' "$1" | tr '[:lower:]' '[:upper:]' \
    | sed -e 's/[^A-Z0-9]/_/g' -e 's/__*/_/g' -e 's/^_//' -e 's/_$//'
}

is_valid_project_id() { # 2NN_UPPER_SNAKE
  case "$1" in
    *[!A-Z0-9_]*) return 1 ;;
  esac
  case "$1" in
    2[0-9][0-9]_[A-Z0-9]*) ;;
    *) return 1 ;;
  esac
  [ "${1%%_*}" -ge "$PROJECT_MIN" ]
}

registry_entries() { # the project list without comments and blank lines
  if [ ! -f "$PROJECTS_FILE" ]; then return 0; fi
  tr -d '\r' < "$PROJECTS_FILE" \
    | sed -e 's/#.*$//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' \
    | sed -e '/^$/d'
}

project_folder_for_number() { # name of the folder using project number <n>
  local n="$1" d
  for d in "$TARGET/$PROJECTS_ZONE/${n}_"*; do
    if [ -d "$d" ]; then
      printf '%s\n' "${d##*/}"
      return 0
    fi
  done
  return 1
}

existing_project_folders() {
  local d
  for d in "$TARGET/$PROJECTS_ZONE"/[0-9][0-9][0-9]_*; do
    if [ -d "$d" ]; then printf '%s\n' "${d##*/}"; fi
  done
}

ARCHIVED_PROJECTS="900_ARCHIVE/$PROJECTS_ZONE"

archived_project_folders() {
  local d
  for d in "$TARGET/$ARCHIVED_PROJECTS"/[0-9][0-9][0-9]_*; do
    if [ -d "$d" ]; then printf '%s\n' "${d##*/}"; fi
  done
}

project_is_archived() { # is project number <n> in the archive?
  local d
  for d in "$TARGET/$ARCHIVED_PROJECTS/${1}_"*; do
    if [ -d "$d" ]; then return 0; fi
  done
  return 1
}

# Next number after the highest ever used (active, archived or listed),
# so a retired project's number is never handed out again.
next_project_number() {
  local max=$((PROJECT_MIN - 1)) entry
  while IFS= read -r entry; do
    case "$entry" in
      2[0-9][0-9]_*)
        if [ "${entry%%_*}" -gt "$max" ]; then max="${entry%%_*}"; fi
        ;;
    esac
  done <<< "$(existing_project_folders; archived_project_folders; registry_entries)"
  printf '%s' $((max + 1))
}

project_folder_for_name() { # folder whose name part equals <NAME>
  local want="$1" entry
  while IFS= read -r entry; do
    if [ -z "$entry" ]; then continue; fi
    if [ "$(normalise_project_name "${entry#*_}")" = "$want" ]; then
      printf '%s\n' "$entry"
      return 0
    fi
  done <<< "$(existing_project_folders)"
  return 1
}

# An existing folder with the same number but another spelling (for
# example 201_Finlyflow) is accepted as that project and left alone.
ensure_project() {
  local id="$1" existing
  existing="$(project_folder_for_number "${id%%_*}" || true)"
  if [ -n "$existing" ]; then
    PRESENT_COUNT=$((PRESENT_COUNT + 1))
    if [ "$existing" != "$id" ]; then
      NOTE_COUNT=$((NOTE_COUNT + 1))
      log "  note     project ${id%%_*} exists as '$existing' (list says '$id'); left as is"
    fi
    return 0
  fi
  if project_is_archived "${id%%_*}"; then
    return 0 # archived projects are not recreated
  fi
  ensure_dir "$TARGET/$PROJECTS_ZONE/$id"
}

append_to_registry() { # append-only; skips IDs already listed
  local id="$1" entry
  if [ "$WITH_PROJECTS" -ne 1 ]; then return 0; fi
  while IFS= read -r entry; do
    if [ "$entry" = "$id" ]; then return 0; fi
  done <<< "$(registry_entries)"
  if [ "$DRY_RUN" -eq 1 ]; then
    log "  would add     $id to $PROJECTS_FILE"
    return 0
  fi
  if [ ! -f "$PROJECTS_FILE" ]; then
    if ! echo "# BDOS project list - one project folder per line (e.g. 201_FINLYFLOW)." > "$PROJECTS_FILE" 2>/dev/null; then
      warn "  note     could not create $PROJECTS_FILE; add '$id' to your project list by hand"
      return 0
    fi
  fi
  if [ -s "$PROJECTS_FILE" ] && [ -n "$(tail -c 1 "$PROJECTS_FILE")" ]; then
    echo "" >> "$PROJECTS_FILE" 2>/dev/null || true
  fi
  if echo "$id" >> "$PROJECTS_FILE" 2>/dev/null; then
    log "  listed   $id in $PROJECTS_FILE"
  else
    warn "  note     could not update $PROJECTS_FILE; add '$id' to your project list by hand"
  fi
}

# ---------------------------------------------------------------------------
# Generated documents (write-once)
# ---------------------------------------------------------------------------
write_docs() {
  local zone text subs

  {
    echo "# BDOS"
    echo ""
    echo "Batis Digital Operating System, structure v$BDOS_VERSION. Installed $(timestamp)."
    echo ""
    echo "## Where does this file go?"
    echo ""
    echo "Take the first zone whose test it passes. If none fits, it goes in \`800_INBOX\`."
    echo ""
    echo "| Zone | It goes here if... |"
    echo "|---|---|"
    while IFS='|' read -r zone text; do
      if [ -n "$zone" ]; then echo "| \`$zone\` | $text |"; fi
    done <<< "$ZONE_TESTS"
    echo ""
    echo "## Standard folders"
    echo ""
    echo '```text'
    while IFS='|' read -r zone subs; do
      if [ -z "$zone" ]; then continue; fi
      subs="${subs//@YEAR/$CURRENT_YEAR}"
      if [ -n "$subs" ]; then
        echo "$zone/  ${subs//,/  }"
      else
        echo "$zone/"
      fi
    done <<< "$STRUCTURE_SPEC"
    echo '```'
    cat <<'EOF'

Zones are hundreds, their standard folders the tens inside them, so every number is unique: "put it in 650" needs no further explanation. Deeper folders are not numbered; create them when the first file needs one, not before.

## Rules

1. **One home per file.** No working copies in two zones.
2. **Money is always `600_FINANCE`**, whoever it belongs to. Dated records go in year folders: `650_TAX/2026`, `620_INVOICES/2026`.
3. **Reusable files are always `400_ASSETS`**: brand, media, fonts, templates, licences.
4. **Projects** are one folder each in `200_PROJECTS`, named `201_FINLYFLOW`: number 201-299, underscore, UPPERCASE name. Numbers are never reused. Inside a project, organise freely.
5. **`800_INBOX` is flat and temporary.** Agent output with no known home lands here too. Empty it weekly.
6. **`900_ARCHIVE` is the only archive.** `./bdos.sh archive <folder>` moves finished things to `900_ARCHIVE/<zone>/...`, keeping their path. Archive instead of deleting.
7. **`700_KNOWLEDGE`**: material from others in `710_REFERENCE`, your own thinking in `720_NOTES`, how you do things in `730_PLAYBOOKS`.
8. **No credentials in BDOS.** They live in a password manager.

## File names

`YYYY-MM-DD_subject.ext`, for example `2026-11-15_finlyflow-pricing-notes.md`. Add `_v02` only when two versions must exist side by side. Never `final`, `new` or `copy`.

## Tool

`bdos.sh` (in the 205_BDOS_FMS project) builds and checks this tree:

```text
./bdos.sh                      create whatever is missing
./bdos.sh status               inbox, projects and structure at a glance
./bdos.sh verify               report missing and out-of-place folders
./bdos.sh new-project "Name"   add the next numbered project
./bdos.sh archive <folder>     move something to 900_ARCHIVE
```
EOF
  } | write_once "$TARGET/README.md"

  write_once "$TARGET/AGENTS.md" <<'EOF'
# BDOS Agent Rules

These rules apply to any AI agent working inside this folder tree.

## Allowed without asking

Read, analyse, propose, draft, and create new clearly named files.

## Ask first

Deleting, overwriting, moving or renaming existing files; uploading, publishing or sending anything; installing software; changing credentials; changing a Git remote or history.

## Where to put what you create

1. The user named a destination: put it exactly there.
2. It belongs to a project you are working in: put it in that project's folder under `200_PROJECTS`.
3. Anything else: `800_INBOX`.

Logs and artefacts about the agent system itself (run logs, evaluations, exported workflows) go in `500_AGENTS/560_LOGS`.

## Always

- State the exact path of every file you create or change.
- Keep the original unless the user explicitly approved replacing it.
- Treat personal, financial, legal and credential material as private. Never copy it outside this environment.
- Follow `README.md` in this folder for the zone tests, naming and archive rules.
EOF
}

# ---------------------------------------------------------------------------
# install
# ---------------------------------------------------------------------------
build_tree() {
  local zone subs sub id bad=0

  while IFS='|' read -r zone subs; do
    if [ -z "$zone" ]; then continue; fi
    ensure_dir "$TARGET/$zone"
    if [ -n "$subs" ]; then
      local -a parts
      IFS=',' read -ra parts <<< "$subs"
      for sub in "${parts[@]}"; do
        ensure_dir "$TARGET/$zone/${sub//@YEAR/$CURRENT_YEAR}"
      done
    fi
  done <<< "$STRUCTURE_SPEC"

  if [ "$WITH_PROJECTS" -eq 1 ]; then
    if [ -f "$PROJECTS_FILE" ]; then
      while IFS= read -r id; do
        if [ -z "$id" ]; then continue; fi
        if ! is_valid_project_id "$id"; then
          bad=$((bad + 1))
          warn "  skipped  '$id' in $PROJECTS_FILE (expected something like 201_FINLYFLOW)"
          continue
        fi
        ensure_project "$id"
      done <<< "$(registry_entries)"
    else
      log "  note     no project list at $PROJECTS_FILE; 200_PROJECTS left empty"
    fi
  fi

  if [ "$WITH_DOCS" -eq 1 ]; then
    write_docs
    echo "Folders created: $CREATED_COUNT. Already present: $PRESENT_COUNT." | write_run_log "install"
  fi
  if [ "$bad" -gt 0 ]; then
    warn "$bad line(s) in the project list were skipped; see above."
  fi
}

run_install() {
  if [ -d "$TARGET" ] && target_has_foreign_content; then
    if ! looks_like_bdos_root && [ "$FORCE" -ne 1 ]; then
      warn "SAFETY ABORT: '$TARGET' already contains files or folders and does not"
      warn "look like a BDOS root. Choose an empty folder, or re-run with --force."
      exit 1
    fi
  fi
  if [ -d "$TARGET" ] && has_v1_layout; then
    warn "STOP: '$TARGET' still has the old v1 layout (for example 001_PERSONAL or 750_VAULT)."
    warn "Installing v2 on top would give you both layouts side by side."
    warn "  See the plan:   ./$SCRIPT_NAME upgrade --target \"$TARGET\""
    warn "  Then apply it:  ./$SCRIPT_NAME upgrade --target \"$TARGET\" --apply"
    exit 1
  fi

  if [ "$DRY_RUN" -eq 1 ]; then
    log "BDOS v$BDOS_VERSION - install (dry run: nothing will be created)"
  else
    log "BDOS v$BDOS_VERSION - install"
  fi
  log "Target: $TARGET"
  log ""
  if [ "$DRY_RUN" -eq 0 ]; then mkdir -p "$TARGET"; fi

  build_tree

  log ""
  if [ "$DRY_RUN" -eq 1 ]; then
    log "Dry run complete. Would create $CREATED_COUNT folder(s); $PRESENT_COUNT already present. Nothing was created."
  else
    log "Done. Created $CREATED_COUNT folder(s); $PRESENT_COUNT already present."
    log "Nothing was deleted, overwritten, moved or renamed."
    log "Check it any time with: ./$SCRIPT_NAME verify --target \"$TARGET\""
  fi
}

# ---------------------------------------------------------------------------
# verify
# ---------------------------------------------------------------------------
# Count (and, for verify, list) what is missing or out of place.
check_tree() {
  local zone subs sub entry name allowed id number seen_numbers=""

  while IFS='|' read -r zone subs; do
    if [ -z "$zone" ]; then continue; fi
    ensure_dir "$TARGET/$zone"
    if [ -n "$subs" ]; then
      local -a parts
      IFS=',' read -ra parts <<< "$subs"
      for sub in "${parts[@]}"; do
        case "$sub" in
          *@YEAR*)
            # A new year is a reminder, not a broken tree.
            if [ ! -d "$TARGET/$zone/${sub//@YEAR/$CURRENT_YEAR}" ]; then
              NOTE_COUNT=$((NOTE_COUNT + 1))
              detail "  note     no $CURRENT_YEAR folder yet in $zone/${sub%/*} (run ./$SCRIPT_NAME to add it)"
            fi
            ;;
          *) ensure_dir "$TARGET/$zone/$sub" ;;
        esac
      done
    fi
  done <<< "$STRUCTURE_SPEC"

  if [ "$WITH_PROJECTS" -eq 1 ]; then
    while IFS= read -r id; do
      if [ -z "$id" ]; then continue; fi
      if ! is_valid_project_id "$id"; then continue; fi
      if project_is_archived "${id%%_*}"; then
        continue
      fi
      if [ -z "$(project_folder_for_number "${id%%_*}" || true)" ]; then
        MISSING_COUNT=$((MISSING_COUNT + 1))
        detail "  MISSING  $TARGET/$PROJECTS_ZONE/$id"
      else
        PRESENT_COUNT=$((PRESENT_COUNT + 1))
      fi
    done <<< "$(registry_entries)"
  fi

  # Folders at the root that are not zones
  allowed="$(zone_names | tr '\n' ',')"
  for entry in "$TARGET"/*; do
    if [ ! -d "$entry" ]; then continue; fi
    name="${entry##*/}"
    if is_housekeeping "$name"; then continue; fi
    if ! in_csv "$name" "$allowed"; then
      STRAY_COUNT=$((STRAY_COUNT + 1))
      detail "  STRAY    $entry (not a BDOS zone)"
    fi
  done

  # Non-standard folders directly inside a zone
  while IFS= read -r zone; do
    if [ ! -d "$TARGET/$zone" ]; then continue; fi
    if in_csv "$zone" "$FREE_ZONES"; then continue; fi
    allowed="$(zone_subfolders "$zone")"
    for entry in "$TARGET/$zone"/*; do
      if [ ! -d "$entry" ]; then continue; fi
      if ! in_csv "${entry##*/}" "$allowed"; then
        STRAY_COUNT=$((STRAY_COUNT + 1))
        detail "  STRAY    $entry (not a standard $zone folder; nest it inside one)"
      fi
    done
  done <<< "$(zone_names)"

  # Project naming and duplicate numbers
  if [ -d "$TARGET/$PROJECTS_ZONE" ]; then
    for entry in "$TARGET/$PROJECTS_ZONE"/*; do
      if [ ! -d "$entry" ]; then continue; fi
      name="${entry##*/}"
      if ! is_valid_project_id "$name"; then
        STRAY_COUNT=$((STRAY_COUNT + 1))
        detail "  NAMING   $entry (projects are named like 201_FINLYFLOW)"
        continue
      fi
      number="${name%%_*}"
      if in_csv "$number" "$seen_numbers"; then
        STRAY_COUNT=$((STRAY_COUNT + 1))
        detail "  NAMING   $entry (project number $number is used twice)"
      fi
      seen_numbers="$seen_numbers,$number"
    done
  fi
}

run_verify() {
  log "BDOS v$BDOS_VERSION - verify"
  log "Target: $TARGET"
  log ""

  if has_v1_layout; then
    log "This tree still has the old v1 layout (for example 001_PERSONAL or 750_VAULT)."
    log "See what would change:  ./$SCRIPT_NAME upgrade --target \"$TARGET\""
    exit 3
  fi

  check_tree

  log ""
  log "Verify complete: $PRESENT_COUNT present, $MISSING_COUNT missing, $STRAY_COUNT out of place, $NOTE_COUNT notes."
  if [ "$MISSING_COUNT" -gt 0 ]; then
    log "Create the missing folders with: ./$SCRIPT_NAME --target \"$TARGET\""
    exit 3
  fi
  if [ "$STRAY_COUNT" -gt 0 ]; then
    log "Out-of-place folders are only reported; move or rename them yourself."
    if [ "$STRICT" -eq 1 ]; then exit 4; fi
  else
    log "BDOS is complete and clean."
  fi
}

# ---------------------------------------------------------------------------
# status
# ---------------------------------------------------------------------------
count_lines() { # number of non-empty lines on stdin
  sed -e '/^$/d' | wc -l | tr -d ' '
}

run_status() {
  local inbox="$TARGET/800_INBOX" entry items=0 old=0 active archived

  log "BDOS v$BDOS_VERSION - status"
  log "Target: $TARGET"
  log ""
  if has_v1_layout; then
    log "  Structure  old v1 layout. See the plan: ./$SCRIPT_NAME upgrade --target \"$TARGET\""
    return 0
  fi

  if [ -d "$inbox" ]; then
    for entry in "$inbox"/* "$inbox"/.[!.]* "$inbox"/..?*; do
      if [ ! -e "$entry" ] && [ ! -L "$entry" ]; then continue; fi
      if is_housekeeping "${entry##*/}"; then continue; fi
      items=$((items + 1))
    done
    old="$(find "$inbox" -mindepth 1 -maxdepth 1 ! -name .DS_Store -mtime +7 | count_lines)"
    if [ "$items" -eq 0 ]; then
      log "  Inbox      empty"
    elif [ "$old" -gt 0 ]; then
      log "  Inbox      $items item(s), $old older than a week: time to sort"
    else
      log "  Inbox      $items item(s), none older than a week"
    fi
  else
    log "  Inbox      800_INBOX is missing"
  fi

  active="$(existing_project_folders | count_lines)"
  archived="$(archived_project_folders | count_lines)"
  log "  Projects   $active active, $archived archived"

  check_tree
  if [ "$MISSING_COUNT" -eq 0 ] && [ "$STRAY_COUNT" -eq 0 ]; then
    log "  Structure  complete and clean"
  else
    log "  Structure  $MISSING_COUNT missing, $STRAY_COUNT out of place. Details: ./$SCRIPT_NAME verify --target \"$TARGET\""
  fi
}

# ---------------------------------------------------------------------------
# archive
# ---------------------------------------------------------------------------
run_archive() {
  local item="$ARCHIVE_ITEM" relpath zone dest allowed

  while [ "${item%/}" != "$item" ]; do item="${item%/}"; done
  case "$item" in
    /*) ;;
    *)
      if [ -e "$PWD/$item" ] || [ -L "$PWD/$item" ]; then
        item="$PWD/$item"
      else
        item="$TARGET/$item"
      fi
      ;;
  esac
  case "$item/" in
    */../*|*/./*)
      warn "ERROR: give the plain path, without '.' or '..' segments."
      exit 2
      ;;
  esac
  case "$item" in
    "$TARGET"/?*) ;;
    *)
      warn "ERROR: '$item' is not inside $TARGET."
      exit 1
      ;;
  esac
  if [ ! -e "$item" ] && [ ! -L "$item" ]; then
    warn "ERROR: '$item' does not exist."
    exit 1
  fi

  relpath="$(rel "$item")"
  zone="${relpath%%/*}"
  if [ "$relpath" = "$zone" ]; then
    warn "ERROR: '$relpath' sits at the BDOS root; only things inside a zone can be archived."
    exit 1
  fi
  if ! in_csv "$zone" "$(zone_names | tr '\n' ',')"; then
    warn "ERROR: '$zone' is not a BDOS zone. Move '$relpath' into a zone first."
    exit 1
  fi
  if [ "$zone" = "900_ARCHIVE" ]; then
    warn "ERROR: '$relpath' is already in the archive."
    exit 1
  fi
  allowed="$(zone_subfolders "$zone")"
  if [ "${relpath#*/}" = "${relpath##*/}" ] && in_csv "${relpath##*/}" "$allowed"; then
    warn "ERROR: '$relpath' is a standard BDOS folder. Archive what is inside it instead."
    exit 1
  fi

  dest="$TARGET/900_ARCHIVE/$relpath"
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    warn "ERROR: 900_ARCHIVE/$relpath already exists. Nothing was moved."
    warn "Rename one of the two, then try again."
    exit 1
  fi

  log "BDOS v$BDOS_VERSION - archive"
  log "Target: $TARGET"
  log ""
  if [ "$DRY_RUN" -eq 1 ]; then
    log "  would move    $relpath  ->  900_ARCHIVE/$relpath"
    log ""
    log "Dry run: nothing was moved."
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$item" "$dest"
  log "  moved    $relpath  ->  900_ARCHIVE/$relpath"
  echo "Archived: $relpath -> 900_ARCHIVE/$relpath" | write_run_log "archive"
  log ""
  log "Done. To bring it back, move 900_ARCHIVE/$relpath to $relpath."
}

# ---------------------------------------------------------------------------
# new-project / save-projects
# ---------------------------------------------------------------------------
run_new_project() {
  local clean number="" name id existing

  if [ ! -d "$TARGET/$PROJECTS_ZONE" ]; then
    warn "ERROR: '$TARGET/$PROJECTS_ZONE' not found. Run ./$SCRIPT_NAME first to install BDOS."
    exit 1
  fi
  clean="$(normalise_project_name "$NEW_PROJECT_NAME")"
  case "$clean" in
    2[0-9][0-9]_?*) number="${clean%%_*}"; name="${clean#*_}" ;;
    *)              name="$clean" ;;
  esac
  if [ -z "$name" ]; then
    warn "ERROR: '$NEW_PROJECT_NAME' does not contain a usable project name."
    exit 2
  fi
  existing="$(project_folder_for_name "$name" || true)"
  if [ -n "$existing" ]; then
    warn "ERROR: a project named '$name' already exists: $TARGET/$PROJECTS_ZONE/$existing"
    exit 1
  fi
  if [ -n "$number" ]; then
    if [ "$number" -lt "$PROJECT_MIN" ]; then
      warn "ERROR: project numbers start at $PROJECT_MIN."
      exit 2
    fi
    existing="$(project_folder_for_number "$number" || true)"
    if [ -n "$existing" ]; then
      warn "ERROR: project number $number is already used by '$existing'."
      exit 1
    fi
    if project_is_archived "$number"; then
      warn "ERROR: project number $number belongs to an archived project."
      exit 1
    fi
  else
    number="$(next_project_number)"
    if [ "$number" -gt "$PROJECT_MAX" ]; then
      warn "ERROR: project numbers $PROJECT_MIN-$PROJECT_MAX are used up."
      exit 1
    fi
  fi

  id="${number}_${name}"
  log "BDOS v$BDOS_VERSION - new project"
  log "Target: $TARGET"
  log ""
  ensure_dir "$TARGET/$PROJECTS_ZONE/$id"
  append_to_registry "$id"
  echo "New project: $id" | write_run_log "new-project"
  log ""
  if [ "$DRY_RUN" -eq 1 ]; then
    log "Dry run: nothing was created."
  else
    log "Done. Project folder: $TARGET/$PROJECTS_ZONE/$id"
  fi
}

run_save_projects() {
  local folder id count=0

  if [ ! -d "$TARGET/$PROJECTS_ZONE" ]; then
    warn "ERROR: '$TARGET/$PROJECTS_ZONE' not found."
    exit 1
  fi
  log "BDOS v$BDOS_VERSION - save project list"
  log "Target: $TARGET"
  log ""
  while IFS= read -r folder; do
    if [ -z "$folder" ]; then continue; fi
    id="$(normalise_project_name "$folder")"
    if ! is_valid_project_id "$id"; then
      log "  skipped  $folder (not a project folder name)"
      continue
    fi
    append_to_registry "$id"
    count=$((count + 1))
  done <<< "$(existing_project_folders)"
  log ""
  log "Done. $count project folder(s) checked against $PROJECTS_FILE."
}

# ---------------------------------------------------------------------------
# upgrade (v1 -> v2)
# ---------------------------------------------------------------------------
say() { # print, and record in the upgrade log when applying
  printf '%s\n' "$1"
  if [ -n "$UPGRADE_LOG" ]; then printf '%s\n' "$1" >> "$UPGRADE_LOG"; fi
}

rel() { printf '%s' "${1:$((${#TARGET} + 1))}"; } # path relative to the root

# Does the tree under <dir> hold anything besides empty folders?
tree_has_files() {
  [ -n "$(find "$1" ! -type d ! -name .DS_Store -print 2>/dev/null | head -n 1)" ]
}

# Remove a tree that holds nothing but empty folders (and .DS_Store).
prune_empty_tree() {
  local dir="$1"
  REMOVED_COUNT=$((REMOVED_COUNT + 1))
  if [ "$APPLY" -ne 1 ]; then
    say "  remove empty   $(rel "$dir")"
    return 0
  fi
  find "$dir" -type f -name .DS_Store -exec rm -f {} +
  find "$dir" -depth -type d -exec rmdir {} +
  say "  removed empty  $(rel "$dir")"
}

# Move everything inside <src> into <dst>. Never overwrites: an entry that
# already exists at the destination as a file stays where it is.
merge_into() {
  local src="$1" dst="$2" entry name
  if [ ! -d "$src" ]; then return 0; fi
  if ! tree_has_files "$src"; then
    prune_empty_tree "$src"
    return 0
  fi
  if [ ! -e "$dst" ] && [ ! -L "$dst" ]; then
    MOVED_COUNT=$((MOVED_COUNT + 1))
    if [ "$APPLY" -eq 1 ]; then
      mkdir -p "$(dirname "$dst")"
      mv "$src" "$dst"
      say "  moved          $(rel "$src")  ->  $(rel "$dst")"
    else
      say "  move           $(rel "$src")  ->  $(rel "$dst")"
    fi
    return 0
  fi
  if [ ! -d "$dst" ]; then
    CONFLICT_COUNT=$((CONFLICT_COUNT + 1))
    say "  CONFLICT       $(rel "$src") stays: $(rel "$dst") exists and is not a folder"
    return 0
  fi
  for entry in "$src"/* "$src"/.[!.]* "$src"/..?*; do
    if [ ! -e "$entry" ] && [ ! -L "$entry" ]; then continue; fi
    name="${entry##*/}"
    if [ "$name" = ".DS_Store" ]; then continue; fi
    if [ "$entry" = "$dst" ]; then continue; fi
    if [ -d "$entry" ] && [ ! -L "$entry" ]; then
      merge_into "$entry" "$dst/$name"
    elif [ -e "$dst/$name" ] || [ -L "$dst/$name" ]; then
      CONFLICT_COUNT=$((CONFLICT_COUNT + 1))
      say "  CONFLICT       $(rel "$entry") stays: $(rel "$dst/$name") already exists"
    else
      MOVED_COUNT=$((MOVED_COUNT + 1))
      if [ "$APPLY" -eq 1 ]; then
        mv "$entry" "$dst/$name"
        say "  moved          $(rel "$entry")  ->  $(rel "$dst/$name")"
      else
        say "  move           $(rel "$entry")  ->  $(rel "$dst/$name")"
      fi
    fi
  done
  if [ "$APPLY" -eq 1 ] && ! tree_has_files "$src"; then
    find "$src" -type f -name .DS_Store -exec rm -f {} +
    find "$src" -depth -type d -exec rmdir {} +
  fi
}

move_file_to_dir() {
  local src="$1" dst_dir="$2" name
  if [ ! -f "$src" ]; then return 0; fi
  name="${src##*/}"
  if [ -e "$dst_dir/$name" ]; then
    CONFLICT_COUNT=$((CONFLICT_COUNT + 1))
    say "  CONFLICT       $(rel "$src") stays: $(rel "$dst_dir/$name") already exists"
    return 0
  fi
  MOVED_COUNT=$((MOVED_COUNT + 1))
  if [ "$APPLY" -eq 1 ]; then
    mkdir -p "$dst_dir"
    mv "$src" "$dst_dir/$name"
    say "  moved          $(rel "$src")  ->  $(rel "$dst_dir/$name")"
  else
    say "  move           $(rel "$src")  ->  $(rel "$dst_dir/$name")"
  fi
}

run_upgrade() {
  local src dst doc project existing number

  if ! has_v1_layout; then
    log "BDOS v$BDOS_VERSION - upgrade"
    log "Target: $TARGET"
    log ""
    log "Nothing to upgrade: no v1 folders found."
    return 0
  fi

  if [ "$APPLY" -eq 1 ]; then
    UPGRADE_LOG="$TARGET/.bdos_upgrade_$$.log"
    : > "$UPGRADE_LOG"
    say "BDOS v$BDOS_VERSION - upgrade v1 -> v2 (applying) $(timestamp)"
  else
    say "BDOS v$BDOS_VERSION - upgrade v1 -> v2 (plan only: nothing is changed)"
  fi
  say "Target: $TARGET"
  say ""

  # Generated v1 documents step aside so the v2 ones can be written.
  for doc in $V1_DOCS; do
    move_file_to_dir "$TARGET/$doc" "$TARGET/$V1_DOCS_ARCHIVE"
  done
  if [ -f "$TARGET/README.md" ] && grep -q "Installed by install_BDOS_v1" "$TARGET/README.md"; then
    move_file_to_dir "$TARGET/README.md" "$TARGET/$V1_DOCS_ARCHIVE"
    move_file_to_dir "$TARGET/AGENTS.md" "$TARGET/$V1_DOCS_ARCHIVE"
  fi

  while IFS='|' read -r src dst; do
    if [ -z "$src" ] || [ ! -d "$TARGET/$src" ]; then continue; fi
    case "$dst" in
      INBOX)
        merge_into "$TARGET/$src" "$TARGET/800_INBOX/FROM_V1_${src##*/}"
        ;;
      PROJECT:*)
        if ! tree_has_files "$TARGET/$src"; then
          prune_empty_tree "$TARGET/$src"
          continue
        fi
        project="${dst#PROJECT:}"
        existing="$(project_folder_for_name "$project" || true)"
        if [ -z "$existing" ]; then
          number="$(next_project_number)"
          if [ "$number" -gt "$PROJECT_MAX" ]; then
            CONFLICT_COUNT=$((CONFLICT_COUNT + 1))
            say "  CONFLICT       $src stays: no free project number"
            continue
          fi
          existing="${number}_${project}"
        fi
        merge_into "$TARGET/$src" "$TARGET/$PROJECTS_ZONE/$existing"
        ;;
      *)
        merge_into "$TARGET/$src" "$TARGET/$dst"
        ;;
    esac
  done <<< "$UPGRADE_SPEC"

  say ""
  if [ "$APPLY" -ne 1 ]; then
    say "Plan: $MOVED_COUNT move(s), $REMOVED_COUNT empty folder(s) to remove, $CONFLICT_COUNT conflict(s)."
    say "Folders merging into the same place are checked for name clashes again while applying;"
    say "a clash is never overwritten, the item simply stays where it is and is reported."
    say "Back up first, then run:  ./$SCRIPT_NAME upgrade --target \"$TARGET\" --apply"
    return 0
  fi

  say "Moved $MOVED_COUNT item(s), removed $REMOVED_COUNT empty folder(s), $CONFLICT_COUNT conflict(s). No file was overwritten or deleted."
  say ""
  log "Filling in the v2 structure:"
  if has_v1_layout; then
    warn "Some v1 folders are still there because of the conflicts above."
    warn "Resolve them by hand, then run ./$SCRIPT_NAME upgrade --apply again."
  else
    build_tree
  fi
  if [ -d "$TARGET/000_SYSTEM/030_CHANGELOG" ]; then
    mv "$UPGRADE_LOG" "$TARGET/000_SYSTEM/030_CHANGELOG/$(date +%Y-%m-%d_%H%M%S)_upgrade_$$.txt"
    log "The full list of moves is saved in 000_SYSTEM/030_CHANGELOG."
  else
    log "The full list of moves is saved in $UPGRADE_LOG"
  fi
  log "Items parked in 800_INBOX/FROM_V1_... need a home of your choosing."
  if [ "$CONFLICT_COUNT" -gt 0 ]; then exit 5; fi
  log "Check the result with: ./$SCRIPT_NAME verify --target \"$TARGET\""
}

case "$COMMAND" in
  install)       run_install ;;
  verify)        run_verify ;;
  status)        run_status ;;
  archive)       run_archive ;;
  new-project)   run_new_project ;;
  save-projects) run_save_projects ;;
  upgrade)       run_upgrade ;;
esac
exit 0
