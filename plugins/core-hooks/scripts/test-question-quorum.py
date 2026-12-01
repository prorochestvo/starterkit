"""Tests for hooks/question-quorum.py with starterkit-role. Run: python3 -B test-question-quorum.py

The tests build the panel from a temporary starterkit.json. claude, codex and
openrouter-cli are stubs that record their arguments and print a fixed answer. The
tests send nothing over the network.
"""
import importlib.machinery
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
HOOK = HERE.parent / "hooks" / "question-quorum.py"
CORE_BIN = (HERE.parent.parent / "core" / "bin").resolve()
CLEARED = ("AI_OPENROUTER_KEY", "AI_OPENROUTER_KEY_COMMAND", "CODEX_API_KEY", "CODEX_HOME",
           "QUESTION_QUORUM_ACTIVE", "CLAUDE_PROJECT_DIR")

STUB = """#!/bin/sh
# One write per call, so parallel stubs do not interleave their lines.
line="$(basename "$0")"
for a in "$@"; do line="$line $(printf '%s' "$a" | head -n 1)"; done
printf '%s\\n' "$line" >> "$STUB_LOG"
[ -n "$STUB_FAIL" ] && [ "$(basename "$0")" = "$STUB_FAIL" ] && exit 1
printf 'CHOICE: A\\nREASON: r\\n'
"""


def entry(model, lane, *kinds):
    return {"model": model, "lane": lane, "kinds": list(kinds)}


OWNER = {
    "tiers": {
        "high": [entry("fable", "claude", "advisor", "implementer"), entry("astra", "codex", "advisor", "implementer"),
                 entry("g-pro", "openrouter", "advisor"), entry("grok", "openrouter", "advisor"),
                 entry("muse", "openrouter", "advisor"), entry("astra", "openrouter", "advisor")],
        "medium": [entry("sol", "codex", "advisor"), entry("opus", "claude", "advisor", "implementer"),
                   entry("terra", "codex", "advisor", "implementer"), entry("sol", "openrouter", "advisor")],
        "low": [entry("luna", "codex", "implementer"), entry("luna", "openrouter", "implementer"),
                entry("cheap", "openrouter", "advisor"), entry("haiku", "claude", "advisor", "implementer")],
    },
    "roles": {
        "second-opinion": {"tier": "medium", "kind": "advisor", "lane": "codex"},
        "quorum-escalation": {"tier": "medium", "kind": "advisor", "lane": "codex", "model": "terra"},
    },
}

QUESTION = {"tool_input": {"questions": [{"question": "Which?", "multiSelect": False,
                                          "options": [{"label": "A", "description": "a"},
                                                      {"label": "B", "description": "b"}]}]}}


def load(path, name):
    loader = importlib.machinery.SourceFileLoader(name, str(path))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader(name, loader))
    loader.exec_module(module)
    return module


class QuestionQuorumTest(unittest.TestCase):
    def setUp(self):
        self.tmpdir = tempfile.TemporaryDirectory()
        self.tmp = Path(self.tmpdir.name)
        self.home = self.tmp / "home"
        self.config = self.tmp / "config"
        self.stubs = self.tmp / "stubs"
        for path in (self.home, self.config, self.stubs):
            path.mkdir()
        self.log = self.tmp / "stub.log"
        self.env = {k: v for k, v in os.environ.items() if k not in CLEARED}
        self.env.update(HOME=str(self.home), CLAUDE_CONFIG_DIR=str(self.config), XDG_CONFIG_HOME=str(self.tmp / "xdg"),
                        STUB_LOG=str(self.log), PATH=os.pathsep.join([str(self.stubs), str(CORE_BIN), "/usr/bin", "/bin"]))
        self.stub("claude")

    def tearDown(self):
        self.tmpdir.cleanup()

    def stub(self, *names):
        for name in names:
            path = self.stubs / name
            path.write_text(STUB)
            path.chmod(0o755)
        if "codex" in names:
            (self.home / ".codex").mkdir(exist_ok=True)
            (self.home / ".codex" / "auth.json").write_text("{}")
        if "openrouter-cli" in names:
            self.env["AI_OPENROUTER_KEY"] = "test-key"

    def write_config(self, data):
        (self.config / "starterkit.json").write_text(json.dumps(data))

    def panel(self):
        with mock.patch.dict(os.environ, self.env, clear=True):
            hook = load(HOOK, "question_quorum")
            return hook.build_panel(hook.load_resolver())

    def run_hook(self, payload=QUESTION):
        out = subprocess.run([sys.executable, "-B", str(HOOK)], input=json.dumps(payload), capture_output=True,
                             text=True, env=self.env)
        calls = self.log.read_text().splitlines() if self.log.exists() else []
        return out, calls

    # Stand-in choice -------------------------------------------------------------------

    def test_stand_in_is_never_low_or_a_non_advisor(self):
        # The only medium openrouter entry is an implementer; low has an advisor. codex is
        # absent, so voter 2 needs a stand-in, and no entry qualifies.
        self.write_config({
            "tiers": {"high": [entry("fable", "claude", "advisor")],
                      "medium": [entry("sol", "codex", "advisor"), entry("worker", "openrouter", "implementer")],
                      "low": [entry("cheap", "openrouter", "advisor"), entry("luna", "openrouter", "implementer")]},
            # The hook ignores the tier and the kind of this stand-in role.
            "roles": {"quorum-stand-in": {"tier": "low", "kind": "implementer", "lane": "openrouter"}}})
        self.stub("openrouter-cli")
        voters, stand_ins, escalation, notes = self.panel()
        self.assertEqual([v.alias if v else None for v in voters], ["fable", None])
        self.assertEqual(stand_ins, [None, None])
        self.assertTrue(any(n.startswith("stand-in for voter 2") for n in notes), notes)

    def test_stand_in_has_the_tier_of_the_missing_voter(self):
        self.write_config(OWNER)
        self.stub("openrouter-cli")  # no codex: voter 2 (medium) and the escalation are missing
        voters, stand_ins, escalation, notes = self.panel()
        self.assertEqual([v.alias if v else None for v in voters], ["fable", None])
        self.assertEqual([(s.alias, s.lane) for s in stand_ins], [("g-pro", "openrouter"), ("sol", "openrouter")])
        self.assertIsNone(escalation)

    def test_low_tier_voter_gets_no_stand_in(self):
        self.write_config({"roles": {"quorum-voter": [{"tier": "low", "kind": "advisor", "lane": "codex"},
                                                      {"tier": "high", "kind": "advisor", "lane": "claude"}],
                                     "quorum-stand-in": {"tier": "medium", "kind": "advisor"}}})
        voters, stand_ins, _, notes = self.panel()
        self.assertIsNone(voters[0])
        self.assertIsNone(stand_ins[0])
        self.assertIn("voter 1: no stand-in for a low-tier voter", notes)

    # The hook ---------------------------------------------------------------------------

    def test_claude_only_makes_no_call_and_shows_a_note(self):
        out, calls = self.run_hook()
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertEqual(calls, [])
        message = json.loads(out.stdout)["systemMessage"]
        self.assertIn("only 1 advisor available", message)
        log = (self.config / "runtime-state" / "question-quorum" / "quorum.log").read_text()
        self.assertNotIn("asking codex", log)

    def test_owner_config_asks_the_before_models(self):
        self.write_config(OWNER)
        self.stub("codex", "openrouter-cli")
        out, calls = self.run_hook()
        self.assertEqual(out.returncode, 2, out.stderr)
        self.assertIn("do NOT ask the user", out.stderr)
        sol = subprocess.run([str(CORE_BIN / "model-id"), "sol"], capture_output=True, text=True).stdout.strip()
        claude = [c for c in calls if c.startswith("claude")]
        self.assertEqual(len(claude), 1)
        self.assertTrue(claude[0].startswith("claude -p --model fable "), claude)
        codex = [c for c in calls if c.startswith("codex")]
        self.assertEqual(len(codex), 1)
        self.assertIn("-m %s -c model_reasoning_effort=\"low\"" % sol, codex[0])
        self.assertFalse(any(c.startswith("openrouter-cli") for c in calls), "no stand-in when both voters answer")

    def test_owner_config_failed_voter_asks_stand_in_and_escalation(self):
        self.write_config(OWNER)
        self.stub("codex", "openrouter-cli")
        self.env["STUB_FAIL"] = "codex"
        out, calls = self.run_hook()
        # Voter 1 and the openrouter stand-in of voter 2 agree; the escalation failed.
        self.assertEqual(out.returncode, 2, out.stderr)
        sol_or = subprocess.run([str(CORE_BIN / "model-id"), "--openrouter", "sol"], capture_output=True,
                                text=True).stdout.strip()
        terra = subprocess.run([str(CORE_BIN / "model-id"), "terra"], capture_output=True, text=True).stdout.strip()
        self.assertTrue(any(c.startswith("openrouter-cli --caller question-quorum -m " + sol_or) for c in calls), calls)
        self.assertTrue(any(c.startswith("codex") and "-m " + terra in c for c in calls), calls)
        log = (self.config / "runtime-state" / "question-quorum" / "quorum.log").read_text()
        self.assertIn("asking sol/openrouter, terra/codex", log)


if __name__ == "__main__":
    unittest.main()
