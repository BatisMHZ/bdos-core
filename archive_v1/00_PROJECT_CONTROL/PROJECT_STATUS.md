# Project Status

| Field | Value |
|---|---|
| Project | BDOS File Management System |
| Version | v1.6.0 (one-command installer) |
| Status | Live: BDOS is installed on the external drive and at `/Users/batismhz/BDOS`; v1.6.0 installer ready for the next fresh Mac |
| Internal root | `/Users/batismhz/BDOS` (default target of the installer) |
| External root | `/Volumes/FSM-BDOS` — Samsung PSSD T9, 2TB, APFS/GUID Partition Map, installed 2026-10-01 |
| Legacy source | `/Users/batismhz/DDOS` |
| Migration status | Not started; DDOS untouched; audit-only when authorised |

## Next milestones

1. Review and approve the v1.5.1 folder structure.
2. ~~Build and test a non-destructive installer in a disposable test directory.~~ **Done 2026-10-01, patched same day after external review.** `03_SCRIPTS/install_BDOS_v1.5.1.sh`, tested against a sandbox target: dry-run, real install, idempotent re-run (folders, a canary file, and an unrelated file all left untouched), `--verify` (confirms a complete tree and correctly flags a deliberately removed folder), DDOS-path guard, unrelated-non-empty-target guard, and filesystem-root guard. A second review found and I reproduced two real bugs — a hand-edited `CANONICAL_STRUCTURE.md` was silently overwritten on re-run, and same-second re-runs collided on the install-log filename — both fixed and re-verified (see `DECISION_LOG.md`, 2026-10-01).
3. Build audit, plan, apply, verify and rollback scripts (the separate migration tool).
4. ~~After fresh macOS installation, install a clean BDOS root.~~ **Done differently than planned, 2026-10-01.** Rather than waiting for a fresh macOS install, BDOS was installed on a newly formatted external drive (`/Volumes/FSM-BDOS`, APFS/GUID). Real run with `--force` (macOS's own `.Spotlight-V100`/`.fseventsd` housekeeping folders tripped the non-empty-target guard, as anticipated), then `--verify` confirmed 90/90 folders present. The original plan — a BDOS root on the internal drive after a fresh macOS install — is still open and separate from this external install; nothing here changes that plan if/when it happens.
5. Audit legacy DDOS and approve a migration manifest before any move.
6. **Done 2026-11-15: v1.6.0 installer.** `03_SCRIPTS/install_BDOS_v1.6.0.sh` replaces v1.5.1 (archived in `06_RELEASES/v1.5.1`). With no arguments it builds the full tree at `~/BDOS`, including the projects in `BDOS_PROJECTS.txt` and the reference docs. Adds `--new-project`, `--save-projects`, `--scaffold`, a stricter `--verify` (reports stray and misnamed folders) and a 112-check sandbox test suite (`test_install_BDOS.sh`). Tested on Linux with shellcheck clean and written for macOS's bash 3.2; **not yet run on a Mac** — run `./test_install_BDOS.sh` there once to confirm.

## Tooling status

See `01_DOCUMENTATION/MIGRATION_SAFETY_POLICY.md` for the full table. Summary: the **installer (v1.6.0) is built and sandbox-tested**; the migration tool (audit/plan/apply/verify/rollback) is still **not built**. The migration command contract in `MIGRATION_SAFETY_POLICY.md` remains a specification, not available tooling, until milestone 3 is complete.
