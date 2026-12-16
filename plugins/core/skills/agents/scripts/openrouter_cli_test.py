import importlib.machinery
import importlib.util
import json
import os
import unittest
from unittest.mock import patch

HERE = os.path.dirname(os.path.realpath(__file__))
_loader = importlib.machinery.SourceFileLoader("openrouter_cli", os.path.join(HERE, "openrouter-cli"))
_spec = importlib.util.spec_from_loader("openrouter_cli", _loader)
cli = importlib.util.module_from_spec(_spec)
_loader.exec_module(cli)


class _Response:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False

    def read(self):
        return json.dumps({"choices": [{"message": {"content": "ok"}}], "model": "m", "usage": {}}).encode()


class CallerHeaderTest(unittest.TestCase):
    def run_cli(self, *argv):
        sent = []

        def urlopen(req, timeout):
            sent.append(req)
            return _Response()

        with patch.dict(os.environ, {cli.KEY_VAR: "test-key"}, clear=False), \
                patch.object(cli, "_keys", None), \
                patch.object(cli, "caller", "claude-code"), \
                patch.object(cli.urllib.request, "urlopen", urlopen), \
                patch.object(cli.sys, "argv", ["openrouter-cli", *argv]), \
                patch.object(cli, "read_stdin", return_value=""), \
                patch("sys.stdout"), patch("sys.stderr"):
            os.environ.pop(cli.KEY_COMMAND_VAR, None)
            cli.main()
        self.assertEqual(len(sent), 1)
        return sent[0].get_header("X-title")

    def test_default_caller(self):
        self.assertEqual(self.run_cli("-m", "x/y", "hi"), "claude-code")

    def test_given_caller(self):
        self.assertEqual(self.run_cli("--caller", "second-opinion", "-m", "x/y", "hi"), "second-opinion")


if __name__ == "__main__":
    unittest.main()
