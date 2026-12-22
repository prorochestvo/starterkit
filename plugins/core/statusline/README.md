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

If another local job already polls the same endpoint, set `CC_USAGE_FEED` to the file it
writes (the same JSON response). While that file belongs to the user and is younger than
`CC_USAGE_FEED_MAX_AGE` seconds (default 720), `cc-usage.sh` reads it and does not call the
API. Set the variable in the `env` block of `settings.json`.

## Requirements

- `ccstatusline` (npm, global): `npm install -g ccstatusline`.
- `jq`, `curl`, `git`.

## Limits

- The usage numbers belong to the account, not to a session. All sessions of one Unix user
  and one configuration directory share one cache in `/tmp/claude-usage-<uid>`, refreshed
  every 30 minutes. A session with `CLAUDE_CONFIG_DIR` set has its own cache,
  `/tmp/claude-usage-<uid>-<cksum of the directory>`.
- With `CLAUDE_CONFIG_DIR` set, the token comes only from `CLAUDE_CODE_OAUTH_TOKEN` or
  `.credentials.json` in that directory, never from the default Keychain entry. On macOS
  such a session usually shows `…` instead of numbers.

## Version

Each script has a `# statusline-version: N` line. This folder is the source. The files in
the Claude configuration directory (`${CLAUDE_CONFIG_DIR:-$HOME/.claude}`) are installed copies. Do not
edit the installed copies. When you change any of the three files here, increase `N` in both
scripts, and land the change through the usual starterkit flow.

## Install or update

Use this procedure when the owner asks to install the statusline or to check its version
("проверь версию статусбара"). "Source" is this folder: the directory that holds this
`README.md` in the installed `core` plugin. "Installed" is the Claude configuration
directory. If the owner asks for the latest version, update the marketplace first.

1. Read `N` from the `statusline-version` line of `cc-field.sh` and `cc-usage.sh` in the
   source and in the installed copies. Compare the values as numbers.
2. If an installed `N` is greater than the source `N`, report that the plugin cache is older
   and stop.
3. If the installed `N` is equal to the source `N` and the three files are different, the
   installed copy was edited. Show the diff and stop. These changes must go to the source
   first.
4. If a file is missing, has no version line, or its `N` is lower, copy `cc-field.sh`,
   `cc-usage.sh` and `ccstatusline.json` from the source to the installed directory.
5. Make sure `settings.json` in the installed directory has this key. If `statusLine` is
   present with a different value, replace it and report the old value.

   ```json
   "statusLine": {
     "type": "command",
     "command": "ccstatusline --config \"${CLAUDE_CONFIG_DIR:-$HOME/.claude}/ccstatusline.json\"",
     "refreshInterval": 10
   }
   ```

6. Report the old and the new version, and any change to `settings.json`.
