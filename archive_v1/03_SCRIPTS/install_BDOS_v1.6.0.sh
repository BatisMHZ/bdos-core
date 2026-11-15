#!/bin/bash
#
# install_BDOS_v1.6.0.sh
#
# One-command installer for BDOS (Batis Digital Operating System).
# On a fresh Mac, run it with no arguments and the complete BDOS tree is
# created at ~/BDOS: every zone, every standard subfolder, every project
# folder listed in BDOS_PROJECTS.txt, plus the reference docs.
#
#   ./install_BDOS_v1.6.0.sh                 install to ~/BDOS
#   ./install_BDOS_v1.6.0.sh --verify        check ~/BDOS is complete
#   ./install_BDOS_v1.6.0.sh --new-project "My Idea"
#
# It only ever creates folders and a few write-once reference files. It
# never deletes, overwrites, moves or renames anything, never touches
# DDOS, and is safe to re-run as often as you like (idempotent).
#
# Written for the bash that ships with macOS (3.2): no associative
# arrays, no mapfile, no case-conversion expansions.
#
# The DDOS -> BDOS migration tool (--audit/--plan/--apply/--verify/
# --rollback, per MIGRATION_SAFETY_POLICY.md) is a different, not-yet-
# built script. This installer does not migrate anything.
#
# Exit codes:
#   0  success
#   1  safety abort (forbidden target, unsafe existing content, etc.)
#   2  bad arguments
#   3  verify found missing folders
#   4  verify --strict found folders that are not part of the standard
#
set -euo pipefail
LC_ALL=C
export LC_ALL

SCRIPT_VERSION="1.6.0"
SCRIPT_NAME="$(basename "$0")"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# ---------------------------------------------------------------------------
# Canonical structure (single source of truth)
#
# One line per zone: ZONE|SUB,SUB,...   The installer, --verify and the
# generated CANONICAL_STRUCTURE.md are all built from this one list, so
# they cannot drift apart. @YEAR is replaced with the current year.
# ---------------------------------------------------------------------------
read -r -d '' STRUCTURE_SPEC <<'EOF' || true
000_SYSTEM|01_README,02_FOLDER_STRUCTURE,03_NAMING_RULES,04_SOPS,05_TEMPLATES,06_AUTOMATIONS,07_BACKUPS,08_SECURITY_PRIVACY,09_CHANGELOG
001_PERSONAL|01_ID_AND_LEGAL,02_HEALTH,03_HOME,04_VEHICLE,05_EDUCATION,06_TRAVEL,07_PERSONAL_FINANCE,99_ARCHIVE
100_BUSINESS|01_COMPANY_LEGAL,02_TAX_ACCOUNTING,03_BANKING_INSURANCE,04_CLIENTS,05_CONTRACTS,06_OPERATIONS,07_BRAND,99_ARCHIVE
200_PROJECTS|
300_CONTENT|01_CHANNELS,02_CONTENT_PIPELINE,02_CONTENT_PIPELINE/IDEAS,02_CONTENT_PIPELINE/RESEARCH,02_CONTENT_PIPELINE/SCRIPTS,02_CONTENT_PIPELINE/PRODUCTION,02_CONTENT_PIPELINE/PUBLISHED,02_CONTENT_PIPELINE/PERFORMANCE,99_ARCHIVE
400_ASSETS|01_BRAND_ASSETS,02_IMAGES,03_VIDEO,04_AUDIO,05_FONTS,06_TEMPLATES,07_LICENSES,99_ARCHIVE
500_AGENTS|00_AGENT_RULES,01_PROMPTS,02_WORKFLOWS,03_AGENT_OUTPUTS,04_TOOL_CONFIGS,05_MEMORY_AND_CONTEXT,99_ARCHIVE
600_FINANCE|01_PERSONAL_BUDGET,02_BUSINESS_BUDGET,03_INVOICES,04_RECEIPTS,05_TAX_YEAR,05_TAX_YEAR/@YEAR,99_ARCHIVE
700_REFERENCE|01_LEARNING,02_TECHNOLOGY,03_BUSINESS,04_DESIGN,05_MARKET_RESEARCH,06_DOCUMENTATION,99_ARCHIVE
750_VAULT|01_DECISIONS,02_IDEAS,03_NOTES,04_CONTACTS,05_PLAYBOOKS,06_REUSABLE_RESOURCES
800_INBOX|01_TO_SORT,02_FROM_AGENTS,03_FROM_DOWNLOADS,04_NEEDS_DECISION
900_ARCHIVE|01_COMPLETED_PROJECTS,02_OLD_BUSINESS,03_OLD_PERSONAL,04_OLD_CONTENT,05_MIGRATIONS,06_SYSTEM_DOCUMENTS,99_DO_NOT_DELETE
EOF

CURRENT_YEAR="$(date +%Y)"

# Optional subfolders for a project, created only with --scaffold.
# By default a project is one bare numbered folder (e.g. 201_FINLYFLOW)
# that you organise freely inside.
PROJECT_SCAFFOLD="00_PROJECT_CONTROL,01_STRATEGY,02_RESEARCH,03_DESIGN,04_DEVELOPMENT,05_CONTENT,06_MARKETING,07_LEGAL_FINANCE,08_DELIVERABLES,99_ARCHIVE"

PROJECTS_ZONE="200_PROJECTS"
PROJECT_MIN=201
PROJECT_MAX=299

# ---------------------------------------------------------------------------
# Args
# ---------------------------------------------------------------------------
TARGET="$HOME/BDOS"
PROJECTS_FILE="$SCRIPT_DIR/BDOS_PROJECTS.txt"
PROJECTS_FILE_EXPLICIT=0
MODE="install"          # install | verify | new-project | save-projects
DRY_RUN=0
WITH_DOCS=1
WITH_PROJECTS=1
FORCE=0
STRICT=0
SCAFFOLD=0
NEW_PROJECT_NAME=""

usage() {
  cat <<USAGE
$SCRIPT_NAME v$SCRIPT_VERSION - BDOS installer

Fresh Mac, one command:
  ./$SCRIPT_NAME                      Build the complete BDOS tree at ~/BDOS

Everyday commands:
  ./$SCRIPT_NAME --verify             Check the tree; report missing or stray folders
  ./$SCRIPT_NAME --new-project NAME   Add the next numbered project (e.g. 206_NAME)
  ./$SCRIPT_NAME --save-projects      Record project folders found on disk into
                                       BDOS_PROJECTS.txt (run before wiping a Mac)

Options:
  --target <path>        BDOS root to work on. Default: ~/BDOS
                          (e.g. --target /Volumes/FSM-BDOS for the external drive)
  --dry-run              Show what would be created; create nothing.
  --scaffold             Also create the standard project subfolders
                          (00_PROJECT_CONTROL ... 99_ARCHIVE) inside the
                          project folders this run creates.
  --projects-file <file> Project list to use. Default: BDOS_PROJECTS.txt
                          next to this script.
  --no-projects          Do not create project folders from the list.
  --no-docs              Skip the reference docs (README, AGENTS, structure,
                          naming rules) and the install log.
  --strict               With --verify: exit 4 if stray folders are found.
  --force                Allow installing into a non-empty folder that does
                          not look like a BDOS root. Never overrides the
                          DDOS guard.
  --version              Print the version.
  --help                 Show this help text.

Safe by design: creates folders and write-once reference files only.
Never deletes, overwrites, moves or renames. Refuses any path containing
DDOS. Re-running fills in whatever is missing and leaves the rest alone.
USAGE
}

need_value() {
  if [ "$#" -lt 2 ] || [ -z "${2:-}" ]; then
    echo "ERROR: $1 needs a value." >&2
    exit 2
  fi
}

set_mode() {
  if [ "$MODE" != "install" ] && [ "$MODE" != "$1" ]; then
    echo "ERROR: use only one of --verify, --new-project, --save-projects." >&2
    exit 2
  fi
  MODE="$1"
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --target)        need_value "$@"; TARGET="$2"; shift 2 ;;
    --projects-file) need_value "$@"; PROJECTS_FILE="$2"; PROJECTS_FILE_EXPLICIT=1; shift 2 ;;
    --new-project)   need_value "$@"; set_mode "new-project"; NEW_PROJECT_NAME="$2"; shift 2 ;;
    --verify)        set_mode "verify"; shift ;;
    --save-projects) set_mode "save-projects"; shift ;;
    --dry-run)       DRY_RUN=1; shift ;;
    --scaffold)      SCAFFOLD=1; shift ;;
    --no-projects)   WITH_PROJECTS=0; shift ;;
    --no-docs)       WITH_DOCS=0; shift ;;
    --strict)        STRICT=1; shift ;;
    --force)         FORCE=1; shift ;;
    --version)       echo "$SCRIPT_VERSION"; exit 0 ;;
    --help|-h)       usage; exit 0 ;;
    *)
      echo "Unknown argument: $1" >&2
      echo "Run ./$SCRIPT_NAME --help for usage." >&2
      exit 2
      ;;
  esac
done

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
# Safety guards: never DDOS, never a path that is too broad
# ---------------------------------------------------------------------------
TARGET_UPPER="$(printf '%s' "$TARGET" | tr '[:lower:]' '[:upper:]')"
case "$TARGET_UPPER" in
  */DDOS*)
    echo "SAFETY ABORT: target '$TARGET' touches DDOS. This installer only" >&2
    echo "creates a BDOS root; it never writes into or near DDOS." >&2
    exit 1
    ;;
esac
case "$TARGET" in
  */..|*/../*|*/.|*/./*)
    echo "SAFETY ABORT: target '$TARGET' contains '.' or '..' segments." >&2
    echo "Give the plain path instead." >&2
    exit 1
    ;;
esac
HOME_CLEAN="${HOME%/}"
case "$TARGET" in
  /|"$HOME_CLEAN"|/Users|/Volumes|/System|/System/*|/Library|/Library/*|/Applications|/Applications/*|/usr|/usr/*|/bin|/sbin|/etc|/var|/private|/tmp|/home|/root)
    echo "SAFETY ABORT: refusing to use '$TARGET' as a BDOS root (too broad)." >&2
    echo "Use a dedicated folder such as ~/BDOS or /Volumes/<drive>." >&2
    exit 1
    ;;
esac
case "$TARGET" in
  "$HOME_CLEAN"/Library|"$HOME_CLEAN"/Library/*|"$HOME_CLEAN"/Desktop|"$HOME_CLEAN"/Documents|"$HOME_CLEAN"/Downloads)
    echo "SAFETY ABORT: refusing to use '$TARGET' as a BDOS root." >&2
    echo "Use a dedicated folder such as ~/BDOS or /Volumes/<drive>." >&2
    exit 1
    ;;
esac

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
CREATED_COUNT=0
PRESENT_COUNT=0
MISSING_COUNT=0
STRAY_COUNT=0
NOTE_COUNT=0

log()  { printf '%s\n' "$1"; }
warn() { printf '%s\n' "$1" >&2; }

# Folders macOS creates on its own; they never count as "content".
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

zone_subfolders() { # prints the top-level subfolder names of a zone as CSV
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
  return 1
}

target_has_foreign_content() {
  local entry name
  for entry in "$TARGET"/* "$TARGET"/.[!.]* "$TARGET"/..?*; do
    if [ ! -e "$entry" ] && [ ! -L "$entry" ]; then continue; fi
    name="${entry##*/}"
    if is_housekeeping "$name"; then continue; fi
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
  if [ "$MODE" = "verify" ]; then
    MISSING_COUNT=$((MISSING_COUNT + 1))
    log "  MISSING  $dir"
    return 0
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    CREATED_COUNT=$((CREATED_COUNT + 1))
    log "  would create  $dir"
  else
    mkdir -p "$dir"
    CREATED_COUNT=$((CREATED_COUNT + 1))
    log "  created  $dir"
  fi
}

# Write a file only if it does not exist yet. Content comes from stdin.
write_once() {
  local file="$1"
  if [ -e "$file" ]; then
    cat > /dev/null
    return 0
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    cat > /dev/null
    log "  would write   $file"
    return 0
  fi
  cat > "$file"
  log "  wrote    $file"
}

timestamp() { date '+%Y-%m-%d %H:%M %Z'; }

write_run_log() { # write_run_log <kind> ; extra lines on stdin
  local kind="$1" dir="$TARGET/000_SYSTEM/09_CHANGELOG" file
  if [ "$WITH_DOCS" -ne 1 ] || [ "$DRY_RUN" -eq 1 ] || [ ! -d "$dir" ]; then
    cat > /dev/null
    return 0
  fi
  # PID suffix keeps the filename unique even for two runs in one second.
  file="$dir/${kind}_log_$(date +%Y%m%d_%H%M%S)_$$.txt"
  {
    echo "BDOS $kind run: $(timestamp)"
    echo "Script: $SCRIPT_NAME v$SCRIPT_VERSION"
    echo "Target: $TARGET"
    cat
  } > "$file"
  log "  wrote    $file"
}

# ---------------------------------------------------------------------------
# Project helpers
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

# Lines of the project list, comments and blanks removed.
registry_entries() {
  if [ ! -f "$PROJECTS_FILE" ]; then return 0; fi
  tr -d '\r' < "$PROJECTS_FILE" \
    | sed -e 's/#.*$//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' \
    | sed -e '/^$/d'
}

# Name of the existing folder that already uses project number <n>, if any.
project_folder_for_number() {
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

scaffold_project() {
  local project_dir="$1" sub
  local -a parts
  IFS=',' read -ra parts <<< "$PROJECT_SCAFFOLD"
  for sub in "${parts[@]}"; do
    ensure_dir "$project_dir/$sub"
  done
}

# Create one project folder from an ID such as 201_FINLYFLOW. If a folder
# with the same number already exists under a different spelling (for
# example 201_Finlyflow), it is accepted as that project and left alone.
ensure_project() {
  local id="$1" number existing
  number="${id%%_*}"
  existing="$(project_folder_for_number "$number" || true)"
  if [ -n "$existing" ]; then
    PRESENT_COUNT=$((PRESENT_COUNT + 1))
    if [ "$existing" != "$id" ]; then
      NOTE_COUNT=$((NOTE_COUNT + 1))
      log "  note     project $number exists as '$existing' (list says '$id'); left as is"
    fi
    return 0
  fi
  ensure_dir "$TARGET/$PROJECTS_ZONE/$id"
  if [ "$SCAFFOLD" -eq 1 ]; then
    scaffold_project "$TARGET/$PROJECTS_ZONE/$id"
  fi
}

# ---------------------------------------------------------------------------
# Reference docs (all write-once)
# ---------------------------------------------------------------------------
write_docs() {
  local zone subs sub

  {
    echo "# BDOS Canonical Structure"
    echo ""
    echo "Generated by $SCRIPT_NAME v$SCRIPT_VERSION on $(timestamp)."
    echo "Written once, on first install, and never overwritten by later"
    echo "runs, so it is safe to hand-edit. The installer itself builds from"
    echo "the STRUCTURE_SPEC embedded in the script, which mirrors the BDOS"
    echo "FMS Master Guide."
    echo ""
    while IFS='|' read -r zone subs; do
      if [ -z "$zone" ]; then continue; fi
      echo "## $zone"
      echo ""
      if [ -n "$subs" ]; then
        local -a parts
        IFS=',' read -ra parts <<< "$subs"
        for sub in "${parts[@]}"; do
          echo "- ${sub//@YEAR/$CURRENT_YEAR}"
        done
      else
        echo "One numbered folder per project (201_FINLYFLOW, 202_...)."
        echo "No fixed subfolders: organise each project freely inside."
      fi
      echo ""
    done <<< "$STRUCTURE_SPEC"
  } | write_once "$TARGET/000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md"

  write_once "$TARGET/README.md" <<EOF
# BDOS

Batis Digital Operating System. Installed by $SCRIPT_NAME v$SCRIPT_VERSION on $(timestamp).

| Zone | What lives here |
|---|---|
| \`000_SYSTEM\` | System governance, templates, backups, changelog |
| \`001_PERSONAL\` | Private records and life administration |
| \`100_BUSINESS\` | Business operations, clients, legal and brand |
| \`200_PROJECTS\` | Active projects, one numbered folder each |
| \`300_CONTENT\` | Channels and content-production pipeline |
| \`400_ASSETS\` | Reusable brand, media, fonts, licences, templates |
| \`500_AGENTS\` | AI rules, prompts, workflows and agent outputs |
| \`600_FINANCE\` | Budgets, invoices, receipts and tax material |
| \`700_REFERENCE\` | Learning, technology, research and reference material |
| \`750_VAULT\` | Decisions, ideas, notes, playbooks and reusable knowledge |
| \`800_INBOX\` | The only unsorted area: items waiting to be filed |
| \`900_ARCHIVE\` | Completed, legacy and migration archives |

- Full folder list: \`000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md\`
- Naming rules: \`000_SYSTEM/03_NAMING_RULES/NAMING_RULES.md\`
- Rules for AI agents: \`AGENTS.md\`
- Not sure where something goes? Put it in \`800_INBOX/01_TO_SORT\` and file it within the week.
EOF

  write_once "$TARGET/000_SYSTEM/03_NAMING_RULES/NAMING_RULES.md" <<'EOF'
# BDOS Naming Rules

## Files

`YYYY-MM-DD_subject_optional-version.ext`

```text
2026-08-08_BDOS_FMS_MASTER_GUIDE_v1.5.md
2026-08-08_finlyflow-homepage-wireframe_v02.fig
2026-08_Receipt_Adobe.pdf
```

Never `final-final`, `new`, or unlabelled copies.

## Folders

- Zones and their standard subfolders: leading-zero number plus UPPERCASE_SNAKE_CASE (`600_FINANCE/04_RECEIPTS`).
- Projects: three-digit ID plus UPPERCASE_SNAKE_CASE name (`201_FINLYFLOW`). Numbers run 201-299 and are never reused.
- Inside a project there are no required numbered subfolders. Organise freely.

## Versions

Never overwrite a versioned file in place. Save the new version under its own name, confirm it, then move the old one to the zone's `99_ARCHIVE` (or `900_ARCHIVE/06_SYSTEM_DOCUMENTS` for system documents).
EOF

  agents_text | write_once "$TARGET/AGENTS.md"
  agents_text | write_once "$TARGET/500_AGENTS/00_AGENT_RULES/AGENTS.md"
}

# Kept identical to 02_SYSTEM_TEMPLATES/AGENTS.md in the BDOS FMS project
# (the test suite checks this).
agents_text() {
  cat <<'EOF'
# BDOS Agent Rules

Agents may read, analyse, propose, draft and create clearly labelled outputs. They must ask for approval before deleting, overwriting, moving, renaming, uploading, publishing, sending messages, changing credentials, installing software, or changing a Git remote/history.

Default destination for agent-created files: `800_INBOX/02_FROM_AGENTS`, unless the user assigns a specific project location. This applies to general work product — drafts, research, reports, code, analysis. `500_AGENTS/03_AGENT_OUTPUTS` is reserved for artifacts about the agent system itself (run logs, generated prompts, workflow exports, evaluation results), not for outputs of a specific task.

For every file operation, agents must state the exact target and preserve the original unless approval explicitly authorises replacement. Sensitive personal, financial, legal and credential material must be treated as private and never copied outside the authorised environment.
EOF
}

# ---------------------------------------------------------------------------
# Pre-flight
# ---------------------------------------------------------------------------
if [ -e "$TARGET" ] && [ ! -d "$TARGET" ]; then
  warn "SAFETY ABORT: target '$TARGET' exists and is not a folder."
  exit 1
fi

if [ "$MODE" != "install" ]; then
  if [ ! -d "$TARGET" ]; then
    warn "ERROR: '$TARGET' does not exist. Run ./$SCRIPT_NAME first to install BDOS."
    exit 1
  fi
fi

if [ "$PROJECTS_FILE_EXPLICIT" -eq 1 ] && [ ! -f "$PROJECTS_FILE" ] && [ "$MODE" != "save-projects" ]; then
  warn "ERROR: project list '$PROJECTS_FILE' not found."
  exit 2
fi

# ---------------------------------------------------------------------------
# Mode: verify
# ---------------------------------------------------------------------------
run_verify() {
  local zone subs sub entry name allowed id number seen_numbers=""

  log "BDOS v$SCRIPT_VERSION - verify"
  log "Target: $TARGET"
  log ""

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
              log "  note     no $CURRENT_YEAR folder yet in $zone/${sub%/*} (re-run the installer to add it)"
            fi
            ;;
          *) ensure_dir "$TARGET/$zone/$sub" ;;
        esac
      done
    fi
  done <<< "$STRUCTURE_SPEC"

  # Projects from the list
  if [ "$WITH_PROJECTS" -eq 1 ]; then
    while IFS= read -r id; do
      if [ -z "$id" ]; then continue; fi
      if ! is_valid_project_id "$id"; then continue; fi
      number="${id%%_*}"
      name="$(project_folder_for_number "$number" || true)"
      if [ -z "$name" ]; then
        MISSING_COUNT=$((MISSING_COUNT + 1))
        log "  MISSING  $TARGET/$PROJECTS_ZONE/$id"
      else
        PRESENT_COUNT=$((PRESENT_COUNT + 1))
      fi
    done <<< "$(registry_entries)"
  fi

  # Stray folders at the root
  allowed="$(zone_names | tr '\n' ',')"
  for entry in "$TARGET"/*; do
    if [ ! -d "$entry" ]; then continue; fi
    name="${entry##*/}"
    if is_housekeeping "$name"; then continue; fi
    if ! in_csv "$name" "$allowed"; then
      STRAY_COUNT=$((STRAY_COUNT + 1))
      log "  STRAY    $entry (not a BDOS zone)"
    fi
  done

  # Stray folders one level inside each zone
  while IFS= read -r zone; do
    if [ ! -d "$TARGET/$zone" ]; then continue; fi
    if [ "$zone" = "$PROJECTS_ZONE" ]; then continue; fi
    allowed="$(zone_subfolders "$zone")"
    for entry in "$TARGET/$zone"/*; do
      if [ ! -d "$entry" ]; then continue; fi
      name="${entry##*/}"
      if ! in_csv "$name" "$allowed"; then
        STRAY_COUNT=$((STRAY_COUNT + 1))
        log "  STRAY    $entry (not a standard $zone subfolder)"
      fi
    done
  done <<< "$(zone_names)"

  # Project folder naming and duplicate numbers
  if [ -d "$TARGET/$PROJECTS_ZONE" ]; then
    for entry in "$TARGET/$PROJECTS_ZONE"/*; do
      if [ ! -d "$entry" ]; then continue; fi
      name="${entry##*/}"
      if ! is_valid_project_id "$name"; then
        STRAY_COUNT=$((STRAY_COUNT + 1))
        log "  NAMING   $entry (project folders are named like 201_FINLYFLOW: number, underscore, UPPERCASE name)"
        continue
      fi
      number="${name%%_*}"
      if in_csv "$number" "$seen_numbers"; then
        STRAY_COUNT=$((STRAY_COUNT + 1))
        log "  STRAY    $entry (project number $number is used twice)"
      fi
      seen_numbers="$seen_numbers,$number"
    done
  fi

  log ""
  log "Verify complete: $PRESENT_COUNT present, $MISSING_COUNT missing, $STRAY_COUNT stray, $NOTE_COUNT notes."
  if [ "$MISSING_COUNT" -gt 0 ]; then
    log "Fix missing folders by re-running: ./$SCRIPT_NAME --target \"$TARGET\""
    exit 3
  fi
  if [ "$STRAY_COUNT" -gt 0 ]; then
    log "Stray and misnamed folders are reported only; nothing was changed. Rename or move them yourself."
    if [ "$STRICT" -eq 1 ]; then exit 4; fi
  else
    log "BDOS is complete and clean."
  fi
  exit 0
}

# ---------------------------------------------------------------------------
# Mode: new-project
# ---------------------------------------------------------------------------
run_new_project() {
  local raw="$NEW_PROJECT_NAME" clean number="" name id max existing other

  if [ ! -d "$TARGET/$PROJECTS_ZONE" ]; then
    warn "ERROR: '$TARGET/$PROJECTS_ZONE' not found. Run ./$SCRIPT_NAME first to install BDOS."
    exit 1
  fi

  clean="$(normalise_project_name "$raw")"
  case "$clean" in
    2[0-9][0-9]_?*) number="${clean%%_*}"; name="${clean#*_}" ;;
    *)              name="$clean" ;;
  esac
  if [ -z "$name" ]; then
    warn "ERROR: '$raw' does not contain a usable project name."
    exit 2
  fi

  # Refuse a second project with the same name.
  while IFS= read -r existing; do
    if [ -z "$existing" ]; then continue; fi
    other="$(normalise_project_name "${existing#*_}")"
    if [ "$other" = "$name" ]; then
      warn "ERROR: a project named '$name' already exists: $TARGET/$PROJECTS_ZONE/$existing"
      exit 1
    fi
  done <<< "$(existing_project_folders)"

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
  else
    # Next number after the highest ever used (on disk or in the list),
    # so a retired project's number is never handed out again.
    max=$((PROJECT_MIN - 1))
    while IFS= read -r existing; do
      case "$existing" in
        2[0-9][0-9]_*)
          if [ "${existing%%_*}" -gt "$max" ]; then max="${existing%%_*}"; fi
          ;;
      esac
    done <<< "$(existing_project_folders; registry_entries)"
    number=$((max + 1))
    if [ "$number" -gt "$PROJECT_MAX" ]; then
      warn "ERROR: project numbers $PROJECT_MIN-$PROJECT_MAX are used up."
      exit 1
    fi
  fi

  id="${number}_${name}"
  log "BDOS v$SCRIPT_VERSION - new project"
  log "Target: $TARGET"
  log ""
  ensure_dir "$TARGET/$PROJECTS_ZONE/$id"
  if [ "$SCAFFOLD" -eq 1 ]; then
    scaffold_project "$TARGET/$PROJECTS_ZONE/$id"
  fi
  append_to_registry "$id"
  echo "New project: $id" | write_run_log "project"
  log ""
  if [ "$DRY_RUN" -eq 1 ]; then
    log "Dry run: nothing was created."
  else
    log "Done. Project folder: $TARGET/$PROJECTS_ZONE/$id"
  fi
  exit 0
}

# Add an ID to the project list (append-only) unless it is already there.
append_to_registry() {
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
    if ! { echo "# BDOS project list - one project folder per line (e.g. 201_FINLYFLOW)."; \
           echo "# The installer recreates these inside 200_PROJECTS on a new Mac."; } > "$PROJECTS_FILE" 2>/dev/null; then
      warn "  note     could not create $PROJECTS_FILE; add '$id' to your project list by hand"
      return 0
    fi
  fi
  # Make sure the file ends with a newline before appending.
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
# Mode: save-projects
# ---------------------------------------------------------------------------
run_save_projects() {
  local folder id count=0

  if [ ! -d "$TARGET/$PROJECTS_ZONE" ]; then
    warn "ERROR: '$TARGET/$PROJECTS_ZONE' not found."
    exit 1
  fi
  log "BDOS v$SCRIPT_VERSION - save project list"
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
  exit 0
}

# ---------------------------------------------------------------------------
# Mode: install
# ---------------------------------------------------------------------------
run_install() {
  local zone subs sub id bad=0

  if [ -d "$TARGET" ] && target_has_foreign_content; then
    if ! looks_like_bdos_root && [ "$FORCE" -ne 1 ]; then
      warn "SAFETY ABORT: '$TARGET' already contains files or folders and does"
      warn "not look like a BDOS root (no zone folder such as 000_SYSTEM found)."
      warn "Choose an empty folder, or re-run with --force if this is intended."
      exit 1
    fi
  fi

  if [ "$DRY_RUN" -eq 1 ]; then
    log "BDOS v$SCRIPT_VERSION - install (dry run: nothing will be created)"
  else
    log "BDOS v$SCRIPT_VERSION - install"
  fi
  log "Target: $TARGET"
  log ""

  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$TARGET"
  fi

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

  log ""
  if [ "$DRY_RUN" -eq 1 ]; then
    log "Dry run complete. Would create $CREATED_COUNT folder(s); $PRESENT_COUNT already present."
    log "Nothing was created."
  else
    log "Done. Created $CREATED_COUNT folder(s); $PRESENT_COUNT already present."
    log "Nothing was deleted, overwritten, moved or renamed."
    log "Check it any time with: ./$SCRIPT_NAME --target \"$TARGET\" --verify"
  fi
  if [ "$bad" -gt 0 ]; then
    warn "$bad line(s) in the project list were skipped; see above."
  fi
  exit 0
}

case "$MODE" in
  verify)        run_verify ;;
  new-project)   run_new_project ;;
  save-projects) run_save_projects ;;
  *)             run_install ;;
esac
