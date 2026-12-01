#!/usr/bin/env python3
"""Print the live Codex rate limits.

The script asks `codex app-server` through stdio JSON-RPC (account/rateLimits/read). The
request is live. The session rollouts under ~/.codex/sessions hold only the value of the
last non-ephemeral Codex turn, and that value can be days old.

Without the codex CLI, the script prints one line that says the CLI is absent, and
exits 0. There are no Codex limits to read, and a caller that matches "LIMIT REACHED"
continues.
"""
import datetime, json, shutil, subprocess, sys, time

codex = shutil.which("codex")
if codex is None:
    print("codex: not installed (codex not found on PATH); no Codex limits to read")
    sys.exit(0)
proc = subprocess.Popen([codex, "app-server"], stdin=subprocess.PIPE,
                        stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)


def send(message):
    proc.stdin.write(json.dumps(message) + "\n")
    proc.stdin.flush()


send({"jsonrpc": "2.0", "id": 1, "method": "initialize",
      "params": {"clientInfo": {"name": "codex-limits", "version": "1"}}})
send({"jsonrpc": "2.0", "method": "initialized", "params": {}})
send({"jsonrpc": "2.0", "id": 2, "method": "account/rateLimits/read"})

result, deadline = None, time.time() + 30
while time.time() < deadline:
    line = proc.stdout.readline()
    if not line:
        break
    message = json.loads(line)
    if message.get("id") == 2:
        result = message.get("result")
        if result is None:
            sys.exit("codex: %s" % message.get("error"))
        break
proc.kill()
if result is None:
    sys.exit("codex: no answer from app-server within 30s")

limits = result.get("rateLimits") or {}
names = {300: "5-hour", 10080: "weekly"}
print("plan: %s" % limits.get("planType"))
for key in ("primary", "secondary"):
    window = limits.get(key)
    if not window:
        continue
    resets = datetime.datetime.fromtimestamp(window["resetsAt"]).strftime("%Y-%m-%d %H:%M")
    label = names.get(window.get("windowDurationMins"), "%s min" % window.get("windowDurationMins"))
    print("%-7s used %3d%%   resets %s" % (label, window.get("usedPercent", 0), resets))
credits = (result.get("rateLimitResetCredits") or {}).get("availableCount")
if credits:
    print("free full resets available: %d" % credits)
if limits.get("rateLimitReachedType"):
    print("LIMIT REACHED: %s" % limits["rateLimitReachedType"])
