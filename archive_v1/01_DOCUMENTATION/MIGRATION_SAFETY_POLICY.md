# BDOS Migration Safety Policy

## Non-negotiable safeguards

The migration from DDOS to BDOS must never automatically delete, overwrite, merge, rename or relocate uncertain data. Every migration action is reversible or backed up before it occurs.

## Required sequence

1. **Audit**: Read-only inventory of folders, file counts, sizes, duplicates, repositories and potential conflicts.
2. **Plan**: Create a manifest containing every proposed action, source, destination, rationale, conflict state and approval status.
3. **Review**: User explicitly approves the plan and decides all ambiguous cases.
4. **Backup**: Copy affected content to a dated, immutable migration backup location.
5. **Apply**: Use copy-and-verify or recoverable moves, preserving timestamps where practical.
6. **Verify**: Compare counts and checksums; validate repository health and manifest completion.
7. **Archive**: Preserve superseded structure in `900_ARCHIVE/05_MIGRATIONS`; never silently discard it.
8. **Rollback**: Provide a generated rollback plan and retain the backup until the user approves its removal.

## Command contract

The commands below are the **future interface specification** for the migration tooling. None of them are executable yet — this section describes what must be built, not what is available today.

```bash
./migrate_to_BDOS_v1.5.sh --audit
./migrate_to_BDOS_v1.5.sh --plan
./migrate_to_BDOS_v1.5.sh --apply
./migrate_to_BDOS_v1.5.sh --verify
./migrate_to_BDOS_v1.5.sh --rollback
```

`--apply` must refuse to run unless a reviewed manifest and explicit approval marker exist. It must default to dry-run behaviour when any condition is incomplete.

### Tooling status

| Component | Status |
|---|---|
| Installer (clean BDOS root) | Built and sandbox-tested: `03_SCRIPTS/install_BDOS_v1.6.0.sh` — defaults to `~/BDOS`, creates the canonical structure plus the project folders listed in `BDOS_PROJECTS.txt` and write-once reference docs; idempotent; refuses DDOS targets, too-broad paths and non-empty unrelated targets; has `--dry-run`, `--verify`, `--new-project` and `--save-projects` modes. Test suite: `03_SCRIPTS/test_install_BDOS.sh`. v1.5.1 is archived in `06_RELEASES/v1.5.1`. |
| `--audit` (migration) | Not built |
| `--plan` (migration) | Not built |
| `--apply` (migration) | Not built |
| `--verify` (migration) | Not built |
| `--rollback` (migration) | Not built |

The installer above is a separate tool from the `migrate_to_BDOS_v1.5.sh` migration command contract documented earlier in this policy. It is normally run once against an empty target to create a fresh BDOS root, but it can also be re-run against an existing BDOS root to fill in any folders a `--verify` check found missing (existing content is always left untouched), and it accepts `--force` to proceed against a non-empty target that doesn't yet look like a BDOS root. Its `--new-project` and `--save-projects` modes only create an empty project folder and append a line to `BDOS_PROJECTS.txt`. In every mode it never reads or writes DDOS and has no migration logic. The migration tool (audit/plan/apply/verify/rollback) remains unbuilt.

This table is the single source of truth for what's runnable. Update it as each component is built and tested — do not infer tooling availability from the presence of this policy document.

## Manifest fields

| Field | Meaning |
|---|---|
| `id` | Stable action identifier |
| `source` | Exact existing path |
| `destination` | Proposed BDOS path |
| `action` | Copy, recoverable move, retain, or needs decision |
| `verification` | Expected checksum/count/repository check |
| `approval` | Pending, approved, or excluded |
| `notes` | Rationale and unresolved questions |

## Special handling

- Git repositories: retain `.git`, remotes, branches and working-tree state; never migrate an uncommitted repository without a user decision.
- Personal, financial and legal data: never send externally or process through an agent without explicit consent.
- Duplicates: report first; retain both until the canonical copy is approved.
- Empty folders: report separately; do not treat them as files to migrate.
