"""Tests for the scripts that take their models from starterkit-role: second-opinion.sh,
backlog-triage.sh and codex-limits.py. Run: python3 -B role_scripts_test.py

Each test runs in a temporary HOME and CLAUDE_CONFIG_DIR. The model CLIs (claude, codex,
openrouter-cli) are stubs that record their arguments and print a fixed answer. Nothing is
sent over the network.
"""
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
SECOND_OPINION = HERE / "second-opinion.sh"
BACKLOG = HERE / "backlog-triage.sh"
CODEX_LIMITS = HERE / "codex-limits.py"
CLEARED = ("AI_OPENROUTER_KEY", "AI_OPENROUTER_KEY_COMMAND", "CODEX_API_KEY", "CODEX_HOME")

# The owner's configuration from plan 261130.0017: the scripts must pick the models of the
# "before" table with it.
OWNER = {
    "tiers": {
        "high": [
            {"model": "fable", "lane": "claude", "kinds": ["advisor", "implementer"]},
            {"model": "astra", "lane": "codex", "kinds": ["advisor", "implementer"]},
            {"model": "g-pro", "lane": "openrouter", "kinds": ["advisor"]},
            {"model": "grok", "lane": "openrouter", "kinds": ["advisor"]},
            {"model": "muse", "lane": "openrouter", "kinds": ["advisor"]},
            {"model": "astra", "lane": "openrouter", "kinds": ["advisor"]},
        ],
        "medium": [
            {"model": "sol", "lane": "codex", "kinds": ["advisor"]},
            {"model": "opus", "lane": "claude", "kinds": ["advisor", "implementer"]},
            {"model": "terra", "lane": "codex", "kinds": ["advisor", "implementer"]},
            {"model": "sol", "lane": "openrouter", "kinds": ["advisor"]},
        ],
        "low": [
            {"model": "luna", "lane": "codex", "kinds": ["implementer"]},
            {"model": "luna", "lane": "openrouter", "kinds": ["implementer"]},
            {"model": "cheap", "lane": "openrouter", "kinds": ["advisor"]},
            {"model": "haiku", "lane": "claude", "kinds": ["advisor", "implementer"]},
        ],
    },
    "roles": {
        "second-opinion": {"tier": "medium", "kind": "advisor", "lane": "codex"},
        "quorum-escalation": {"tier": "medium", "kind": "advisor", "lane": "codex", "model": "terra"},
    },
    "branches": {"protected": ["main", "stage", "prod"], "integration": ["dev", "main", "alpha"]},
}

# A stub records "NAME ARGS..." in $STUB_LOG and prints $STUB_ANSWER (codex writes it to -o).
STUB = """#!/bin/sh
# One write per call, so parallel stubs do not interleave their lines.
line="$(basename "$0")"
for a in "$@"; do line="$line $a"; done
printf '%s\\n' "$line" >> "$STUB_LOG"
cat > /dev/null
out=""
while [ $# -gt 0 ]; do [ "$1" = "-o" ] && out="$2"; shift; done
if [ -n "$out" ]; then printf '%s\\n' "$STUB_ANSWER" > "$out"; else printf '%s\\n' "$STUB_ANSWER"; fi
"""


def model_id(alias, openrouter=False):
    args = [str(HERE / "model-id")] + (["--openrouter"] if openrouter else []) + [alias]
    return subprocess.run(args, capture_output=True, text=True, check=True).stdout.strip()


class RoleScriptsTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.home = self.tmp / "home"
        self.config = self.tmp / "config"
        self.stubs = self.tmp / "stubs"
        for path in (self.home, self.config, self.stubs):
            path.mkdir()
        self.log = self.tmp / "stub.log"
        self.env = {k: v for k, v in os.environ.items() if k not in CLEARED}
        self.env.update(HOME=str(self.home), CLAUDE_CONFIG_DIR=str(self.config),
                        XDG_CONFIG_HOME=str(self.tmp / "xdg"), STUB_LOG=str(self.log), STUB_ANSWER="",
                        PATH=os.pathsep.join([str(self.stubs), str(HERE), "/usr/bin", "/bin"]))
        self.repo = self.tmp / "repo"
        self.repo.mkdir()

    def tearDown(self):
        files = sorted(self.tmp.rglob("*"), key=lambda p: len(p.parts), reverse=True)
        for path in files:
            if path.is_symlink() or path.is_file():
                path.unlink()
            else:
                path.rmdir()
        self.tmp.rmdir()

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

    def owner(self):
        (self.config / "starterkit.json").write_text(json.dumps(OWNER))
        self.stub("claude", "codex", "openrouter-cli")

    def calls(self):
        return self.log.read_text().splitlines() if self.log.exists() else []

    def run_script(self, *args, cwd=None):
        return subprocess.run([str(args[0])] + [str(a) for a in args[1:]], capture_output=True, text=True,
                              env=self.env, cwd=str(cwd or self.repo))

    def git(self, *args):
        subprocess.run(["git", "-C", str(self.repo)] + list(args), check=True, capture_output=True,
                       env=dict(self.env, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@t", GIT_COMMITTER_NAME="t",
                                GIT_COMMITTER_EMAIL="t@t"))

    def master_repo(self):
        self.git("init", "-q", "-b", "master")
        (self.repo / "a.txt").write_text("one\n")
        self.git("add", "a.txt")
        self.git("commit", "-q", "-m", "init")
        self.git("checkout", "-q", "-b", "feature")
        (self.repo / "a.txt").write_text("two\n")
        self.git("commit", "-q", "-am", "change")

    # second-opinion.sh ------------------------------------------------------------------

    def test_second_opinion_claude_only_is_skipped_with_a_note(self):
        self.stub("claude")
        out = self.run_script(SECOND_OPINION, "-t", "-")
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertIn("skipped", out.stderr)
        self.assertIn("NOTHING WAS REVIEWED", out.stderr)
        self.assertEqual(self.calls(), [])

    def test_second_opinion_owner_ladder_matches_before(self):
        self.owner()
        self.env["STUB_ANSWER"] = json.dumps({"verdict": "approve", "summary": "ok", "findings": []})
        expected = {2: ["g-pro", "grok"], 3: ["g-pro", "grok", "muse"], 4: ["g-pro", "grok", "muse", "astra"]}
        for tier, aliases in expected.items():
            self.log.unlink(missing_ok=True)
            out = subprocess.run([str(SECOND_OPINION), "--tier", str(tier), "-t", "-"], input="diff --git a b\n+x\n",
                                 capture_output=True, text=True, env=self.env, cwd=str(self.repo))
            self.assertEqual(out.returncode, 0, out.stderr)
            models = sorted(line.split(" -m ")[1].split()[0] for line in self.calls())
            self.assertEqual(models, sorted(model_id(a, openrouter=True) for a in aliases))
            if tier == 4:
                self.assertIn("fable (claude lane)", out.stderr)

    def test_second_opinion_branch_base_is_the_default_branch(self):
        self.master_repo()
        (self.config / "starterkit.json").write_text(json.dumps({"branches": {"default": "master"}}))
        self.stub("openrouter-cli")
        out = self.run_script(SECOND_OPINION, "--or", "x/y", "-t", "branch", cwd=self.repo)
        self.assertNotIn("no such base ref", out.stderr)
        self.assertIn("OpenRouter reviewer(s)", out.stderr)

    def test_second_opinion_branch_without_default_names_the_reason(self):
        self.master_repo()
        self.stub("openrouter-cli")
        out = self.run_script(SECOND_OPINION, "--or", "x/y", "-t", "branch", cwd=self.repo)
        self.assertEqual(out.returncode, 1)
        self.assertIn("no default branch", out.stderr)
        self.assertIn("origin/HEAD", out.stderr)

    # backlog-triage.sh ------------------------------------------------------------------

    def draft(self):
        backlog = self.repo / ".agents" / "plans" / "backlog"
        backlog.mkdir(parents=True)
        path = backlog / "261201.M.0001.some-entry.md"
        path.write_text("# Some entry\n\nA concrete problem.\n")
        return path

    def test_backlog_owner_models_match_before(self):
        self.owner()
        entry = self.draft()
        self.env["STUB_ANSWER"] = '{"create":true,"duplicate_of":null,"reason":"r"}'
        out = self.run_script(BACKLOG, "--gate", "-f", entry, "-d", entry.parent)
        result = json.loads(out.stdout)
        self.assertEqual(result["decided_by"], "sol+opus")
        self.assertEqual(sorted(result["votes"]), ["fable", "opus", "sol"])
        self.assertIsNone(result["votes"]["fable"])
        calls = sorted(self.calls())
        self.assertEqual(len(calls), 2)
        self.assertTrue(calls[0].startswith("claude -p --model opus"), calls)
        self.assertIn("-m " + model_id("sol"), calls[1])

        self.log.unlink()
        self.env["STUB_ANSWER"] = '{"worth":true,"priority":"H","reason":"r"}'
        out = self.run_script(BACKLOG, "--assess", "-f", entry)
        result = json.loads(out.stdout)
        self.assertEqual(result["assessed_by"], "cheap+sol")
        calls = self.calls()
        self.assertTrue(calls[0].startswith("openrouter-cli --caller backlog-triage -t cheap"), calls)
        self.assertIn("-m " + model_id("sol"), calls[1])
        self.assertIn("model_reasoning_effort=low", calls[1])

    def test_backlog_gate_split_asks_the_owner_decider(self):
        self.owner()
        entry = self.draft()
        # codex votes create=false, claude create=true: the decider (fable) settles it.
        (self.stubs / "codex").write_text(STUB.replace('"$STUB_ANSWER"', "'{\"create\":false,\"reason\":\"no\"}'"))
        self.env["STUB_ANSWER"] = '{"create":true,"duplicate_of":null,"reason":"yes"}'
        out = self.run_script(BACKLOG, "--gate", "-f", entry, "-d", entry.parent)
        result = json.loads(out.stdout)
        self.assertEqual(result["decided_by"], "fable")
        self.assertEqual(sorted(result["votes"]), ["fable", "opus", "sol"])

    def test_backlog_claude_only_notes_skipped_seats(self):
        self.stub("claude")
        entry = self.draft()
        self.env["STUB_ANSWER"] = '{"create":true,"duplicate_of":null,"reason":"r"}'
        out = self.run_script(BACKLOG, "--gate", "-f", entry, "-d", entry.parent)
        result = json.loads(out.stdout)
        self.assertEqual(result["decided_by"], "opus")
        self.assertEqual(len(self.calls()), 1, "the decider is the same model as the only voter")
        self.assertTrue(any(s.startswith("backlog-gate seat 1:") for s in result["skipped"]), result)

        self.log.unlink()
        self.env["STUB_ANSWER"] = '{"worth":true,"priority":"M","reason":"r"}'
        out = self.run_script(BACKLOG, "--assess", "-f", entry)
        result = json.loads(out.stdout)
        self.assertEqual(result["assessed_by"], "haiku")
        self.assertEqual(result["skipped"], [])

    def test_backlog_no_model_says_none_is_available(self):
        entry = self.draft()
        out = self.run_script(BACKLOG, "--assess", "-f", entry)
        result = json.loads(out.stdout)
        self.assertEqual(result["assessed_by"], "none")
        self.assertIn("no reviewer is available", result["reason"])
        self.assertEqual(len(result["skipped"]), 2)
        out = self.run_script(BACKLOG, "--gate", "-f", entry, "-d", entry.parent)
        result = json.loads(out.stdout)
        self.assertEqual((result["create"], result["decided_by"]), (True, "none"))
        self.assertIn("no gate model is available", result["reason"])

    # codex-limits.py --------------------------------------------------------------------

    def test_codex_limits_without_codex_exits_0_with_a_note(self):
        out = self.run_script(CODEX_LIMITS)
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertIn("not installed", out.stdout)
        self.assertEqual(out.stderr, "")


if __name__ == "__main__":
    unittest.main()
