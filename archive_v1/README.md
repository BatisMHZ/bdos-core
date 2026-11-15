# BDOS File Management System (FMS) v1.6

**BDOS** means **Batis Digital Operating System**. This project designs the clean, AI-ready file system to install after a fresh macOS setup.

## New Mac: install BDOS in one command

Copy this project folder to the new Mac (from the external drive or your Git repo), then:

```bash
cd 03_SCRIPTS
./install_BDOS_v1.6.0.sh
```

That builds the complete tree at `~/BDOS`: all 12 zones, every standard subfolder, every project listed in `03_SCRIPTS/BDOS_PROJECTS.txt`, and the reference docs (`README.md`, `AGENTS.md`, naming rules, canonical structure). It only creates what is missing, so it is safe to run again at any time.

| Task | Command |
|---|---|
| Check the tree is complete and clean | `./install_BDOS_v1.6.0.sh --verify` |
| Add a project (next free number) | `./install_BDOS_v1.6.0.sh --new-project "Name"` |
| Record hand-made project folders in the list | `./install_BDOS_v1.6.0.sh --save-projects` |
| Preview without creating anything | `./install_BDOS_v1.6.0.sh --dry-run` |
| Install on the external drive | `./install_BDOS_v1.6.0.sh --target /Volumes/FSM-BDOS` |
| Run the installer's own tests (sandboxed) | `./test_install_BDOS.sh` |

Before wiping a Mac, run `--save-projects` so `BDOS_PROJECTS.txt` knows every project, and make sure this project folder is on the external drive or pushed to Git. The installer creates folders, not their contents: your files come back from your backup.

If macOS says "permission denied", run `chmod +x install_BDOS_v1.6.0.sh` once, or start it with `bash install_BDOS_v1.6.0.sh`.

The legacy `/Users/batismhz/DDOS` is never touched. The installer refuses any path containing DDOS.

## Project folders

| Folder | Purpose |
|---|---|
| `00_PROJECT_CONTROL` | Project status, roadmap, decisions |
| `01_DOCUMENTATION` | Official BDOS specifications and policies |
| `02_SYSTEM_TEMPLATES` | Reusable root and project templates |
| `03_SCRIPTS` | Installer, its project list and test suite; later the migration scripts |
| `04_MIGRATION` | Manifests, reports and rollback materials |
| `05_RESEARCH` | Source material and future research |
| `06_RELEASES` | Superseded and packaged releases (the v1.5.1 installer lives here) |

## Current stage

**v1.6.0: one-command installer.** The folder structure is unchanged from v1.5.1; the installer now needs no arguments, recreates your project folders, writes the reference docs, and verifies the result. No DDOS files will be moved, renamed, overwritten or deleted. The migration tooling is still unbuilt — see the Tooling status table in the safety policy.

Read [the master guide](01_DOCUMENTATION/BDOS_FMS_v1.5_MASTER_GUIDE.md) first, then [the migration safety policy](01_DOCUMENTATION/MIGRATION_SAFETY_POLICY.md). Structural decisions are tracked in [the decision log](00_PROJECT_CONTROL/DECISION_LOG.md); what "complete" means for this stage is defined in [the acceptance checklist](00_PROJECT_CONTROL/ACCEPTANCE_CHECKLIST.md).
