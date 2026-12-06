# Owner-action contract

If the work needs an action that the agent cannot do, give the owner one
runnable script, not a list of separate steps.

Examples: sudo with a password, an interactive login, an action on a
protected branch, a license or payment action, physical access, an
unavailable credential, or an irreversible action not already
authorized.

Do not hand off work that the agent can do.

Before you run or hand off a step, make sure that it is still necessary.
For a delete, confirm that the target exists (for example, use
`git ls-remote` for a remote branch). An old local view is not evidence.
Do not hand off an optional cleanup step that was denied, such as the
deletion of a merged branch, a worktree, or replaced files. Report it as
a remaining item.

## Build the handoff during the work

When an owner-only action becomes likely, start the script. Add the exact
commands while you have the context. Keep the script in a scratch
directory while it changes. Hand it off from a stable path, for example
`/tmp/<task>-owner-actions.sh`.

If more than one script is necessary, supply one top-level caller, so
that the owner runs one command.

## Script contract

The script must:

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

## Handoff

When someone asks what is blocked on the owner:

- give the one command to run;
- state what it changes and whether a change is irreversible;
- state what evidence the script prints on success.

After you hand off an owner-only step, continue the authorized work that
does not depend on its result. State what you will do during that time.
Wait only when no such work remains.

Before you declare a task blocked, prepare the owner-action script if
the blocker can be written as commands.
