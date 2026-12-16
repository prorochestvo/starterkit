Leaf of `core:engineering` (was `common-contracts` `references/operator-actions.md`). Covers: Owner-only actions: a password, sudo, a login, a protected action, a credential, or anything else the agent genuinely cannot perform.

# Owner-action contract

If the work needs an action that the agent cannot do, give the owner the
exact command, not a list of separate steps. Use the full script
contract below only for a destructive step.

Examples: sudo with a password, an interactive login, an action on a
protected branch, a license or payment action, physical access, an
unavailable credential, or an irreversible action not already
authorized.

Do not hand off work that the agent can do, and do not ask the owner to
approve a step that is already authorized. A step is owner-only only if
it is an action that the agent cannot do (see the examples above) or the
system denies the action itself. A hook that blocks only part of the
output does not block the step. For example, a privacy hook blocks
output that shows the owner's private data. Do the same work in a form
that the hook allows: read the value into a variable inside the command,
use it there, and do not print it. If a permission or classifier denies
the action itself, do not change the command form to get past the
denial (global `AGENTS.md`, Autonomy). Hand off a necessary step only
if the applicable rules permit the handoff and the owner can perform
it. Otherwise, report the blocker. Report a denied optional step as a
remaining item (below).

Before you run or hand off a step, make sure that it is still necessary.
For a delete, confirm that the target exists (for example, use
`git ls-remote` for a remote branch). An old local view is not evidence.
Do not hand off an optional cleanup step that was denied, such as the
deletion of a merged branch, a worktree, or replaced files. Report it as
a remaining item.

## Script contract for a destructive step

If more than one script is necessary, supply one top-level caller, so
that the owner runs one command. The script must:

1. print what it will do and identify irreversible actions;
2. ask for confirmation one time, not for each step;
3. be idempotent and resumable;
4. check the host, tools, repository state, and credentials before it changes anything;
5. prepare the backup and rollback before the first destructive action;
6. distinguish an installation or action failure from a verification failure;
7. support `DRY=1` when it writes outside the working tree;
8. print evidence of the final state at the end.

For remote privileged work, stage the full privileged procedure securely.
Run it in one TTY-backed sudo session, not in many independent sudo
calls. Use restrictive permissions, and use traps to remove staged files
that hold secrets. Do not put secrets in argv.

A probe that has no permission to find the state reports `unknown`. It
must not print a false healthy or success verdict.

## Owner-machine portability

A script for the owner runs on the owner's machine. Write it for that
machine's OS and shell. If they are not known, do not use GNU-only local
commands or features from Bash 4 or later (macOS ships Bash 3.2). As an
alternative, do those operations on the remote host.

## Interactive commands

If an owner-run command prompts, run `set -o pipefail` before it. End the
command line with `2>&1 | tee <log>`. Do not pipe the output to `tail`:
`tail` prints only at end of input and hides the prompt. Without
`pipefail`, the pipeline returns the exit status of `tee`, not of the
command.

Make the script print a line that names the step, the host, and the
environment before each step that asks for a password. Inside the script,
do not pipe or redirect the stdout of an `ssh -t` that runs sudo.

## Handoff

When someone asks what is blocked on the owner:

- give the one command to run;
- state what it changes and whether a change is irreversible;
- state what evidence the script prints on success.

After you hand off an owner-only step, continue the authorized work that
does not depend on its result. State what you will do during that time.
Wait only when no such work remains.
