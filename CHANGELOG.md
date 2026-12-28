# Changelog

## 2.5.0 - in development

- New folders for working with several AI agents: `570_DESKS`, `580_SHARED` and `590_TO_DELETE`. `AGENTS.md` has rules for one current file instead of many copies, for cleaning up, and for a size check before moving a lot.
- `agents` shows how much space the agents use, including their hidden folders.

## 2.4.1 - in development

- `collect` keeps folders together that are listed in `000_SYSTEM/010_RULES/COLLECT_FOLDERS.txt`. Of equal files, the one in such a folder is kept.
- Old `AGENTS.md`, `CLAUDE.md` and `GEMINI.md` go to `SORT`, so that they do not become active. Files with recovery codes are pointed out.

## 2.4.0 - in development (tested before as 2.3.0)

- New command `collect`: takes one copy of each file from a messy drive with many duplicates, sorts it in, cleans up its name, and puts what it is unsure about in `800_INBOX/SORT`. The drive is only read.
- The manifest also says why each file was sorted where it is, and lists every place a duplicate was found.
- Fixed, also for `import`: a file with the macOS rule "deny delete" could not be cleared from the working folder, so the command ended with an error although every file had arrived.
- `collect` and `import` read every copy once more at the end and compare its checksum, not only its size.
- `collect` lists everything it leaves on the source: links, hidden folders, possible logins, app data, pipes. A separate count makes sure that nothing is missing from the list.
- Both read the originals again at the end too, also those left as duplicates or already here. If one changed or vanished in the meantime, the result is "not complete" and the manifest names it.
- At the end the source is searched once more. New files, changed links and empty files that got content are named, and the result is "not complete".
- Names with a line break or tab are listed on one line each, also inside hidden folders and projects.
- `inbox SORT` works through one folder of the inbox; `=` repeats the last folder.

## 2.2.1 - 2026-12-25

From the first run on a real Mac, with 1.46 million files.

- `import --skip <folder>` leaves a folder out without deleting it; `--skip node_modules` leaves out every folder with that name.
- The import plan is faster, says that it is looking, and points out files that usually hold passwords or keys.
- Fixed: file names were shown as `"//AGENTS.md` on macOS. Only the display was wrong.
- Fixed: commands in the guides no longer carry `#` comments, which the Terminal of macOS does not accept.

## 2.2.0 - 2026-12-24

- New command `setup`: checks encryption, backup, free space, Git, Homebrew, apps and agent rules, and says how to fix what is missing. `--apply` installs the apps in your Brewfile; it changes no settings.
- Project templates `basic`, `software`, `content` and `business`, for new projects (`new-project --template`) and existing ones (`template`). Your own templates work too.
- `status` shows everything at a glance: also agent rules, last backup, external drive, free space, and open tasks and handovers per project. Each point that needs attention names the command for it.
- New command `inbox`: suggests a home for every file by its name and its text, in German and English. With `--apply` it asks one by one and moves what you approve. Your own rules go in `INBOX_RULES.txt`.
- New command `drive`: what is missing or different between the tree and the external drive, also for an old v1 drive. `--full` compares contents.
- New command `duplicates`: lists files with the same content, largest first. Deletes nothing.
- New command `search`: by name and by text, PDF and Word included.
- New command `agents`: checks that Claude Code, Codex and Cursor get the rules, for the root and every project.
- Installation package: `make_package.sh` builds a zip with checksums that installs without GitHub.
- `START_HERE.md`: how to use BDOS, on one page.
- Two guides: `docs/NEW_MAC.md` and `docs/DAILY_USE.md`.
- `setup` never runs a Brewfile that contains more than plain entries, because Homebrew executes it as code, even to check it.
- `search` says when Spotlight is off or has not read new documents yet, instead of claiming that nothing exists.
- A tree on an external drive: refused when no drive is connected at `/Volumes/<name>`, and an import stops at once when it is pulled out.
- Handovers between AI tools: `HANDOVER.md`, `TASKS.md` and `DECISIONS.md`, with rules for agents to read and update them.

## 2.1.0 - 2026-12-24

- New command `import`: copies a drive or an older BDOS (v1 or v2) into this tree. Plan by default, source only read, nothing overwritten, every copy checked by SHA-256, safe to repeat after an interruption.
- New look: colour, symbols and a progress bar in the terminal, plain text everywhere else (`--plain`, `NO_COLOR`). Clearer `--help`, redesigned README.
- Only one command at a time can change a tree. A lock left by a killed command is cleared by itself.
- The tree keeps a copy of the private project list and uses it when the list next to the script is missing.
- Import checks each copy in a staging folder before giving it its real name, never replaces a file that appears at the last moment, keeps folder dates and tags, shows progress, and reads files that are already here only once.
- Fixed: a BDOS root that is a link is refused, and the real location is checked, so a link can no longer lead an install into `DDOS` or a system folder.
- Import refuses a target drive without hard links (exFAT, FAT) instead of using a weaker method, and only cleans up staging folders that its own journal names.
- Fixed: folders BDOS itself writes to (such as `000_SYSTEM/030_CHANGELOG`) may not be links, and a `README.md` link that leads nowhere is not followed.
- `BDOS_PROJECTS.txt` is now private and ignored by Git; `BDOS_PROJECTS.example.txt` is the public example.
- Personal paths removed from `archive_v1`.
- Fixed: `upgrade` could move files out of a folder outside BDOS when a v1 folder was a link to it. `archive`, `install` and the other commands that write now refuse zones and paths that lead through a link.
- `upgrade` is now a legacy command; a new Mac uses `import`.
- New Mac checklist in `README.md`; plan for 2.2 in `ROADMAP.md`.
- `AGENTS.md` now has a routing table: what a file is, and where it goes.
- Numbering exception: repeatable workflows may number their steps with two digits (`01_`, `02_`).
- Walk test added to `README.md`.
- `AGENTS.md` opens with "read this first": the rules are mandatory, projects cannot loosen them, and an agent asks when unsure.
- New `CLAUDE.md` at the root that loads `AGENTS.md`. Without it, Claude Code would skip the BDOS rules in any project with its own `CLAUDE.md`.
- New command `update-docs`: brings `README.md` and `AGENTS.md` in an existing tree up to date and archives the old ones. `install` and `verify` report when they are behind.
- Fixed: the `200_PROJECTS` test now says "not money", so it no longer contradicts the rule that money is always `600_FINANCE`.
- Fixed: `status` measures how long a file has been in the inbox, not how old the file is.
- Tests run on macOS and Linux on GitHub at every push.

## 2.0.0 - 2026-11-15

A simpler structure with one home per kind of file. Tested in a sandbox on Linux (shellcheck clean, bash 3.2 syntax only); not yet run on macOS.

**Structure**

- 12 zones became 10 on clean hundreds. `001_PERSONAL` is now `300_PERSONAL`; `700_REFERENCE` and `750_VAULT` merged into `700_KNOWLEDGE`; `300_CONTENT` is gone, because a content channel is a project.
- 92 standard folders became 45.
- Overlaps removed: all money and tax in `600_FINANCE`; all brand and templates in `400_ASSETS`; SOPs and playbooks together in `700_KNOWLEDGE/730_PLAYBOOKS`; agent work output in the inbox, agent run logs in `500_AGENTS/560_LOGS`.
- One archive: the per-zone `99_ARCHIVE` folders are replaced by `900_ARCHIVE/<zone>/...`. This closes the old open question about which archive to use.
- `800_INBOX` is flat.
- Zone-coded numbering: standard folders are the tens inside their zone's hundred (`610_BUDGETS`, `620_INVOICES`), so every number is unique across the tree. Nothing deeper is numbered.
- Every zone has a one-sentence test, which replaces the filing-boundary rules.

**Tool**

- One script, `bdos.sh`, with commands (`install`, `verify`, `status`, `new-project`, `archive`, `save-projects`, `upgrade`) instead of a versioned installer filename.
- `upgrade` moves a v1 tree into the v2 layout: plan by default, `--apply` to act, never overwrites, removes only empty folders, logs every move.
- `install` refuses to lay v2 over a v1 tree and points to `upgrade`.
- `status` shows inbox size and age, project counts and structure health in three lines.
- `archive` moves one item to `900_ARCHIVE` with its path kept; archived projects keep their number and are not recreated.
- Generated docs reduced to `README.md` and `AGENTS.md` at the BDOS root.
- Project scaffolding (`--scaffold`) removed: projects are bare folders.

**Project**

- Six governance documents replaced by `README.md` and this file. The originals are in `archive_v1/`.
- The DDOS migration specification is retired with them; the `DDOS` path guard stays.

**Still open**

- Run `./test_bdos.sh` once on macOS.
- Apply `upgrade` to `~/BDOS` and the external drive.
- Put this folder under Git.
- Decide which root is the working copy and which is the backup: the Mac or the drive.

## 1.6.0 - 2026-11-15

No-argument install to `~/BDOS`, project list, `--new-project`, `--save-projects`, stricter `--verify`. Structure unchanged from 1.5.1. Superseded the same day.

## 1.5.1 - 2026-10-01

First installer. Installed on the external drive `FSM-BDOS` and later at `~/BDOS`. Full history in `archive_v1/00_PROJECT_CONTROL/DECISION_LOG.md`.
