# BDOS roadmap

Light to run, not limited in what it does. BDOS is one Bash script on ordinary files and folders. It needs no server, database, subscription or background service, and it uses established tools instead of rebuilding them.

**Target:** a future clean macOS installation. BDOS 2.1 is the tested foundation; 2.2 is the version meant for daily use on the new Mac, and is complete once it has been reviewed.

## Fixed decisions

- Ten zones, a flat inbox, one archive, one `AGENTS.md`.
- The core works with only what macOS ships. Extra tools unlock extra commands; if one is missing, the command says how to install it.
- Commands that sort, compare or find duplicates only report. Moving or deleting always takes an explicit step.
- No personal files, project content or credentials in this public repository.

## 2.1 Safe foundation

Implemented: `import`, protection against links that lead outside the tree, agent rules with a Claude Code adapter, `update-docs`, tests on Linux and macOS through GitHub.

Released: merged on 2026-12-24 after an independent review (qualified commit `7ceb431`).

- [x] all tests, and the large import, pass on macOS with its own Bash 3.2, and on Linux
- [ ] on the new Mac: the plan of the real drive (`import /Volumes/FSM-BDOS`, without `--apply`) has been read and makes sense
- [x] the pull request is reviewed

## 2.2 Complete workspace

In build order. Each step is usable by itself.

| # | Feature | Built on | Done when |
|---|---|---|---|
| 1 (built) | `setup`: checks FileVault, Time Machine, free space and tools; installs apps from your own Brewfile | Homebrew Bundle | a dry run changes nothing; a second run finds nothing to do |
| 2 (built) | `new-project --template basic/software/content/business` | plain folders you can edit in `400_ASSETS/440_TEMPLATES` | without the option, projects stay bare; existing files are never replaced |
| 3 (built) | `status` as a full overview: projects, inbox, agent rules, drive, last backup | macOS tools | each line that needs attention names the command that fixes it |
| 4 (built) | `inbox`: suggests a home for each file, moves only the ones you approve | Spotlight and its document reader, which already read PDF and Word; `organize` would have needed Python and a second set of rules | nothing moves without approval; unsure stays in the inbox |
| 5 (built) | `drive`: what is missing or different between Mac and SSD | what macOS has; it also understands the old v1 layout, which rclone does not | read-only on both sides |
| 6 (built) | `duplicates`: lists identical files | what macOS has; Czkawka stays useful for similar pictures | report only, no delete option |
| 7 (built) | `search`: by name and content, limited to BDOS | Spotlight, and notes read directly | finds a known note and a known PDF |
| 8 (built) | `agents`: are the rules current, does each project load them | plain file checks | detects a missing or outdated rule file |

The software template holds `PROJECT.md`, `TASKS.md`, `DECISIONS.md` and `HANDOVER.md`, so a second AI tool can pick up where the first stopped. Its `AGENTS.md` points to the root rules and never copies them.

`doctor` is part of `setup` (check only), `projects` is part of `status`, and `backup` is a check in `status`: Time Machine does the work.

## Later, or not

- **restic, chezmoi, fzf, fd, just:** useful tools, and nothing in BDOS prevents using them. They get integrated when a real need shows up.
- **Agent registry:** left out. A list of installed tools goes stale and no agent needs it.
- **Desktop app (3.0):** only if daily use shows the command line is not enough.

## Tool check, December 2026

- `brew bundle` is part of Homebrew itself; the old `homebrew-bundle` repository is archived.
- jdupes moved from GitHub to Codeberg. Czkawka covers the same need.
- Mackup's link mode breaks preferences on macOS 14 and later. Not used.
- Before each integration: check the licence, the latest release and the macOS version it supports, and test in a sandbox.
