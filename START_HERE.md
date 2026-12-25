# BDOS: start here

**Every file has one place.** Ten numbered folders on your Mac, and one small tool that looks after them.

## 1. Install (once, 5 minutes)

Unzip the package in your home folder and leave it there. Open **Terminal**, type `cd ` with a space, drag the unzipped folder into the window and press Enter. Then:

```bash
shasum -a 256 -c SHA256SUMS
./bdos.sh
echo "alias bdos=\"$PWD/bdos.sh\"" >> ~/.zshrc
```

The first line checks the package: every line has to end in OK. The second builds `~/BDOS`. The third makes the short command `bdos`.

Close Terminal and open it again. Try `bdos status`.

> "Permission denied"? Run `chmod +x bdos.sh`. "From the internet"? Run `xattr -d com.apple.quarantine bdos.sh`.

## 2. Bring your files over

| Type | What happens |
|---|---|
| `bdos import /Volumes/FSM-BDOS` | shows the plan, copies nothing |
| `bdos import /Volumes/FSM-BDOS --apply` | copies, and checks every file |

Your drive is only read, never changed. **Read the plan before you add `--apply`.** Stopped halfway? Run the same line again.

## 3. Every day

| You want to | Type |
|---|---|
| Save a new file | Put it in `800_INBOX`. Done. |
| Sort the inbox | `bdos inbox --apply`, then `y` for yes or Enter to leave it |
| Find something | `bdos search invoice telekom` |
| Start a project | `bdos new-project "Name" --template software` |
| Finish a project | `bdos archive 200_PROJECTS/201_NAME` |
| See how things are | `bdos status` |

## 4. Once a month

| Type | It answers |
|---|---|
| `bdos drive` | What is missing on the drive, or different? |
| `bdos duplicates` | Is the same file there twice? |
| `bdos agents` | Do my AI tools get the rules? |

## 5. With Claude, Codex or Cursor

Open the project folder in the tool and start with:

> Read AGENTS.md and HANDOVER.md, tell me in two sentences where we are, then continue.

End with:

> Update TASKS.md and replace HANDOVER.md so that another tool can continue.

## Where does it go?

| | | | |
|---|---|---|---|
| **000** System | **100** Business | **200** Projects | **300** Personal |
| **400** Assets | **500** Agents | **600** Finance | **700** Knowledge |
| **800** Inbox | **900** Archive | | |

Not sure? `800_INBOX`. Money always goes to `600_FINANCE`.

## Good to know

- BDOS never overwrites a file and never deletes one of yours.
- It is not a backup. Keep Time Machine on, and keep your drive.
- All commands: `bdos --help`
- **Moving to a new Mac, or something went wrong:** `docs/NEW_MAC.md`
- **More on daily use and AI tools:** `docs/DAILY_USE.md`
