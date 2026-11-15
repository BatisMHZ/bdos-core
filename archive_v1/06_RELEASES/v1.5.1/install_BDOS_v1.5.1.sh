#!/usr/bin/env bash
#
# install_BDOS_v1.5.1.sh
#
# Creates a clean BDOS (Batis Digital Operating System) root at a target
# path, per BDOS_FMS_v1.5_MASTER_GUIDE.md. This is the INSTALLER only:
# it creates empty, labelled folders (and optional reference docs). It
# never touches DDOS or any other existing data, never deletes, never
# overwrites, and is safe to re-run (idempotent).
#
# The separate DDOS -> BDOS migration tool (--audit/--plan/--apply/
# --verify/--rollback, per MIGRATION_SAFETY_POLICY.md) is a different,
# not-yet-built script. This installer does not migrate anything.
#
# Usage:
#   ./install_BDOS_v1.5.1.sh --target <path> [--dry-run] [--no-docs] [--force]
#   ./install_BDOS_v1.5.1.sh --target <path> --verify
#   ./install_BDOS_v1.5.1.sh --help
#
# Exit codes:
#   0  success
#   1  safety abort (forbidden target, unsafe existing content, etc.)
#   2  bad arguments
#   3  verify found missing folders
#
set -euo pipefail

SCRIPT_VERSION="1.5.1"
SCRIPT_NAME="$(basename "$0")"

# ---------------------------------------------------------------------------
# Canonical structure (single source of truth)
#
# Each entry is "ZONE_FOLDER/SUBFOLDER". Zones with no subfolders listed
# still get created as a bare directory. This list is what both the
# installer and --verify check against, and what the generated
# CANONICAL_STRUCTURE.md doc is built from, so the three can never drift
# apart from each other.
# ---------------------------------------------------------------------------
read -r -d '' STRUCTURE_SPEC <<'EOF' || true
000_SYSTEM|01_README,02_FOLDER_STRUCTURE,03_NAMING_RULES,04_SOPS,05_TEMPLATES,06_AUTOMATIONS,07_BACKUPS,08_SECURITY_PRIVACY,09_CHANGELOG
001_PERSONAL|01_ID_AND_LEGAL,02_HEALTH,03_HOME,04_VEHICLE,05_EDUCATION,06_TRAVEL,07_PERSONAL_FINANCE,99_ARCHIVE
100_BUSINESS|01_COMPANY_LEGAL,02_TAX_ACCOUNTING,03_BANKING_INSURANCE,04_CLIENTS,05_CONTRACTS,06_OPERATIONS,07_BRAND,99_ARCHIVE
200_PROJECTS|
300_CONTENT|01_CHANNELS,02_CONTENT_PIPELINE/IDEAS,02_CONTENT_PIPELINE/RESEARCH,02_CONTENT_PIPELINE/SCRIPTS,02_CONTENT_PIPELINE/PRODUCTION,02_CONTENT_PIPELINE/PUBLISHED,02_CONTENT_PIPELINE/PERFORMANCE,99_ARCHIVE
400_ASSETS|01_BRAND_ASSETS,02_IMAGES,03_VIDEO,04_AUDIO,05_FONTS,06_TEMPLATES,07_LICENSES,99_ARCHIVE
500_AGENTS|00_AGENT_RULES,01_PROMPTS,02_WORKFLOWS,03_AGENT_OUTPUTS,04_TOOL_CONFIGS,05_MEMORY_AND_CONTEXT,99_ARCHIVE
600_FINANCE|01_PERSONAL_BUDGET,02_BUSINESS_BUDGET,03_INVOICES,04_RECEIPTS,05_TAX_YEAR/__CURRENT_YEAR__,99_ARCHIVE
700_REFERENCE|01_LEARNING,02_TECHNOLOGY,03_BUSINESS,04_DESIGN,05_MARKET_RESEARCH,06_DOCUMENTATION,99_ARCHIVE
750_VAULT|01_DECISIONS,02_IDEAS,03_NOTES,04_CONTACTS,05_PLAYBOOKS,06_REUSABLE_RESOURCES
800_INBOX|01_TO_SORT,02_FROM_AGENTS,03_FROM_DOWNLOADS,04_NEEDS_DECISION
900_ARCHIVE|01_COMPLETED_PROJECTS,02_OLD_BUSINESS,03_OLD_PERSONAL,04_OLD_CONTENT,05_MIGRATIONS,06_SYSTEM_DOCUMENTS,99_DO_NOT_DELETE
EOF

CURRENT_YEAR="$(date +%Y)"
STRUCTURE_SPEC="${STRUCTURE_SPEC//__CURRENT_YEAR__/$CURRENT_YEAR}"

# ---------------------------------------------------------------------------
# Forbidden targets: this installer must never be pointed at DDOS or at
# filesystem roots. It creates a NEW root; it does not touch legacy data.
# ---------------------------------------------------------------------------
FORBIDDEN_SUBSTRINGS=("/DDOS" "/DDOS/" "DDOS/200_PROJECTS")

# ---------------------------------------------------------------------------
# Args
# ---------------------------------------------------------------------------
TARGET=""
DRY_RUN=0
WITH_DOCS=1
FORCE=0
VERIFY=0

usage() {
  cat <<USAGE
$SCRIPT_NAME v$SCRIPT_VERSION

Usage:
  $SCRIPT_NAME --target <path> [--dry-run] [--no-docs] [--force]
  $SCRIPT_NAME --target <path> --verify
  $SCRIPT_NAME --help

Options:
  --target <path>   Required. Root path where the BDOS tree will be created.
  --dry-run         Print what would be created; create nothing.
  --no-docs         Skip generating README.md / CANONICAL_STRUCTURE.md.
  --force           Allow running against a non-empty target that does not
                     already look like a BDOS root. Never overrides the
                     DDOS guard.
  --verify          Check an existing target against the canonical
                     structure and report anything missing. Creates
                     nothing.
  --help            Show this help text.

This script only ever creates directories and, optionally, a small number
of reference markdown files. It never deletes, overwrites, moves, or
touches anything outside <path>, and it refuses to run against any path
containing DDOS.
USAGE
}

if [ "$#" -eq 0 ]; then
  usage
  exit 2
fi

while [ "$#" -gt 0 ]; do
  case "$1" in
    --target)
      TARGET="${2:-}"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --no-docs)
      WITH_DOCS=0
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    --verify)
      VERIFY=1
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      usage
      exit 2
      ;;
  esac
done

if [ -z "$TARGET" ]; then
  echo "ERROR: --target <path> is required." >&2
  exit 2
fi

# Normalise trailing slash (but never let "/" collapse to an empty string,
# which would defeat the root-path guard below)
TARGET="${TARGET%/}"
[ -z "$TARGET" ] && TARGET="/"

# ---------------------------------------------------------------------------
# Safety guard: never DDOS, never obviously wrong paths
# ---------------------------------------------------------------------------
for frag in "${FORBIDDEN_SUBSTRINGS[@]}"; do
  if [[ "$TARGET" == *"$frag"* ]]; then
    echo "SAFETY ABORT: target path '$TARGET' touches DDOS. This installer" >&2
    echo "only creates a new BDOS root; it never writes into or near DDOS." >&2
    exit 1
  fi
done

if [ "$TARGET" = "/" ] || [ "$TARGET" = "$HOME" ]; then
  echo "SAFETY ABORT: refusing to use '$TARGET' as a BDOS root (too broad)." >&2
  exit 1
fi

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
CREATED_COUNT=0
SKIPPED_COUNT=0
MISSING_COUNT=0

log() { echo "$1"; }

ensure_dir() {
  local dir="$1"
  if [ -d "$dir" ]; then
    SKIPPED_COUNT=$((SKIPPED_COUNT + 1))
    log "  exists   $dir"
  else
    if [ "$VERIFY" -eq 1 ]; then
      MISSING_COUNT=$((MISSING_COUNT + 1))
      log "  MISSING  $dir"
      return
    fi
    if [ "$DRY_RUN" -eq 1 ]; then
      log "  [dry-run] would create: $dir"
    else
      mkdir -p "$dir"
      CREATED_COUNT=$((CREATED_COUNT + 1))
      log "  created  $dir"
    fi
  fi
}

# ---------------------------------------------------------------------------
# Pre-flight on an existing, non-empty target
# ---------------------------------------------------------------------------
if [ "$VERIFY" -eq 0 ] && [ -e "$TARGET" ]; then
  if [ ! -d "$TARGET" ]; then
    echo "SAFETY ABORT: target '$TARGET' exists and is not a directory." >&2
    exit 1
  fi
  if [ -n "$(ls -A "$TARGET" 2>/dev/null)" ]; then
    # Non-empty. Does it already look like a BDOS root (has at least one
    # recognised zone folder)? If so, proceed — this is a fill-in-the-gaps
    # re-run. If not, require --force so we never silently colonise an
    # unrelated non-empty folder.
    FIRST_ZONE="$(echo "$STRUCTURE_SPEC" | head -1 | cut -d'|' -f1)"
    if [ ! -d "$TARGET/$FIRST_ZONE" ] && [ "$FORCE" -ne 1 ]; then
      echo "SAFETY ABORT: '$TARGET' already exists, is non-empty, and does" >&2
      echo "not look like a BDOS root (no '$FIRST_ZONE' found). Re-run with" >&2
      echo "--force if this is intentional, or choose an empty target." >&2
      exit 1
    fi
  fi
fi

if [ "$VERIFY" -eq 1 ] && [ ! -d "$TARGET" ]; then
  echo "ERROR: --verify target '$TARGET' does not exist." >&2
  exit 1
fi

# ---------------------------------------------------------------------------
# Build / verify the tree
# ---------------------------------------------------------------------------
MODE="INSTALL"
[ "$VERIFY" -eq 1 ] && MODE="VERIFY"
[ "$DRY_RUN" -eq 1 ] && MODE="DRY-RUN"

log "BDOS installer v$SCRIPT_VERSION — mode: $MODE"
log "Target: $TARGET"
log ""

if [ "$VERIFY" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
  mkdir -p "$TARGET"
fi

while IFS='|' read -r zone subfolders; do
  [ -z "$zone" ] && continue
  ensure_dir "$TARGET/$zone"
  if [ -n "$subfolders" ]; then
    IFS=',' read -ra SUBS <<< "$subfolders"
    for sub in "${SUBS[@]}"; do
      ensure_dir "$TARGET/$zone/$sub"
    done
  fi
done <<< "$STRUCTURE_SPEC"

log ""

# ---------------------------------------------------------------------------
# Verify mode: report and exit
# ---------------------------------------------------------------------------
if [ "$VERIFY" -eq 1 ]; then
  log "Verify complete: $SKIPPED_COUNT present, $MISSING_COUNT missing."
  if [ "$MISSING_COUNT" -gt 0 ]; then
    exit 3
  fi
  exit 0
fi

# ---------------------------------------------------------------------------
# Optional reference docs — generated from the same STRUCTURE_SPEC used
# to build the tree, so they cannot drift from what was actually created.
# ---------------------------------------------------------------------------
if [ "$WITH_DOCS" -eq 1 ] && [ "$DRY_RUN" -eq 0 ]; then
  STRUCT_DOC="$TARGET/000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md"
  if [ ! -f "$STRUCT_DOC" ]; then
    {
      echo "# BDOS Canonical Structure"
      echo ""
      echo "Generated by $SCRIPT_NAME v$SCRIPT_VERSION on $(date '+%Y-%m-%d %H:%M %Z')."
      echo "This file is written once, on first install, and is never"
      echo "overwritten by later runs (including re-runs and --force), so it"
      echo "is safe to hand-edit. The source of truth that the installer"
      echo "itself builds from is the STRUCTURE_SPEC embedded in"
      echo "$SCRIPT_NAME, which mirrors the BDOS FMS project's Master Guide."
      echo "If the structure spec changes in a future script version, that"
      echo "version writes a new file (e.g. CANONICAL_STRUCTURE_v1.5.2.md)"
      echo "alongside this one rather than overwriting it, per the project's"
      echo "document-versioning rule."
      echo ""
      while IFS='|' read -r zone subfolders; do
        [ -z "$zone" ] && continue
        echo "## $zone"
        echo ""
        if [ -n "$subfolders" ]; then
          IFS=',' read -ra SUBS <<< "$subfolders"
          for sub in "${SUBS[@]}"; do
            echo "- $sub"
          done
        else
          echo "_(no fixed subfolders — see Master Guide)_"
        fi
        echo ""
      done <<< "$STRUCTURE_SPEC"
    } > "$STRUCT_DOC"
    log "  wrote    $STRUCT_DOC"
  else
    log "  exists   $STRUCT_DOC (left untouched)"
  fi

  ROOT_README="$TARGET/README.md"
  if [ ! -f "$ROOT_README" ]; then
    {
      echo "# BDOS"
      echo ""
      echo "Installed by $SCRIPT_NAME v$SCRIPT_VERSION on $(date '+%Y-%m-%d %H:%M %Z')."
      echo ""
      echo "See \`000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md\` for the full"
      echo "zone and subfolder listing, and the BDOS FMS project's Master Guide for"
      echo "naming rules, the daily workflow, and the migration safety policy."
    } > "$ROOT_README"
    log "  wrote    $ROOT_README"
  else
    log "  exists   $ROOT_README (left untouched)"
  fi

  # PID suffix guarantees a unique filename even when two runs land in the
  # same wall-clock second (timestamp alone is not fine-grained enough on
  # macOS/BSD date, which has no portable sub-second format).
  CHANGELOG="$TARGET/000_SYSTEM/09_CHANGELOG/install_log_$(date +%Y%m%d_%H%M%S)_$$.txt"
  {
    echo "BDOS install run: $(date '+%Y-%m-%d %H:%M %Z')"
    echo "Script: $SCRIPT_NAME v$SCRIPT_VERSION"
    echo "Target: $TARGET"
    echo "Created: $CREATED_COUNT folders. Already present: $SKIPPED_COUNT folders."
  } > "$CHANGELOG"
  log "  wrote    $CHANGELOG"
fi

log ""
log "Done. Created: $CREATED_COUNT. Already present: $SKIPPED_COUNT."
log "Nothing was deleted, overwritten, or moved. DDOS was not touched."
exit 0
