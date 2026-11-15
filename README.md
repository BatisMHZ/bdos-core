# BDOS

**Batis Digital Operating System**: one predictable folder tree for everything, built and checked by one script.

## New Mac

Copy this folder to the Mac (from the external drive or Git), then:

```bash
./bdos.sh
```

That creates the whole tree at `~/BDOS`: 10 zones, their standard folders, every project in `BDOS_PROJECTS.txt`, plus `README.md` and `AGENTS.md` at the root. It only creates what is missing, so it is safe to run again.

If macOS says "permission denied", run `chmod +x bdos.sh` once.

## Commands

| Task | Command |
|---|---|
| Install or repair | `./bdos.sh` |
| Check nothing is missing or out of place | `./bdos.sh verify` |
| Inbox, projects and structure at a glance | `./bdos.sh status` |
| Add a project (next free number) | `./bdos.sh new-project "Name"` |
| Archive a finished project, folder or file | `./bdos.sh archive 200_PROJECTS/203_NAME` |
| Record hand-made project folders in the list | `./bdos.sh save-projects` |
| See how a v1 tree would be reorganised | `./bdos.sh upgrade` |
| Reorganise it | `./bdos.sh upgrade --apply` |
| Preview an install | `./bdos.sh --dry-run` |
| Work on the external drive | add `--target /Volumes/FSM-BDOS` |
| Run the tests (sandboxed) | `./test_bdos.sh` |

## The structure

Each zone has one test. A file goes in the first zone whose test it passes.

| Zone | A file goes here if... | Standard folders |
|---|---|---|
| `000_SYSTEM` | it describes or runs BDOS itself | `010_RULES` `020_AUTOMATIONS` `030_CHANGELOG` |
| `100_BUSINESS` | it is a standing record of the company (not money, not a project) | `110_COMPANY` `120_CLIENTS` `130_CONTRACTS` `140_OPERATIONS` |
| `200_PROJECTS` | it belongs to something you are building that has a goal | one folder per project |
| `300_PERSONAL` | it is a record of your private life (not money) | `310_ID_AND_LEGAL` `320_HEALTH` `330_HOME` `340_VEHICLE` `350_EDUCATION` `360_TRAVEL` |
| `400_ASSETS` | it is a file you reuse across projects | `410_BRAND` `420_MEDIA` `430_FONTS` `440_TEMPLATES` `450_LICENSES` |
| `500_AGENTS` | it tells AI agents how to work, or records how they ran | `510_RULES` `520_PROMPTS` `530_WORKFLOWS` `540_CONFIGS` `550_MEMORY` `560_LOGS` |
| `600_FINANCE` | it is about money, personal or business | `610_BUDGETS` `620_INVOICES` `630_RECEIPTS` `640_STATEMENTS` `650_TAX` `660_ACCOUNTING` |
| `700_KNOWLEDGE` | it is something to learn from or look up | `710_REFERENCE` `720_NOTES` `730_PLAYBOOKS` `740_CONTACTS` |
| `800_INBOX` | you have not decided yet | none: flat, emptied weekly |
| `900_ARCHIVE` | it is finished or superseded | none: mirrors the path it came from |

45 folders in total.

**Numbering.** A zone is a hundred and its standard folders are the tens inside it, so every number appears once in the whole tree: `650` is always tax, and typing it in Spotlight finds it. Steps of ten leave room to add `615_...` later. Projects are 201-299. Nothing deeper is numbered; further subfolders get plain names or years and are created when the first file needs one.

## Rules

1. **One home per file.** No working copies in two zones.
2. **Money is always `600_FINANCE`**, whoever it belongs to. Dated records go in year folders (`650_TAX/2026`, `620_INVOICES/2026`).
3. **Reusable files are always `400_ASSETS`.**
4. **Projects** are named `201_FINLYFLOW`: number 201-299, underscore, UPPERCASE name. Numbers are never reused. Inside a project, organise freely. A content channel is a project.
5. **`800_INBOX` is flat and temporary.** Unsure where something goes, or an agent produced it without a known home: inbox.
6. **`900_ARCHIVE` is the only archive.** `./bdos.sh archive <folder>` moves finished things to `900_ARCHIVE/<zone>/...` with their path kept. An archived project keeps its number and is not recreated. Archive instead of deleting.
7. **File names:** `YYYY-MM-DD_subject.ext`. Add `_v02` only when two versions must coexist.
8. **No credentials in BDOS.**

The same rules are written into `README.md` at the BDOS root on install, and the agent rules into `AGENTS.md`.

## Upgrading a v1 tree

`~/BDOS` and the external drive were installed with the v1 layout (12 zones, 92 folders). `./bdos.sh upgrade` prints every move it would make and changes nothing. With `--apply` it:

- moves each v1 folder to its v2 home (for example `001_PERSONAL` to `300_PERSONAL`, `750_VAULT/03_NOTES` to `700_KNOWLEDGE/720_NOTES`, each zone's `99_ARCHIVE` to `900_ARCHIVE/<zone>`);
- turns a non-empty `300_CONTENT` into a numbered project;
- parks what it cannot place with confidence in `800_INBOX/FROM_V1_...`;
- removes v1 folders only when they are completely empty;
- never overwrites: if a name already exists at the destination, the item stays where it is and is reported as a conflict;
- fills in the v2 folders and saves the full list of moves in `000_SYSTEM/030_CHANGELOG`.

Back up before applying. Paths change, so anything that points into BDOS by path (aliases, scripts, agent instructions) needs updating afterwards.

## Habits that make it work

- Point browser downloads and your scanner at `800_INBOX`, so nothing lands on the Desktop first.
- Run `./bdos.sh status` once a week and empty the inbox.
- Add a shortcut to `~/.zshrc` so the tool works from anywhere: `alias bdos="$HOME/BDOS/200_PROJECTS/205_BDOS_FMS/bdos.sh"`

## What it will not do

- Restore your files: it creates folders, your content comes from your backup.
- Configure macOS, Time Machine or FileVault.
- Touch anything outside the BDOS root, or any path containing `DDOS`.

## This folder

| File | Purpose |
|---|---|
| `bdos.sh` | The tool. The structure is defined once, at the top of this file. |
| `BDOS_PROJECTS.txt` | The projects to recreate on a new Mac. |
| `test_bdos.sh` | Sandbox checks for every command. |
| `CHANGELOG.md` | What changed and why. |
| `archive_v1/` | The v1 documents and installers, unchanged. |
