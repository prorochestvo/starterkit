#!/usr/bin/env python3
"""UserPromptSubmit: if a prompt starts with ~wtf or ~ok, tell the agent to run skill-tuner.

Without this hook, skill-tuner (leaf of core:agents) loads only if the agent matches the prompt to it.
On any error the hook prints nothing and exits 0, so it does not block a prompt.
"""
import json
import re
import sys

MARKER = re.compile(r"^\s*~(wtf|wft|ok)(?![a-z])(\[[^\]]*\])?", re.IGNORECASE)


def main() -> None:
    try:
        prompt = json.load(sys.stdin).get("prompt") or ""
    except (ValueError, AttributeError):
        return
    m = MARKER.match(prompt)
    if not m:
        return
    kind = "~ok" if m.group(1).lower() == "ok" else "~WTF"
    context = (
        f"This prompt carries the owner's {kind} remark marker. After handling the request "
        "itself, invoke the `core:agents` skill with the Skill tool, read its leaf "
        "`references/skill-tuner.md`, and run its full "
        "procedure: triage, edit, commit, log, chat report. Do not edit any skill without "
        "reading skill-tuner first."
    )
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "UserPromptSubmit", "additionalContext": context}}))


if __name__ == "__main__":
    try:
        main()
    except Exception:  # noqa: BLE001 — fail open
        pass
