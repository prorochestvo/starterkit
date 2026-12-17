# Statusline

The Claude Code statusline: model, effort, context fill, 5-hour and weekly usage on the first
line; the branch and the session folder on the second line.

| File | Purpose |
|---|---|
| `ccstatusline.json` | Layout for `ccstatusline` |
| `cc-field.sh` | Fields from the statusline JSON: `effort`, `ctx`, `git`, `cwd` |
| `cc-usage.sh` | 5-hour (`d`) and weekly (`w`) usage from `api.anthropic.com/api/oauth/usage` |

`cc-usage.sh` uses an endpoint that Anthropic does not document. It can stop working after a
Claude Code or API change. If `bin/codex-usage.py` exists in the Claude configuration
directory and is executable, `cc-usage.sh` also runs it on the same refresh cadence.

## Requirements

- `ccstatusline` (npm, global): `npm install -g ccstatusline`.
- `jq`, `curl`, `git`.

## Version

Each script has a `# statusline-version: N` line. This folder is the source. The files in
the Claude configuration directory (`${CLAUDE_CONFIG_DIR:-$HOME/.claude}`) are installed copies. Do not edit the installed copies. Change the files here,
increase `N` in both scripts, and land the change through the usual starterkit flow.

## Install or update

Use this procedure when the owner asks to install the statusline or to check its version
("проверь версию статусбара").

1. Use this folder in the installed `core` plugin: `${CLAUDE_SKILL_DIR}/../../statusline/`
   from the `core:agents` skill. Update the marketplace first if the owner asks for the
   latest version.
2. Compare the `statusline-version` line of `cc-field.sh` and `cc-usage.sh` there with the
   same files in the Claude configuration directory. If a file is missing, or a version is different, go to step 4.
3. If the versions are the same, compare the three files. If they are identical, report
   the version and stop. If they are different, the installed copy was edited: show the
   diff and stop. These changes must go to this folder first.
4. Copy `cc-field.sh`, `cc-usage.sh` and `ccstatusline.json` to the Claude configuration
   directory.
5. Make sure `settings.json` in the Claude configuration directory has this key:

   ```json
   "statusLine": {
     "type": "command",
     "command": "ccstatusline --config \"${CLAUDE_CONFIG_DIR:-$HOME/.claude}/ccstatusline.json\"",
     "refreshInterval": 10
   }
   ```

6. Report the old and the new version.
