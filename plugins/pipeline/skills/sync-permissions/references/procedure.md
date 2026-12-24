Procedure of the `pipeline:sync-permissions` slash command; also read through the `core:agents` router. Covers: Merge the starterkit's canonical permission allow/deny lists into this project's .claude/settings.json. Use after updating the starterkit, when wiring an existing project into the marketplace, or to audit local permission drift.

Update the permissions in this project's `.claude/settings.json` to the starterkit
canon. The canonical fragments are in the skill directory, one level above this file
(`${CLAUDE_PLUGIN_ROOT}/skills/sync-permissions/` when installed as a plugin):

- `core.json`: the allow list (coreutils, git) and the deny list (`.env`, `.idea`,
  destructive git/rm) for all stacks.
- `stack-go.json` / `stack-flutter.json`: the toolchain allow and deny lists of each
  stack.

Steps:

1. Read the project's `.claude/settings.json`. If it is absent, stop and tell the owner
   to scaffold first (install.sh): this skill merges, it does not create the file.
2. Find the active stacks: `go.mod` in the repository (Go), `stack-flutter@...` in `enabledPlugins` (Flutter).
3. Read `core.json` and the fragment of each active stack.
4. **Merge by addition only.** Add the `allow` and `deny` entries of the fragments to
   the existing arrays. Never remove or change an existing entry. Never change other
   keys (`extraKnownMarketplaces`, `enabledPlugins`, hooks, and so on).
   Keep the 2-space JSON indentation. Do not add an exact duplicate.
5. Report three lists:
   - **Added**: the canonical entries that were absent and that you merged.
   - **Local extras**: entries in the project but not in the canon. Do not change
     them. Mark the candidates for the canon (useful for many projects, safe) and the
     one-time approvals that the owner can remove by hand.
   - **Local-settings overlap**: if `.claude/settings.local.json` exists, its entries
     that the canon now covers. They are safe to remove from the local file by hand.
6. Before you finish, make sure that the result parses (`python3 -m json.tool`).

Do not edit `.claude/settings.local.json`: it is a personal file. Only report on it.
