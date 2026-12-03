# Install skill-incubator

Python 3 must be on PATH as `python3` (macOS/Linux). No pip package or compilation is necessary.

1. Install the `skill-incubator` directory as a personal skill in the `skills/` directory of the Claude Code configuration. Or install the `core` plugin, which contains it.
2. From the skill directory, check that `scripts/incubator list` works.
3. Add the short rule from `GLOBAL-CLAUDE-SNIPPET.md` to the global `CLAUDE.md` **only after the user reviews and approves the change**.
4. If the `core-hooks` plugin is enabled, a `SessionStart` hook lists approved trials at session start (`incubator triggers`). It prints nothing if no trial exists.
5. The first write creates the state directory `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/runtime-state/skills/skill-incubator/`. It is separate from the skill, so updates do not erase history. It is per host and is not synced between machines.

The CLI provides persistence and bookkeeping. Claude supplies the semantic match, the procedure text, execution, review, and permission checks. Neither the CLI nor the global rule can guarantee recognition of every repetition in unrelated sessions.

To test without a change to the real state, run this from the skill directory:

```bash
INCUBATOR_HOME="$(mktemp -d)" scripts/incubator list
```

Do not commit the state directory to a repository. Do not store secrets in observations.
