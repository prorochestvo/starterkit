"""Tests for claude-call. Run: python3 -B claude_call_test.py

The Messages API is a mock of urlopen and claude is a stub that records its arguments.
No test uses the network or makes a paid call.
"""
import contextlib
import importlib.machinery
import importlib.util
import io
import json
import os
import sys
import tempfile
import unittest
import urllib.error
from pathlib import Path
from unittest import mock

HERE = Path(__file__).resolve().parent
KEY = "test-key-7f3a"

# The stub records its arguments and whether ANTHROPIC_API_KEY reached it.
STUB = """#!/bin/sh
printf '%s|api-key=%s\\n' "$*" "${ANTHROPIC_API_KEY:-unset}" >> "$STUB_LOG"
cat > /dev/null
echo subscription answer
"""


def load():
    loader = importlib.machinery.SourceFileLoader("claude_call", str(HERE / "claude-call"))
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader("claude_call", loader))
    loader.exec_module(module)
    return module


class Response(io.BytesIO):
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


def answer(text, stop="end_turn"):
    content = [{"type": "thinking", "thinking": ""}] + ([{"type": "text", "text": text}] if text else [])
    return Response(json.dumps({"content": content, "stop_reason": stop,
                                "usage": {"input_tokens": 5, "output_tokens": 2}}).encode())


class ClaudeCallTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        (root / "stubs").mkdir()
        stub = root / "stubs" / "claude"
        stub.write_text(STUB)
        stub.chmod(0o755)
        self.log = root / "stub.log"
        self.config = root / "config"
        env = {k: v for k, v in os.environ.items() if k != "STARTERKIT_ANTHROPIC_KEY_COMMAND"}
        env.update(PATH=os.pathsep.join([str(root / "stubs"), "/usr/bin", "/bin"]), STUB_LOG=str(self.log),
                   CLAUDE_CONFIG_DIR=str(self.config), ANTHROPIC_API_KEY="must-not-reach-claude")
        patcher = mock.patch.dict(os.environ, env, clear=True)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.addCleanup(self.tmp.cleanup)
        self.module = load()
        self.requests = []

    def run_call(self, args, key_command=None, response=None):
        if key_command is not None:
            os.environ["STARTERKIT_ANTHROPIC_KEY_COMMAND"] = key_command

        def urlopen(request, timeout):
            self.requests.append(request)
            if isinstance(response, Exception):
                raise response
            return response

        stdin = mock.Mock(buffer=io.BytesIO(b"Reply ok"))
        stdout = mock.Mock(buffer=io.BytesIO())
        stderr = io.StringIO()
        with mock.patch.object(sys, "argv", ["claude-call"] + args), \
                mock.patch.object(sys, "stdin", stdin), mock.patch.object(sys, "stdout", stdout), \
                mock.patch.object(self.module.signal, "signal"), \
                mock.patch.object(self.module.urllib.request, "urlopen", urlopen), \
                contextlib.redirect_stderr(stderr):
            self.module.main()
        return stdout.buffer.getvalue().decode(), stderr.getvalue()

    def calls(self):
        return self.log.read_text().splitlines() if self.log.exists() else []

    def assert_subscription(self, out, err, api_key="unset"):
        self.assertEqual(out, "subscription answer\n")
        self.assertIn("route subscription", err)
        self.assertNotIn(KEY, err)
        calls = self.calls()
        self.assertEqual(len(calls), 1, calls)
        self.assertTrue(calls[0].startswith("-p --model haiku --effort low --setting-sources  --tools "), calls)
        self.assertTrue(calls[0].endswith("|api-key=" + api_key), calls)

    def test_unset_key_command_uses_the_subscription_quietly(self):
        out, err = self.run_call(["-m", "haiku", "-e", "low"])
        self.assert_subscription(out, err, api_key="must-not-reach-claude")
        self.assertEqual(self.requests, [])
        self.assertNotIn("failed", err)

    def test_failing_key_command_uses_the_subscription(self):
        out, err = self.run_call(["-m", "haiku", "-e", "low"], key_command="exit 3")
        self.assert_subscription(out, err)
        self.assertIn("exited 3", err)
        self.assertEqual(self.requests, [])

    def test_http_error_uses_the_subscription(self):
        error = urllib.error.HTTPError("https://api.anthropic.com/v1/messages", 400, "Bad Request", {},
                                       io.BytesIO(b'{"error": {"type": "invalid_request_error"}}'))
        out, err = self.run_call(["-m", "haiku", "-e", "low"], key_command="echo " + KEY, response=error)
        self.assert_subscription(out, err)
        self.assertIn("HTTP 400", err)

    def test_network_error_uses_the_subscription(self):
        out, err = self.run_call(["-m", "haiku", "-e", "low"], key_command="echo " + KEY,
                                 response=urllib.error.URLError("unreachable"))
        self.assert_subscription(out, err)
        self.assertIn("URLError", err)

    def test_slow_key_command_uses_the_subscription_within_the_api_timeout(self):
        out, err = self.run_call(["-m", "haiku", "-e", "low", "--api-timeout", "1"], key_command="sleep 5")
        self.assert_subscription(out, err)
        self.assertIn("TimeoutExpired", err)
        self.assertEqual(self.requests, [])

    def test_empty_answer_uses_the_subscription(self):
        out, err = self.run_call(["-m", "haiku", "-e", "low"], key_command="echo " + KEY,
                                 response=answer("", stop="max_tokens"))
        self.assert_subscription(out, err)
        self.assertIn("incomplete answer, stop max_tokens", err)

    def test_cut_answer_uses_the_subscription(self):
        out, err = self.run_call(["-m", "haiku", "-e", "low"], key_command="echo " + KEY,
                                 response=answer("partial verdict", stop="max_tokens"))
        self.assert_subscription(out, err)

    def test_success_prints_the_api_text(self):
        out, err = self.run_call(["-m", "haiku", "-e", "low"], key_command="echo " + KEY, response=answer("ok"))
        self.assertEqual(out, "ok\n")
        self.assertIn("route api, claude-haiku-5-5", err)
        self.assertNotIn(KEY, err)
        self.assertEqual(self.calls(), [])
        request = self.requests[0]
        self.assertEqual(request.unredirected_hdrs.get("X-api-key"), KEY)
        body = json.loads(request.data)
        self.assertEqual(body["model"], "claude-haiku-5-5")
        self.assertEqual(body["output_config"], {"effort": "low"})
        self.assertNotIn("speed", body)
        self.assertNotIn(KEY, request.full_url + json.dumps(body))
        rows = (self.config / "runtime-state" / "claude-call" / "usage.tsv").read_text().splitlines()
        self.assertEqual(rows[0].split("\t")[1:], ["claude-haiku-5-5", "5", "0", "0", "2"])

    def test_no_effort_leaves_the_model_default(self):
        self.run_call(["-m", "opus"], key_command="echo " + KEY, response=answer("ok"))
        body = json.loads(self.requests[0].data)
        self.assertEqual(body["model"], "claude-opus-5-5")
        self.assertNotIn("output_config", body)


if __name__ == "__main__":
    unittest.main()
