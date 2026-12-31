import importlib.machinery
import importlib.util
import json
import os
from types import SimpleNamespace
import unittest
from unittest.mock import patch

HERE = os.path.dirname(os.path.realpath(__file__))
_loader = importlib.machinery.SourceFileLoader("openrouter_cli", os.path.join(HERE, "openrouter-cli"))
_spec = importlib.util.spec_from_loader("openrouter_cli", _loader)
cli = importlib.util.module_from_spec(_spec)
with patch("subprocess.run", return_value=SimpleNamespace(stdout="test/luna\n")):
    _loader.exec_module(cli)


class _Response:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False

    def read(self):
        return json.dumps({"choices": [{"message": {"content": "ok"}}], "model": "m", "usage": {}}).encode()


class CallerHeaderTest(unittest.TestCase):
    def run_cli(self, *argv, tier=None):
        sent = []

        def urlopen(req, timeout):
            sent.append(req)
            return _Response()

        with patch.dict(os.environ, {cli.KEY_VAR: "test-key"}, clear=False), \
                patch.object(cli, "_keys", None), \
                patch.object(cli, "caller", "claude-code"), \
                patch.object(cli, "env_files_value", return_value=None), \
                patch.object(cli.urllib.request, "urlopen", urlopen), \
                patch.object(cli.sys, "argv", ["openrouter-cli", *argv]), \
                patch.object(cli, "read_stdin", return_value=""), \
                patch("sys.stdout"), patch("sys.stderr"):
            os.environ.pop(cli.KEY_COMMAND_VAR, None)
            os.environ.pop(cli.TIER_VAR, None)
            if tier is not None:
                os.environ[cli.TIER_VAR] = tier
            cli.main()
        self.assertEqual(len(sent), 1)
        return sent[0]

    def test_default_caller(self):
        self.assertEqual(self.run_cli("-m", "x/y", "hi").get_header("X-title"), "claude-code")

    def test_given_caller(self):
        self.assertEqual(self.run_cli("--caller", "second-opinion", "-m", "x/y", "hi").get_header("X-title"), "second-opinion")

    def payload(self, *argv, tier=None):
        req = self.run_cli(*argv, tier=tier)
        return json.loads(req.data)

    def test_tier_model_chains(self):
        for tier in ("free", "cheap", "luna", "summary", "draft", "review"):
            with self.subTest(tier=tier):
                payload = self.payload("-t", tier, "hi")
                chain = cli.TIERS[tier]
                self.assertEqual(payload["model"], chain[0])
                if len(chain) > 1:
                    self.assertEqual(payload["models"], chain)

    def test_review_reasoning_default(self):
        self.assertEqual(self.payload("-t", "review", "hi")["reasoning"], {"effort": "medium"})

    def test_explicit_think_overrides_tier(self):
        self.assertEqual(self.payload("-t", "review", "--think", "high", "hi")["reasoning"],
                         {"effort": "high"})

    def test_summary_disables_reasoning(self):
        self.assertEqual(self.payload("-t", "summary", "hi")["reasoning"], {"enabled": False})

    def test_explicit_model_disables_reasoning(self):
        payload = self.payload("-m", "x/y", "hi")
        self.assertEqual(payload["reasoning"], {"enabled": False})
        self.assertEqual(payload["model"], "x/y")

    def test_default_uses_free_tier(self):
        payload = self.payload("hi")
        self.assertEqual(payload["model"], cli.TIERS["free"][0])
        self.assertNotIn("models", payload)

    def test_tier_variable_sets_default(self):
        self.assertEqual(self.payload("hi", tier="summary")["models"], cli.TIERS["summary"])

    def test_explicit_tier_overrides_variable(self):
        self.assertEqual(self.payload("-t", "review", "hi", tier="summary")["models"], cli.TIERS["review"])

    def test_unknown_tier_variable_stops(self):
        with self.assertRaises(SystemExit) as stop:
            self.payload("hi", tier="nope")
        self.assertEqual(stop.exception.code, 1)


if __name__ == "__main__":
    unittest.main()
