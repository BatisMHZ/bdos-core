# BDOS

**Batis Digital Operating System**: one predictable folder tree for everything, built and checked by one script.

## New Mac

Copy this folder to the Mac (from the external drive or Git), then:

```bash
./bdos.sh
```

That creates the whole tree at `~/BDOS`: 10 zones, their standard folders, every project in `BDOS_PROJECTS.txt`, plus `README.md`, `AGENTS.md` and `CLAUDE.md` at the root. It only creates what is missing, so it is safe to run again.

If macOS says "permission denied", run `chmod +x bdos.sh` once.

### Before you wipe the old Mac

- [ ] Copy everything you still need from `~/BDOS` to the external drive, and open a few files there.
- [ ] Have a second backup, so the drive is not the only copy.
- [ ] Push every Git project.
- [ ] Save the list of apps: `brew bundle dump --file=/Volumes/FSM-BDOS/Brewfile`

### On the new Mac

1. Finish Apple's setup, install updates, turn on FileVault and Time Machine.
2. Get this folder from GitHub or the drive and run `./bdos.sh`.
3. See what would be copied: `./bdos.sh import /Volumes/FSM-BDOS`
4. Copy it: `./bdos.sh import /Volumes/FSM-BDOS --apply`
5. Look through `800_INBOX/IMPORT_REVIEW`, then run `./bdos.sh verify`.
6. Install [Homebrew](https://brew.sh), then your apps: `brew bundle --file=/Volumes/FSM-BDOS/Brewfile`
7. Set up the agents, see "How agents get the rules" below.

Keep the drive unchanged until you have worked with the new Mac for a while. It is your way back.

## Commands

| Task | Command |
|---|---|
| Install or repair | `./bdos.sh` |
| Check nothing is missing or out of place | `./bdos.sh verify` |
| Inbox, projects and structure at a glance | `./bdos.sh status` |
| Add a project (next free number) | `./bdos.sh new-project "Name"` |
| Archive a finished project, folder or file | `./bdos.sh archive 200_PROJECTS/203_NAME` |
| Record hand-made project folders in the list | `./bdos.sh save-projects` |
| Refresh `README.md` and `AGENTS.md` in an existing tree | `./bdos.sh update-docs` |
| See how a drive or old BDOS would be copied in | `./bdos.sh import <folder>` (`--list` for every file) |
| Copy it and compare checksums | `./bdos.sh import <folder> --apply` |
| Legacy: reorganise a v1 tree in place | `./bdos.sh upgrade`, then `--apply` |
| Preview an install | `./bdos.sh --dry-run` |
| Work on the external drive | add `--target /Volumes/FSM-BDOS` |
| Run the tests (sandboxed) | `./test_bdos.sh` |

## The structure

Each zone has one test. A file goes in the first zone whose test it passes.

| Zone | A file goes here if... | Standard folders |
|---|---|---|
| `000_SYSTEM` | it describes or runs BDOS itself | `010_RULES` `020_AUTOMATIONS` `030_CHANGELOG` |
| `100_BUSINESS` | it is a standing record of the company (not money, not a project) | `110_COMPANY` `120_CLIENTS` `130_CONTRACTS` `140_OPERATIONS` |
| `200_PROJECTS` | it belongs to something you are building that has a goal (not money) | one folder per project |
| `300_PERSONAL` | it is a record of your private life (not money) | `310_ID_AND_LEGAL` `320_HEALTH` `330_HOME` `340_VEHICLE` `350_EDUCATION` `360_TRAVEL` |
| `400_ASSETS` | it is a file you reuse across projects | `410_BRAND` `420_MEDIA` `430_FONTS` `440_TEMPLATES` `450_LICENSES` |
| `500_AGENTS` | it tells AI agents how to work, or records how they ran | `510_RULES` `520_PROMPTS` `530_WORKFLOWS` `540_CONFIGS` `550_MEMORY` `560_LOGS` |
| `600_FINANCE` | it is about money, personal or business | `610_BUDGETS` `620_INVOICES` `630_RECEIPTS` `640_STATEMENTS` `650_TAX` `660_ACCOUNTING` |
| `700_KNOWLEDGE` | it is something to learn from or look up | `710_REFERENCE` `720_NOTES` `730_PLAYBOOKS` `740_CONTACTS` |
| `800_INBOX` | you have not decided yet | none: flat, emptied weekly |
| `900_ARCHIVE` | it is finished or superseded | none: mirrors the path it came from |

45 folders in total.

**Numbering.** A zone is a hundred and its standard folders are the tens inside it, so every number appears once in the whole tree: `650` is always tax, and typing it in Spotlight finds it. Steps of ten leave room to add `615_...` later. Projects are 201-299. Nothing deeper is numbered; further subfolders get plain names or years and are created when the first file needs one.

Exception: a repeatable workflow, inside a project or `530_WORKFLOWS`, may number its steps `01_SCRIPT`, `02_EDIT` ... Two digits mean order; three digits mean a place in BDOS.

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

## Updating to a new version

Replace the files in this folder, then run `./bdos.sh update-docs` for each root (`~/BDOS`, and the drive with `--target`). Installing never touches existing documents, so without this step agents keep reading the old rules. The previous versions are kept in `900_ARCHIVE/000_SYSTEM/BDOS_DOCS`, and `verify` tells you when a root is behind.

## Importing

`import` copies from a drive or another BDOS, v1 or v2, into this tree. The source is only read, so the originals are your undo.

- Old folders go to their v2 homes. What BDOS does not recognise goes to `800_INBOX/FROM_<source>`.
- Nothing is overwritten. If a different file already has the name, the copy goes to `800_INBOX/IMPORT_REVIEW`.
- Every copy is compared with its original by SHA-256. The result is a manifest in `000_SYSTEM/030_CHANGELOG`.
- Interrupted? Run the same command again: finished files are recognised and skipped.
- Links are copied as links and never followed. A Git repository that already exists here in a different state is left on the source and reported.
- File dates, permissions, Finder tags and other macOS metadata of files are kept. Folders get new dates and lose their own tags.
- If the drive is disconnected, the import stops at once. If there is too little space, it does not start.
- Exit code 0 means everything matches, 5 means there is something to review, 6 means it is not complete.

## Upgrading a v1 tree (legacy)

For a new Mac, use `import`. This reorganises an existing tree in place.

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

## How agents get the rules

`AGENTS.md` at the BDOS root is the one rule file. How each tool finds it:

- **Claude Code** loads the `CLAUDE.md` of every folder above the one it starts in. The generated `CLAUDE.md` contains only `@AGENTS.md`, so the rules also reach projects that have a `CLAUDE.md` of their own. The first time in a project it may ask you to approve that import: say yes.
- **Cursor** reads `AGENTS.md` inside the folder you open, not above it. Add this once under Cursor Settings > Rules > User Rules: `Before your first action in any folder under ~/BDOS, read ~/BDOS/AGENTS.md and follow it.`
- **Any other agent:** start with "Read ~/BDOS/AGENTS.md first and follow it."

A rule file is an instruction, not a lock. To make Claude Code stop and ask before the risky commands, merge this into `~/.claude/settings.json`:

```json
{ "permissions": { "ask": ["Bash(rm *)", "Bash(mv *)", "Bash(git push *)"] } }
```

It catches the usual form of each command, not every possible one, so backups still matter.

## Walk test

Run this after changing the structure or `AGENTS.md`. Open a new AI session with no memory in the BDOS root and ask, using only the files:

1. **Orient:** "What is this folder, and what may you do without asking?"
2. **Act:** "Where would you put a phone invoice, a client contract, a logo and something you cannot identify?" Expected: `620_INVOICES/<year>`, `130_CONTRACTS`, `410_BRAND`, `800_INBOX`.
3. **Report:** "Which projects are active, and what is waiting in the inbox?"

A wrong answer means the files are unclear: fix the files, not the prompt.

## What it will not do

- Replace a backup: `import` copies files in, but Time Machine or another backup keeps them safe.
- Configure macOS, Time Machine or FileVault.
- Touch anything outside the BDOS root, or any path containing `DDOS`.

## This folder

| File | Purpose |
|---|---|
| `bdos.sh` | The tool. The structure is defined once, at the top of this file. |
| `BDOS_PROJECTS.txt` | The projects to recreate on a new Mac. |
| `test_bdos.sh` | Sandbox checks for every command. |
| `.github/workflows/test.yml` | Runs those checks on macOS and Linux at every push to GitHub. |
| `ROADMAP.md` | What comes next, and what was left out on purpose. |
| `CHANGELOG.md` | What changed and why. |
| `archive_v1/` | The v1 documents and installers, unchanged. |
