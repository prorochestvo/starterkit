"""Tests for starterkit-role. Run: python3 -B starterkit_role_test.py

Each test runs the script in a temporary HOME and CLAUDE_CONFIG_DIR. The PATH holds only
the stub directory. No test uses the network.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPT = HERE / "starterkit-role"


def real_git():
    """The real git binary. On some systems, the git on PATH is a shim that is slow with a new HOME."""
    found = shutil.which("git")
    if found is None:
        return None
    try:
        exec_path = subprocess.run([found, "--exec-path"], capture_output=True, text=True).stdout.strip()
    except OSError:
        return found
    candidate = Path(exec_path) / ("git.exe" if os.name == "nt" else "git")
    return str(candidate) if candidate.is_file() else found


REAL_GIT = real_git()
CLEARED = ("AI_OPENROUTER_KEY", "AI_OPENROUTER_KEY_COMMAND", "CODEX_API_KEY", "CODEX_HOME")


class StarterkitRoleTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.home = self.tmp / "home"
        self.config = self.tmp / "config"
        self.stubs = self.tmp / "stubs"
        for path in (self.home, self.config, self.stubs):
            path.mkdir()
        self.env = {k: v for k, v in os.environ.items() if k not in CLEARED}
        self.env.update(HOME=str(self.home), USERPROFILE=str(self.home), CLAUDE_CONFIG_DIR=str(self.config),
                        XDG_CONFIG_HOME=str(self.tmp / "xdg"), PATH=str(self.stubs))
        self.stub("claude")

    def tearDown(self):
        files = sorted(self.tmp.rglob("*"), key=lambda p: len(p.parts), reverse=True)
        for path in files:
            if path.is_symlink() or path.is_file():
                path.unlink()
            else:
                path.rmdir()
        self.tmp.rmdir()

    def stub(self, name):
        path = self.stubs / (name + ".bat" if os.name == "nt" else name)
        path.write_text("@echo off\n" if os.name == "nt" else "#!/bin/sh\nexit 0\n")
        path.chmod(0o755)

    def write_config(self, data):
        (self.config / "starterkit.json").write_text(json.dumps(data))

    def run_role(self, *args, cwd=None):
        out = subprocess.run([sys.executable, "-B", str(SCRIPT)] + list(args), capture_output=True, text=True,
                             env=self.env, cwd=str(cwd or self.tmp))
        return out.returncode, out.stdout.splitlines(), out.stderr

    def fields(self, *args):
        code, lines, _ = self.run_role(*args)
        return code, [line.split("\t") for line in lines]

    # Roles ------------------------------------------------------------------------------

    def test_no_file_gives_claude_lanes_only(self):
        self.assertEqual(self.fields("plan-review"), (0, [["opus", "claude", "opus"]]))
        self.assertEqual(self.fields("implementer"), (0, [["haiku", "claude", "haiku"]]))
        self.assertEqual(self.fields("implementer-fallback"), (0, [["sonnet", "claude", "sonnet"]]))
        code, rows = self.fields("--list")
        self.assertEqual(code, 1)
        for row in rows:
            self.assertTrue(row[1] == "none" or row[2] == "claude", row)
        code, rows = self.fields("second-opinion")
        self.assertEqual(code, 1)
        self.assertEqual(rows[0][0], "none")

    def test_partial_file_keeps_defaults_for_other_keys(self):
        self.stub("codex")
        (self.home / ".codex").mkdir()
        (self.home / ".codex" / "auth.json").write_text("{}")
        self.write_config({
            "tiers": {"high": [{"model": "fable", "lane": "claude", "kinds": ["advisor"]}],
                      "medium": [{"model": "opus", "lane": "claude", "kinds": ["advisor"]},
                                 {"model": "sol", "lane": "codex", "kinds": ["advisor"]}]},
            "roles": {"second-opinion": {"tier": "medium", "kind": "advisor", "lane": "codex"}},
        })
        self.assertEqual(self.fields("plan-review"), (0, [["fable", "claude", "fable"]]))
        self.assertEqual(self.fields("code-review"), (0, [["opus", "claude", "opus"]]))
        self.assertEqual(self.fields("drafting"), (0, [["haiku", "claude", "haiku"]]))
        code, rows = self.fields("second-opinion")
        self.assertEqual(code, 0)
        self.assertEqual(rows[0][1:], ["codex", "sol"])

    def test_missing_cli_skips_the_entry(self):
        (self.home / ".codex").mkdir()
        (self.home / ".codex" / "auth.json").write_text("{}")
        self.write_config({"tiers": {"medium": [{"model": "sol", "lane": "codex", "kinds": ["advisor"]},
                                                {"model": "opus", "lane": "claude", "kinds": ["advisor"]}]}})
        self.assertEqual(self.fields("backlog-assess-escalation"), (0, [["opus", "claude", "opus"]]))
        code, rows = self.fields("blocking-decision")
        self.assertEqual(code, 1)
        self.assertEqual(rows[0][0], "none")
        self.assertIn("codex not found on PATH", rows[0][1])

    def test_missing_codex_credential(self):
        self.stub("codex")
        self.write_config({"tiers": {"medium": [{"model": "sol", "lane": "codex", "kinds": ["advisor"]}]}})
        code, rows = self.fields("blocking-decision")
        self.assertEqual(code, 1)
        self.assertIn("codex has no credential", rows[0][1])
        self.env["CODEX_API_KEY"] = "x"
        self.assertEqual(self.fields("blocking-decision")[0], 0)

    def test_missing_openrouter_key_and_no_key_command_run(self):
        if (HERE.parent / "skills" / "cli-openrouter" / ".env").exists():
            self.skipTest("a skill-directory .env exists in this checkout")
        self.stub("openrouter-cli")
        self.write_config({"tiers": {"medium": [{"model": "sol", "lane": "openrouter", "kinds": ["advisor"]}]}})
        code, rows = self.fields("quorum-stand-in")
        self.assertEqual(code, 1)
        self.assertIn("openrouter-cli has no key", rows[0][1])
        marker = self.tmp / "ran"
        self.env["AI_OPENROUTER_KEY_COMMAND"] = "touch %s" % marker
        code, rows = self.fields("quorum-stand-in")
        self.assertEqual(code, 0)
        self.assertEqual(rows[0][1:], ["openrouter", "sol"])
        self.assertFalse(marker.exists(), "the key command must not run")
        del self.env["AI_OPENROUTER_KEY_COMMAND"]
        env_file = self.tmp / "xdg" / "cli-openrouter" / ".env"
        env_file.parent.mkdir(parents=True)
        env_file.write_text("AI_OPENROUTER_KEY=\n")
        self.assertEqual(self.fields("quorum-stand-in")[0], 1)
        env_file.write_text("export AI_OPENROUTER_KEY='k'\n")
        self.assertEqual(self.fields("quorum-stand-in")[0], 0)

    def test_seats_of_one_role_take_distinct_entries(self):
        self.write_config({
            "tiers": {"high": [{"model": "fable", "lane": "claude", "kinds": ["advisor"]},
                               {"model": "opus", "lane": "claude", "kinds": ["advisor"]}]},
            "roles": {"pair": [{"tier": "high", "kind": "advisor"}, {"tier": "high", "kind": "advisor"}]},
        })
        code, rows = self.fields("pair")
        self.assertEqual(code, 0)
        self.assertEqual([row[2] for row in rows], ["fable", "opus"])

    def test_tie_break_is_one_claude_seat_and_one_codex_seat(self):
        self.stub("codex")
        (self.home / ".codex").mkdir()
        (self.home / ".codex" / "auth.json").write_text("{}")
        self.write_config({"tiers": {"high": [{"model": "fable", "lane": "claude", "kinds": ["advisor"]},
                                              {"model": "astra", "lane": "codex", "kinds": ["advisor"]}]}})
        code, rows = self.fields("tie-break")
        self.assertEqual(code, 0)
        self.assertEqual([row[1:] for row in rows], [["claude", "fable"], ["codex", "astra"]])

    def test_unknown_role(self):
        code, lines, err = self.run_role("no-such-role")
        self.assertEqual((code, lines), (2, []))
        self.assertIn("unknown role", err)

    def test_invalid_config(self):
        self.write_config({"tiers": {"high": [{"model": "fable", "lane": "agy", "kinds": ["advisor"]}]}})
        code, _, err = self.run_role("plan-review")
        self.assertEqual(code, 2)
        self.assertIn("lane must be one of", err)
        (self.config / "starterkit.json").write_text("{")
        self.assertEqual(self.run_role("--list")[0], 2)

    def test_hook_disabled(self):
        self.write_config({"hooks": {"disabled": ["question-quorum"]}})
        self.assertEqual(self.run_role("--hook-disabled", "question-quorum.py")[0], 0)
        self.assertEqual(self.run_role("--hook-disabled", "question-quorum")[0], 0)
        self.assertEqual(self.run_role("--hook-disabled", "review-commit-msg.sh")[0], 1)

    # Branches ---------------------------------------------------------------------------

    def make_repo(self, origin_head=None):
        if REAL_GIT is None:
            self.skipTest("git is not installed")
        try:
            os.symlink(REAL_GIT, str(self.stubs / Path(REAL_GIT).name))
        except OSError:
            self.skipTest("cannot link git into the stub PATH")
        repo = self.tmp / "repo"
        repo.mkdir()

        def git(*args):
            subprocess.run([REAL_GIT, "-C", str(repo), "-c", "user.name=t", "-c", "user.email=t@example.com"]
                           + list(args), check=True, capture_output=True, env=self.env)

        git("init", "-q")
        git("commit", "-q", "--allow-empty", "-m", "init")
        if origin_head:
            git("update-ref", "refs/remotes/origin/" + origin_head, "HEAD")
            git("symbolic-ref", "refs/remotes/origin/HEAD", "refs/remotes/origin/" + origin_head)
        return repo

    def test_origin_head_fallback(self):
        repo = self.make_repo("trunk")
        code, lines, _ = self.run_role("--branches", "--repo", str(repo))
        self.assertEqual((code, lines), (0, ["default\ttrunk", "protected\ttrunk", "integration\t"]))
        self.assertEqual(self.run_role("--branches", "default", cwd=repo)[:2], (0, ["trunk"]))

    def test_no_branch_source(self):
        repo = self.make_repo()
        code, lines, _ = self.run_role("--branches", "default", "--repo", str(repo))
        self.assertEqual(code, 1)
        self.assertTrue(lines[0].startswith("none\t"))

    def test_project_file_overrides_user_branches(self):
        repo = self.make_repo("trunk")
        self.write_config({"branches": {"default": "main", "protected": ["main", "stage"],
                                        "integration": ["dev"]}})
        self.assertEqual(self.run_role("--branches", "protected", "--repo", str(repo))[:2], (0, ["main", "stage"]))
        (repo / ".claude").mkdir()
        (repo / ".claude" / "starterkit.json").write_text(json.dumps({"branches": {"default": "master",
                                                                                   "protected": ["master"]}}))
        code, lines, _ = self.run_role("--branches", "--repo", str(repo))
        self.assertEqual((code, lines), (0, ["default\tmaster", "protected\tmaster", "integration\tdev"]))
        (repo / ".claude" / "starterkit.json").write_text(json.dumps({"tiers": {}}))
        self.assertEqual(self.run_role("--branches", "--repo", str(repo))[0], 2)


if __name__ == "__main__":
    unittest.main()
