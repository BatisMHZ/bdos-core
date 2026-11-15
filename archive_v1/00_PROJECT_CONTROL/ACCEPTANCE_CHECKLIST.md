# v1.5.1 Acceptance Checklist

Defines exactly what "v1.5.1 documentation complete" means. All boxes must be checked before starting milestone 2 (building the installer).

## Documentation completeness

- [x] Master guide defines the full canonical root structure and every zone's standard subfolders
- [x] Master guide ends with a complete "Implementation boundary" section, confirmed by reading the file's actual tail (not truncated — re-verify by tail, not by a stored line count, since the count changes with every edit)
- [x] Naming standard is defined with examples
- [x] Document versioning/supersession rule is defined and consistent across all docs
- [x] Filing-boundary rules defined for the two zone pairs most likely to accumulate duplicates (`100_BUSINESS` vs. `600_FINANCE`; `700_REFERENCE` vs. `750_VAULT`)
- [x] macOS-level setup (folder redirects, backup/encryption) explicitly scoped out as the user's responsibility, not BDOS FMS's

## Consistency checks

- [x] Agent-output routing is described identically (in substance) in `AGENTS.md` and the master guide
- [x] Every zone's archive behaviour is either present (`99_ARCHIVE`) or explicitly justified as absent (`750_VAULT`, `800_INBOX`)
- [x] `900_ARCHIVE` subfolder list distinguishes migration archives from system-document archives
- [x] Migration command contract is explicitly labelled as a future spec, not available tooling
- [x] `PROJECT_STATUS.md` and `MIGRATION_SAFETY_POLICY.md` agree on tooling status

## Template hygiene

- [x] `MIGRATION_MANIFEST_TEMPLATE.csv` contains header row only, no example data
- [x] Example manifest row lives in a separately named file (`MIGRATION_MANIFEST_EXAMPLE.csv`)

## Governance

- [x] `DECISION_LOG.md` exists and captures the structural decisions made so far
- [x] This checklist exists and is current

## Milestone 2: installer

- [x] `03_SCRIPTS/install_BDOS_v1.5.1.sh` builds the full canonical structure from the Master Guide
- [x] Tested in a disposable sandbox directory, not against the real BDOS root
- [x] Dry-run mode verified to create nothing
- [x] Idempotent: re-run leaves existing folders, a canary file, and an unrelated file untouched
- [x] `--verify` mode confirms a complete tree and correctly flags a deliberately removed folder
- [x] Refuses any target path containing `DDOS`
- [x] Refuses a non-empty target that doesn't already look like a BDOS root, unless `--force`
- [x] Refuses `/` and `$HOME` as targets
- [x] Generated `CANONICAL_STRUCTURE.md` is write-once and survives a hand-edit across re-runs (fixed 2026-10-01 after external review found it was being silently overwritten)
- [x] Install-log filenames never collide, including two runs in the same wall-clock second (fixed 2026-10-01 with a PID suffix, after external review found same-second collisions)
- [x] `MIGRATION_SAFETY_POLICY.md`'s installer description matches actual behaviour (gap-filling re-runs, `--force`), not just "creates a new, empty root"
- [x] User reviewed the actual rendered output tree (real installer output, not a mockup) before approving
- [x] Run for real — 2026-10-01, against `/Volumes/FSM-BDOS` (external drive, APFS/GUID) rather than `/Users/batismhz/BDOS`: `--force` needed (macOS's own `.Spotlight-V100`/`.fseventsd` tripped the non-empty guard, as expected on any freshly formatted volume), then `--verify` confirmed 90/90 folders present
- [ ] Run for real against `/Users/batismhz/BDOS` on the internal drive after a fresh macOS install (original milestone-4 plan — still open, separate from the external-drive install above)

## v1.6.0 installer (2026-11-15)

- [x] No arguments installs the full tree at `~/BDOS` (12 zones, 92 standard folders)
- [x] Projects in `BDOS_PROJECTS.txt` are recreated; a "new Mac" run from the list passes `--verify --strict`
- [x] `--new-project` numbers after the highest used, refuses duplicate names and taken numbers, and updates the list
- [x] `--save-projects` captures hand-made project folders
- [x] Reference docs are write-once; hand-edited copies survive re-runs
- [x] `--verify` creates nothing, flags missing (exit 3), stray and misnamed folders (exit 4 with `--strict`)
- [x] `--dry-run` creates nothing, including for `--new-project`
- [x] Guards: DDOS in any letter case, `/`, home, `/Volumes`, Documents/Desktop/Downloads, `..` segments, unrelated non-empty folder, file where a folder belongs
- [x] Fresh drive with only macOS housekeeping files installs without `--force`
- [x] `test_install_BDOS.sh`: 112 checks pass in a sandbox (Linux); shellcheck clean; no bash-4-only syntax
- [ ] `./test_install_BDOS.sh` run once on macOS itself (bash 3.2, BSD tools)
- [ ] Used for real on a freshly installed Mac

## Outstanding before further implementation

- [ ] User gives final explicit sign-off on the v1.5.1 folder structure (reviewed the rendered tree; `200_PROJECTS` capacity confirmed sufficient as-is)
- [ ] Decide whether BDOS FMS project docs move under Git before or alongside script development (currently: not yet / later)
- [ ] Resolve remaining open question logged in `DECISION_LOG.md` (project vs. shared archive trigger)
- [ ] Build the migration tool (`--audit`/`--plan`/`--apply`/`--verify`/`--rollback`) — milestone 3, not started
