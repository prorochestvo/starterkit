"""Tests for codex-limits.py. Run: python3 -B role_scripts_test.py

Each test runs in a temporary HOME and CLAUDE_CONFIG_DIR, with a PATH that has no codex CLI.
No test uses the network.
"""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
CODEX_LIMITS = HERE / "codex-limits.py"
CLEARED = ("AI_OPENROUTER_KEY", "AI_OPENROUTER_KEY_COMMAND", "CODEX_API_KEY", "CODEX_HOME",
           "STARTERKIT_ANTHROPIC_KEY_COMMAND")


class CodexLimitsTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.home = self.tmp / "home"
        self.config = self.tmp / "config"
        for path in (self.home, self.config):
            path.mkdir()
        self.env = {k: v for k, v in os.environ.items() if k not in CLEARED}
        self.env.update(HOME=str(self.home), CLAUDE_CONFIG_DIR=str(self.config),
                        XDG_CONFIG_HOME=str(self.tmp / "xdg"),
                        PATH=os.pathsep.join([str(HERE), "/usr/bin", "/bin"]))

    def tearDown(self):
        files = sorted(self.tmp.rglob("*"), key=lambda p: len(p.parts), reverse=True)
        for path in files:
            if path.is_symlink() or path.is_file():
                path.unlink()
            else:
                path.rmdir()
        self.tmp.rmdir()

    def test_codex_limits_without_codex_exits_0_with_a_note(self):
        out = subprocess.run([str(CODEX_LIMITS)], capture_output=True, text=True,
                             env=self.env, cwd=str(self.tmp))
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertIn("not installed", out.stdout)
        self.assertEqual(out.stderr, "")


if __name__ == "__main__":
    unittest.main()
