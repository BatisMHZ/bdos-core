# New Mac, and recovery

> [!IMPORTANT]
> Keep the external drive unchanged until you have worked with the new Mac for a while. It is your way back.

## Before you wipe the old Mac

- [ ] Copy everything you still need from `~/BDOS` to the external drive, and open a few files there.
- [ ] Have a second backup, so the drive is not the only copy.
- [ ] Push every Git project.
- [ ] Save the list of apps: `brew bundle dump --file=/Volumes/FSM-BDOS/Brewfile`
- [ ] Copy the BDOS package and your private `BDOS_PROJECTS.txt` to the drive.

## On the new Mac

1. Finish Apple's setup, install updates, turn on FileVault and Time Machine.
2. Copy the BDOS package from the drive to the Mac and unzip it. In Terminal, go into the folder and check it: `shasum -a 256 -c SHA256SUMS`. Every line has to end in `OK`.
3. Put your `BDOS_PROJECTS.txt` next to `bdos.sh`, then build the tree: `./bdos.sh`
4. See what would be copied: `./bdos.sh import /Volumes/FSM-BDOS`. Read it. Nothing is copied yet.
5. Copy it: `./bdos.sh import /Volumes/FSM-BDOS --apply`
6. Look through `800_INBOX/IMPORT_REVIEW`, then run `./bdos.sh verify`.
7. Compare once more, contents included: `./bdos.sh drive --full`
8. Install [Homebrew](https://brew.sh). Read your Brewfile, then: `./bdos.sh setup --brewfile /Volumes/FSM-BDOS/Brewfile --apply`
9. See what is left to do: `./bdos.sh setup` and `./bdos.sh agents`

To have the tool at hand, copy its folder into your BDOS project folder and add this line to `~/.zshrc`:

```bash
alias bdos="$HOME/BDOS/200_PROJECTS/205_BDOS_FMS/bdos.sh"
```

## If something goes wrong

| What happened | What to do |
|---|---|
| The import stopped, the Mac slept or the drive came loose | Run the same command again. Finished files are recognised. |
| "NOT COMPLETE" | Read the lines above it, fix them, run it again. Keep the drive. |
| A file is not where you expect it | `./bdos.sh search <name>`, or look in the manifest in `000_SYSTEM/030_CHANGELOG`: it lists every file with its old and new place. |
| Two versions of a file | One has the name, the other is in `800_INBOX/IMPORT_REVIEW`. Compare them and keep the right one. |
| An archived project is needed again | Move it from `900_ARCHIVE/200_PROJECTS` back to `200_PROJECTS`. |
| A file was deleted or damaged later | Time Machine, or the copy on the external drive. |
| "another BDOS command is working" but none is | Try again; a lock left by a stopped command is cleared by itself. |
| You want to start over | The drive is untouched. Rename `~/BDOS`, build a new tree and import again. |
