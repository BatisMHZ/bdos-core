<div align="center">

# BDOS

**Every file has one place. For you, and for your AI agents.**

[![tests](https://github.com/BatisMHZ/bdos-core/actions/workflows/test.yml/badge.svg)](https://github.com/BatisMHZ/bdos-core/actions/workflows/test.yml)
![macOS](https://img.shields.io/badge/macOS-built--in_Bash_3.2-1a1b26)
![dependencies](https://img.shields.io/badge/dependencies-none-1a1b26)

[Start here](START_HERE.md) · [New Mac](#new-mac) · [Structure](#structure) · [Commands](#commands) · [Import](#import) · [AI agents](#ai-agents) · [Roadmap](ROADMAP.md)

<img src="docs/terminal.svg" width="820" alt="BDOS in the Terminal: a new project, status and verify">

</div>

BDOS, the Batis Digital Operating System, is one script that builds and looks after a predictable folder tree on your Mac: ten numbered zones, ordinary files, no database and no background service. If you stop using it, everything is still there in Finder.

```bash
./bdos.sh
```

That builds the whole tree at `~/BDOS`. It only creates what is missing, so it is safe to run again. If macOS says "permission denied", run `chmod +x bdos.sh` once.

## Structure

Each zone has one test. A file goes in the first zone whose test it passes.

| | Zone | A file goes here if... |
|---:|---|---|
| **000** | System | it describes or runs BDOS itself |
| **100** | Business | it is a standing record of the company (not money, not a project) |
| **200** | Projects | it belongs to something you are building that has a goal (not money) |
| **300** | Personal | it is a record of your private life (not money) |
| **400** | Assets | it is a file you reuse across projects |
| **500** | Agents | it tells AI agents how to work, or records how they ran |
| **600** | Finance | it is about money, personal or business |
| **700** | Knowledge | it is something to learn from or look up |
| **800** | Inbox | you have not decided yet |
| **900** | Archive | it is finished or superseded |

<details>
<summary><b>All 45 standard folders</b></summary>

| Zone | Standard folders |
|---|---|
| `000_SYSTEM` | `010_RULES` `020_AUTOMATIONS` `030_CHANGELOG` |
| `100_BUSINESS` | `110_COMPANY` `120_CLIENTS` `130_CONTRACTS` `140_OPERATIONS` |
| `200_PROJECTS` | one folder per project |
| `300_PERSONAL` | `310_ID_AND_LEGAL` `320_HEALTH` `330_HOME` `340_VEHICLE` `350_EDUCATION` `360_TRAVEL` |
| `400_ASSETS` | `410_BRAND` `420_MEDIA` `430_FONTS` `440_TEMPLATES` `450_LICENSES` |
| `500_AGENTS` | `510_RULES` `520_PROMPTS` `530_WORKFLOWS` `540_CONFIGS` `550_MEMORY` `560_LOGS` `570_DESKS` `580_SHARED` `590_TO_DELETE` |
| `600_FINANCE` | `610_BUDGETS` `620_INVOICES` `630_RECEIPTS` `640_STATEMENTS` `650_TAX` `660_ACCOUNTING` |
| `700_KNOWLEDGE` | `710_REFERENCE` `720_NOTES` `730_PLAYBOOKS` `740_CONTACTS` |
| `800_INBOX` | none: flat, emptied weekly |
| `900_ARCHIVE` | none: mirrors the path it came from |

</details>

**Numbering.** A zone is a hundred and its standard folders are the tens inside it, so every number appears once in the whole tree: `650` is always tax, and typing it in Spotlight finds it. Steps of ten leave room to add `615_...` later. Projects are 201-299. Nothing deeper is numbered; further subfolders get plain names or years and are created when the first file needs one.

Exception: a repeatable workflow, inside a project or `530_WORKFLOWS`, may number its steps `01_SCRIPT`, `02_EDIT` ... Two digits mean order; three digits mean a place in BDOS.

<details>
<summary><b>The eight rules</b></summary>

1. **One home per file.** No working copies in two zones.
2. **Money is always `600_FINANCE`**, whoever it belongs to. Dated records go in year folders (`650_TAX/2026`, `620_INVOICES/2026`).
3. **Reusable files are always `400_ASSETS`.**
4. **Projects** are named `201_FINLYFLOW`: number 201-299, underscore, UPPERCASE name. Numbers are never reused. Inside a project, organise freely. A content channel is a project.
5. **`800_INBOX` is flat and temporary.** Unsure where something goes, or an agent produced it without a known home: inbox.
6. **`900_ARCHIVE` is the only archive.** `./bdos.sh archive <folder>` moves finished things to `900_ARCHIVE/<zone>/...` with their path kept. An archived project keeps its number and is not recreated. Archive instead of deleting.
7. **File names:** `YYYY-MM-DD_subject.ext`. Add `_v02` only when two versions must coexist.
8. **No credentials in BDOS.**

The same rules are written into `README.md` at the BDOS root on install, and the agent rules into `AGENTS.md`.

</details>

## New Mac

1. `./bdos.sh` builds the tree.
2. `./bdos.sh import /Volumes/FSM-BDOS` shows what would be copied from your drive, `--apply` copies and checks it.
3. `./bdos.sh setup` says what is still missing on this Mac.

**[The full checklist](docs/NEW_MAC.md)**, with what to do before you wipe the old Mac and what to do if something goes wrong. For later: **[Daily use, alone and with AI agents](docs/DAILY_USE.md)**.

## Commands

| | Command | What it does |
|---|---|---|
| **Start** | `./bdos.sh setup` | Is this Mac ready? Checks encryption, backup, space, tools and apps |
| | `./bdos.sh setup --apply` | Install the apps in your `Brewfile` |
| | `./bdos.sh` | Build the tree, or repair it |
| | `./bdos.sh import <folder>` | Show how a drive or old BDOS would be copied in (`--list` for every file) |
| | `./bdos.sh collect <folder>` | One copy of each file from a messy drive, sorted and renamed (`--apply` to copy) |
| | `./bdos.sh import <folder> --apply` | Copy it and compare checksums |
| **Every day** | `./bdos.sh status` | Everything at a glance: inbox, projects, rules, backup, drive, space |
| | `./bdos.sh inbox` | Suggest a home for every file in the inbox |
| | `./bdos.sh inbox --apply` | Ask about each one, and move what you approve |
| | `./bdos.sh new-project "Name"` | Add a project with the next free number |
| | `./bdos.sh new-project "Name" --template software` | The same, with tasks, decisions and an AI handover |
| | `./bdos.sh template 201_NAME software` | Add those files to a project you already have |
| | `./bdos.sh search boiler invoice` | Find files by name and by the text inside them |
| | `./bdos.sh archive 200_PROJECTS/203_NAME` | Archive a finished project, folder or file |
| **Care** | `./bdos.sh verify` | Check nothing is missing or out of place |
| | `./bdos.sh drive` | What is missing or different on the external drive (`--full` compares contents) |
| | `./bdos.sh duplicates` | List files with the same content; deletes nothing |
| | `./bdos.sh agents` | Check that every AI tool gets the rules |
| | `./bdos.sh update-docs` | Refresh the rules in an existing tree |
| | `./bdos.sh save-projects` | Record hand-made project folders in the list |

Add `--target /Volumes/FSM-BDOS` to work on a tree on an external APFS drive; it works like one on the Mac, and BDOS refuses to start when the drive is not connected. Add `--dry-run` to preview an install, a new project or an archive. In a terminal BDOS uses colour and symbols; in pipes, logs and for agents it prints plain text (`--plain` and `NO_COLOR` force that). Exit code 0 means fine, 1 refused, 2 wrong use, 3 to 6 something to look at; the list is at the top of `bdos.sh`.

**Good habits**

- Point browser downloads and your scanner at `800_INBOX`, so nothing lands on the Desktop first.
- Run `./bdos.sh status` once a week and empty the inbox.
- Add a shortcut to `~/.zshrc` so the tool works from anywhere: `alias bdos="$HOME/BDOS/200_PROJECTS/205_BDOS_FMS/bdos.sh"`

## Import

`import` copies from a drive or another BDOS, v1 or v2, into this tree. The source is only read, so the originals are your undo.

- Old folders go to their v2 homes. What BDOS does not recognise goes to `800_INBOX/FROM_<source>`.
- Nothing is overwritten. If a different file already has the name, the copy goes to `800_INBOX/IMPORT_REVIEW`.
- Every copy is compared with its original by SHA-256 before it gets its real name, so a damaged copy never lands among your files. The result is a manifest in `000_SYSTEM/030_CHANGELOG`.
- `--skip <folder>` leaves a folder out without deleting it, for example `--skip 500_AGENTS`. A bare name that is not at the top, like `--skip node_modules`, leaves out every folder with that name.
- The plan points out files that usually hold passwords or keys.
- Interrupted? Run the same command again: finished files are recognised and skipped.
- Links are copied as links and never followed. A Git repository that already exists here in a different state is left on the source and reported. Sockets, pipes and devices cannot be copied and are listed.
- Files keep their dates, permissions, Finder tags and other macOS metadata. Folders the import creates keep their date, tags, Finder comment and "only for me" permission; folders that already exist keep their own. Extra access lists (ACLs) are not copied: they name users of the old Mac. The tree you import into has to be on a drive with hard links, such as APFS; exFAT and FAT are refused, because there BDOS could not promise never to overwrite a file. Copying *from* them is fine.
- If the drive is disconnected, the import stops at once. If there is too little space, it does not start.
- Exit code 0 means everything matches, 5 means there is something to review, 6 means it is not complete.
- Only one command can change a tree at a time. A second one waits a few seconds and then says so.

> [!TIP]
> Tested on Linux with 10,000 files in 500 folders, 100 name clashes and one 5 GB file: 91 seconds after a forced stop, 51 seconds when repeated. A Mac with an external drive will differ. Try it yourself with `./test_large.sh`.

## Collect from a messy drive

An old drive with four or five copies of everything:

```bash
./bdos.sh collect /Volumes/OLDDRIVE
```

That shows a plan; `--apply` copies. The drive is only read.

- **One copy of each file.** Files are compared by content, not by name. Of equal files the one with the cleanest name wins. What is already in BDOS, under any name and in any folder, is not copied again.
- **Sorted** by the words in its name, then by the folder it was in, with the same rules as the inbox. Files from an older BDOS keep their place.
- **Folders that belong together** stay together, with their names, if you list them in `000_SYSTEM/010_RULES/COLLECT_FOLDERS.txt`, one per line: `01_PERSONAL/Case X|300_PERSONAL/310_ID_AND_LEGAL/Case X`. The longest matching name wins. `AGENTS.md` and `CLAUDE.md` of an old system go to `SORT` instead.
- **Cleaner names:** `Rechnung Telekom 01.03.2025 (1).pdf` becomes `2025-03-01_Rechnung-Telekom.pdf`. `--keep-names` switches that off. Two different files with one name become `name` and `name_v02`.
- **Unsure?** It goes to `800_INBOX/SORT`, with its name unchanged. `./bdos.sh inbox SORT --apply` then asks about each one; `=` means "same folder as the last one".
- **Software projects, apps and the system folder of an older BDOS** are listed but not taken apart. Copy what you need of those as a whole.
- **Nothing is left out in silence.** Links, hidden folders, `Library`, pipes and unreadable files are listed with the reason, first those that may hold logins, such as `.ssh`. Hidden folders and projects are listed as a whole with their number of files.
- **At the end everything is read once more**, the originals and the copies, and only if both are still what they were does BDOS call it complete. It also searches the source again: a file that appeared during the copy is named, and the result is "not complete". So do not use the drive meanwhile, or leave a busy folder out with `--skip`. That makes `--apply` take longer: let it run overnight for a full drive.
- The manifest in `000_SYSTEM/030_CHANGELOG` lists every file: copied, or a copy of which other file. Also what stayed on the drive and why.

Comparing means reading, so the first plan of a full drive can take hours. It can be interrupted: checksums are kept in `~/Library/Caches/BDOS`, and the next run continues there.

## Inbox

`./bdos.sh inbox` suggests where each file belongs and moves nothing. It looks at the name first (`Rechnung`, `payslip`, the name of a project), then at the text inside, read with what macOS already has, for PDF, Word and text files. A scan that is only a picture has no text to read. If the text fits several places, or nothing fits, it says so instead of guessing.

With `--apply` it asks about each file: `y` moves it, Enter leaves it, `q` stops, or type another folder. A file never replaces another one, and every move is written to `000_SYSTEM/030_CHANGELOG`.

Teach it your own words in `000_SYSTEM/010_RULES/INBOX_RULES.txt`. Your lines come before the built-in ones, and `@YEAR` becomes the year of the file:

```text
telekom,vodafone|300_PERSONAL/330_HOME
stadtwerke|600_FINANCE/620_INVOICES/@YEAR
```

## Project templates

| Template | Adds |
|---|---|
| `basic` | `PROJECT.md` `TASKS.md` |
| `software` | the same, plus `DECISIONS.md` `HANDOVER.md` `AGENTS.md` `CLAUDE.md` |
| `content` | like software, plus `01_IDEAS` `02_SCRIPT` `03_PRODUCTION` `04_PUBLISHED` |
| `business` | like software, plus `RESEARCH` `OFFERS` |

`HANDOVER.md` is what lets one AI tool continue where another stopped: every agent reads it first and rewrites it at the end. Without `--template` a project stays an empty folder, and an existing file is never replaced.

For a template of your own, make a folder `400_ASSETS/440_TEMPLATES/PROJECT_PODCAST` and use `--template podcast`. In `.md` and `.txt` files, `{{PROJECT}}` and `{{DATE}}` are filled in.

## AI agents

`AGENTS.md` at the BDOS root is the one rule file. How each tool finds it:

- **Claude Code** loads the `CLAUDE.md` of every folder above the one it starts in. The generated `CLAUDE.md` contains only `@AGENTS.md`, so the rules also reach projects that have a `CLAUDE.md` of their own. The first time in a project it may ask you to approve that import: say yes.
- **Cursor** reads `AGENTS.md` inside the folder you open, not above it. Add this once under Cursor Settings > Rules > User Rules: `Before your first action in any folder under ~/BDOS, read ~/BDOS/AGENTS.md and follow it.`
- **Any other agent:** start with "Read ~/BDOS/AGENTS.md first and follow it."

**Several agents.** Each has a desk in `570_DESKS`. A topic they share gets one folder in `580_SHARED/TEMP` with one `FINAL.md` and one `NOTES.md`. Finished drafts go to `590_TO_DELETE`, which only you empty. `./bdos.sh agents` shows how much space the agents use, also in their hidden folders such as `~/.codex`, and points out what is above 5 GB.

A rule file is an instruction, not a lock. To make Claude Code stop and ask before the risky commands, merge this into `~/.claude/settings.json`:

```json
{ "permissions": { "ask": ["Bash(rm *)", "Bash(mv *)", "Bash(git push *)"] } }
```

It catches the usual form of each command, not every possible one, so backups still matter.

<details>
<summary><b>Walk test: do the rules work?</b></summary>

Run this after changing the structure or `AGENTS.md`. Open a new AI session with no memory in the BDOS root and ask, using only the files:

1. **Orient:** "What is this folder, and what may you do without asking?"
2. **Act:** "Where would you put a phone invoice, a client contract, a logo and something you cannot identify?" Expected: `620_INVOICES/<year>`, `130_CONTRACTS`, `410_BRAND`, `800_INBOX`.
3. **Report:** "Which projects are active, and what is waiting in the inbox?"

A wrong answer means the files are unclear: fix the files, not the prompt.

</details>

## Good to know

<details>
<summary><b>Updating to a new version</b></summary>

Replace the files in this folder, then run `./bdos.sh update-docs` for each root (`~/BDOS`, and the drive with `--target`). Installing never touches existing documents, so without this step agents keep reading the old rules. The previous versions are kept in `900_ARCHIVE/000_SYSTEM/BDOS_DOCS`, and `verify` tells you when a root is behind.

</details>

<details>
<summary><b>Your private project list</b></summary>

`BDOS_PROJECTS.txt`, next to `bdos.sh`, holds your projects. Git ignores it, and BDOS keeps a copy in `000_SYSTEM/BDOS_PROJECTS.txt` that it uses when the first one is missing. No list at all is fine too.

If your clone is older than 2.1, that list is still in Git, and switching branches or pulling will delete it. Copy it first: `cp BDOS_PROJECTS.txt BDOS_PROJECTS.backup.txt`, and copy it back afterwards.

</details>

<details>
<summary><b>Upgrading a v1 tree in place (legacy)</b></summary>

For a new Mac, use `import`. This reorganises an existing tree in place.

`~/BDOS` and the external drive were installed with the v1 layout (12 zones, 92 folders). `./bdos.sh upgrade` prints every move it would make and changes nothing. With `--apply` it:

- moves each v1 folder to its v2 home (for example `001_PERSONAL` to `300_PERSONAL`, `750_VAULT/03_NOTES` to `700_KNOWLEDGE/720_NOTES`, each zone's `99_ARCHIVE` to `900_ARCHIVE/<zone>`);
- turns a non-empty `300_CONTENT` into a numbered project;
- parks what it cannot place with confidence in `800_INBOX/FROM_V1_...`;
- removes v1 folders only when they are completely empty;
- never overwrites: if a name already exists at the destination, the item stays where it is and is reported as a conflict;
- fills in the v2 folders and saves the full list of moves in `000_SYSTEM/030_CHANGELOG`.

Back up before applying. Paths change, so anything that points into BDOS by path (aliases, scripts, agent instructions) needs updating afterwards.

</details>

<details>
<summary><b>What BDOS will not do</b></summary>

- Replace a backup: `import` copies files in, but Time Machine or another backup keeps them safe.
- Configure macOS, Time Machine or FileVault.
- Touch anything outside the BDOS root, or any path containing `DDOS`, also when a link leads there. A root that is itself a link is refused.

</details>

<details>
<summary><b>Files in this repository</b></summary>

| File | Purpose |
|---|---|
| `bdos.sh` | The tool. The structure is defined once, at the top of this file. |
| `BDOS_PROJECTS.txt` | Your projects, recreated on a new Mac. Private: Git ignores it. `BDOS_PROJECTS.example.txt` shows the format. |
| `test_bdos.sh` | Sandbox checks for every command. |
| `.github/workflows/test.yml` | Runs those checks on macOS and Linux at every push to GitHub. |
| `ROADMAP.md` | What comes next, and what was left out on purpose. |
| `CHANGELOG.md` | What changed and why. |
| `test_large.sh` | Imports 10,000 files and one 5 GB file in a throwaway folder. Run it by hand before a release. |
| `archive_v1/` | The v1 documents and installers. Only personal paths were replaced. |
| `docs/` | The two guides and the picture above. |
| `Brewfile.example` | The format of your own, private `Brewfile`. |
| `make_package.sh` | Builds a zip for your drive, with checksums, that installs without GitHub. |

</details>
