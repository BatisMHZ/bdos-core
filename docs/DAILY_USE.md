# Daily use, alone and with AI agents

## Your week

| When | Command |
|---|---|
| A file arrives | Save it in `800_INBOX`. Nothing else. |
| Once a week | `bdos status`, then `bdos inbox --apply` |
| You start something | `bdos new-project "Name" --template software` |
| It is finished | `bdos archive 200_PROJECTS/203_NAME` |
| You look for something | `bdos search boiler invoice` |
| Once a month | `bdos drive`, `bdos duplicates`, `bdos agents` |

`bdos` here is the shortcut from [Start here](../START_HERE.md); without it, use `./bdos.sh`.

These commands only look and never change a file: `status`, `verify`, `search`, `drive`, `duplicates`, `agents`, and `inbox`, `import`, `setup` without `--apply`.

## Several AI tools on one project

A project with a template has four files that every tool shares:

| File | Holds | Changes |
|---|---|---|
| `HANDOVER.md` | where the work stands and the next step | replaced at the end of every session |
| `TASKS.md` | what is open | all the time |
| `DECISIONS.md` | what you decided and why | only when you decide something |
| `PROJECT.md` | the goal, and when it is done | rarely |

Start a session with:

> Read AGENTS.md and HANDOVER.md, tell me in two sentences where we are, then continue with the next step.

End it with:

> Update TASKS.md and replace HANDOVER.md so that another tool can continue without asking me.

Then open the same folder in the next tool. If its two sentences are wrong, the handover was not good enough: correct the file, not only the chat.

One tool at a time per project. Two agents writing the same files at once will overwrite each other.

## Which tool gets which rules

| Tool | Root rules | Project rules |
|---|---|---|
| Claude Code | by itself, through `CLAUDE.md` | by itself |
| Codex | through the project's `AGENTS.md`, which sends it there | by itself |
| Cursor | through a User Rule you add once, or the project's `AGENTS.md` | by itself |
| Chat without access to files | paste or attach `AGENTS.md` and `HANDOVER.md` | the same |

`./bdos.sh agents` checks what can be checked. Rules are instructions, not locks: approve deletions, moves and pushes yourself, and keep a backup.
