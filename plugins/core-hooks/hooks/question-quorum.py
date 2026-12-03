#!/usr/bin/env python3
"""PreToolUse (matcher: AskUserQuestion): advisory quorum before a question goes to
the user.

When the main session asks the user a multiple-choice question, the voters of the
role quorum-voter (starterkit-role) answer it first. The default voters are a high
advisor on the claude lane and a medium advisor on the codex lane: two model families.
A stand-in counts only for a voter that did not answer. Thus a slow or not
authenticated voter does not stop the quorum. The role quorum-escalation counts only
if the counted voices are then still fewer than two. The comment above build_panel
gives the reason.

If the counted voices agree on every question of the call, the hook blocks the call
(exit 2). The hook gives the agreed options to the session, which continues and does
not ask the user. If the voices disagree or a voice answers ESCALATE, the full call
goes to the user. The same applies if a question has a shape that the advisors cannot
answer. The hook fails open: it must not block a question that it could not answer
with agreement.

AskUserQuestion takes several questions in one call, so the hook answers every
question of the call.

Consensus needs a minimum of two counted voices. If fewer than two voices are
available (for example only the claude lane), the hook calls no model. The question
goes to the user with a note (systemMessage). A note names each skipped seat.
"""
import concurrent.futures, importlib.machinery, importlib.util, json, os, re, shutil, signal, subprocess, sys, time

# A hook gets a non-interactive PATH, which can omit the usual install directories.
# They go after the inherited PATH, so its order (core's bin/ first) stays.
EXTRA_PATH = ["/opt/homebrew/bin", "/usr/local/bin", os.path.join(os.path.expanduser("~"), ".local", "bin")]

# ADVISOR_TIMEOUT applies to round 1 and FALLBACK_TIMEOUT to round 2 (see main). The
# calls of a round run in parallel. The two rounds together must fit in the hook
# timeout in hooks.json (180s).
ADVISOR_TIMEOUT = 90
FALLBACK_TIMEOUT = 50
MIN_ANSWERS = 2

# Without the log, a report that the quorum does not work cannot be confirmed or excluded.
# Runtime state: ${CLAUDE_CONFIG_DIR:-$HOME/.claude}/runtime-state/question-quorum/
LOG_DIR = os.path.join(os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude"), "runtime-state",
                       "question-quorum")
LOG_PATH = os.path.join(LOG_DIR, "quorum.log")
LOG_MAX = 512_000

PROMPT = """You are one of three independent advisors resolving a multiple-choice \
question raised during a coding session. The goal: the owner is interrupted only \
when advisors disagree or the question is genuinely theirs to answer.

Rules:
- If the decision requires the owner's personal preference, private knowledge, \
scope call, or business context - rather than technical judgment - reply on the \
first line: ESCALATE: <one-line why>.
- Otherwise pick the single best option on technical merit. First line: \
CHOICE: <the option label ONLY, verbatim - no description, nothing after it>. \
Second line: REASON: <one sentence>.
- Output nothing else.

"""


def log(msg):
    try:
        os.makedirs(LOG_DIR, mode=0o700, exist_ok=True)
        if os.path.exists(LOG_PATH) and os.path.getsize(LOG_PATH) > LOG_MAX:
            os.replace(LOG_PATH, LOG_PATH + ".1")
        with open(LOG_PATH, "a", encoding="utf-8") as fh:
            fh.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S')} {msg}\n")
    except OSError:
        pass  # a log failure must not block a question


def _augmented_path():
    return os.pathsep.join([os.environ.get("PATH", "")] + EXTRA_PATH)


def env_with_guards():
    env = dict(os.environ,
               QUESTION_QUORUM_ACTIVE="1",
               COMMIT_MSG_REVIEW_ACTIVE="1",
               PRECOMPACT_SYNTH_ACTIVE="1",
               PATH=_augmented_path())
    return env


def _run(argv, timeout, stdin=None):
    # A new session lets a timeout kill the whole group: claude-call and its claude -p child.
    try:
        p = subprocess.Popen(argv, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                             text=True, env=env_with_guards(), start_new_session=True)
    except OSError:
        return None
    try:
        out, _ = p.communicate(stdin, timeout=timeout)
    except subprocess.TimeoutExpired:
        os.killpg(p.pid, signal.SIGKILL)
        p.communicate()
        return None
    return out.strip() if p.returncode == 0 else None


class Voice:
    """One resolved seat: a model on a lane. effort applies to the codex lane only."""

    def __init__(self, model, lane, alias, effort=None):
        self.model, self.lane, self.alias, self.effort = model, lane, alias, effort
        self.name = "%s/%s" % (alias, lane)

    def ask(self, block, timeout):
        prompt = PROMPT + block
        if self.lane == "claude":
            # Half of the deadline for the API route leaves the other half to claude -p.
            return _run(["claude-call", "-m", self.model, "--api-timeout", str(max(1, int(timeout / 2)))],
                        timeout, stdin=prompt)
        if self.lane == "codex":
            # codex prints a full transcript; the answer is at the end
            effort = ["-c", 'model_reasoning_effort="%s"' % self.effort] if self.effort else []
            return _run(["codex", "exec", "--ephemeral", "--skip-git-repo-check", "-s", "read-only",
                         "-m", self.model] + effort + [prompt], timeout)
        if self.lane == "openrouter":
            # A model without "/" is an openrouter-cli tier, not a model id.
            pick = ["-m", self.model] if "/" in self.model else ["-t", self.model]
            return _run(["openrouter-cli", "--caller", "question-quorum"] + pick + ["-s", PROMPT, block], timeout)
        return None


def load_resolver():
    """Return the starterkit-role module from PATH (core's bin/), or raise LookupError."""
    path = shutil.which("starterkit-role", path=_augmented_path())
    if path is None:
        raise LookupError("starterkit-role not found on PATH; install core@starterkit")
    loader = importlib.machinery.SourceFileLoader("starterkit_role", path)
    module = importlib.util.module_from_spec(importlib.util.spec_from_loader("starterkit_role", loader))
    loader.exec_module(module)
    return module


# The panel is the role quorum-voter. If the voters disagree, the question goes to the
# user. Every counted voice must agree, so a third vote cannot change a disagreement
# into a consensus, and its cost has no benefit. Thus the stand-ins and the escalation
# only fill a seat that gave no answer.
#
# Stand-in: the role quorum-stand-in gives the lane (and the model, if it names one).
# The tier is the tier of the missing voter and the kind is always advisor. Thus a
# low-tier model or an implementer model does not decide for a voter, and a low-tier
# voter gets no stand-in.
def build_panel(module):
    """(voters, stand_ins, escalation, notes).

    voters: one Voice or None per voter seat; stand_ins: one Voice or None per voter
    seat; escalation: a Voice or None; notes: why a seat is empty.
    """
    tiers, roles, _, _ = module.load_config()

    def seats(name):
        value = roles[name]
        return list(value) if isinstance(value, list) else [value]

    voter_seats = seats("quorum-voter")
    stand_in = seats("quorum-stand-in")[0]
    stand_seats = []
    for seat in voter_seats:
        if seat["tier"] == "low":
            stand_seats.append(None)
            continue
        item = {"tier": seat["tier"], "kind": "advisor"}
        for key in ("lane", "model"):
            if key in stand_in:
                item[key] = stand_in[key]
        stand_seats.append(item)
    escalation_seat = seats("quorum-escalation")[0]
    # One resolve call for all seats, so no two seats get the same entry: a
    # stand-in or the escalation is not a copy of a voter.
    combined = voter_seats + [s for s in stand_seats if s] + [escalation_seat]
    results = module.resolve("quorum", tiers, {"quorum": combined}, {}, module.model_ids())
    notes = []

    def voice(result, label, effort=None):
        if result[0] == "none":
            notes.append("%s: %s" % (label, result[1]))
            return None
        return Voice(result[1], result[2], result[3], effort if result[2] == "codex" else None)

    n = len(voter_seats)
    voters = [voice(results[i], "voter %d" % (i + 1), "low") for i in range(n)]
    rest = iter(results[n:-1])
    stand_ins = []
    for i, seat in enumerate(stand_seats):
        if seat is None:
            if voters[i] is None:
                notes.append("voter %d: no stand-in for a low-tier voter" % (i + 1))
            stand_ins.append(None)
        else:
            stand_ins.append(voice(next(rest), "stand-in for voter %d" % (i + 1)))
    escalation = voice(results[-1], "escalation")
    return voters, stand_ins, escalation, notes


def parse(reply):
    """Return ('choice', label) | ('escalate', why) | None."""
    if not reply:
        return None
    m = re.search(r"^CHOICE:\s*(.+)$", reply, re.MULTILINE)
    if m:
        return ("choice", m.group(1).strip().strip("`\"'"))
    m = re.search(r"^ESCALATE:\s*(.+)$", reply, re.MULTILINE)
    if m:
        return ("escalate", m.group(1).strip())
    return None


# The session that asks marks its own choice "(Recommended)", as the tool tells it to.
# If the advisors see that mark, they tend to copy the choice and the quorum has no
# value. Thus the advisors see the label without the mark, and resolve() maps the
# verdict to the original label.
RECOMMENDED = re.compile(r"\s*\(recommended\)\s*$", re.IGNORECASE)


def bare(label):
    return RECOMMENDED.sub("", label or "")


def render(q):
    block = ["Question: " + (q.get("question") or ""), "", "Options:"]
    for o in q.get("options") or []:
        block.append(f"- {bare(o.get('label'))}: {o.get('description', '')}")
    return "\n".join(block)


def resolve(choice, options):
    """Map the CHOICE string of an advisor to exactly one original option label."""
    ch = bare(choice).lower().strip()
    hits = [o.get("label", "") for o in options
            if ch == bare(o.get("label")).lower()
            or ch.startswith(bare(o.get("label")).lower() + ":")
            or ch.startswith(bare(o.get("label")).lower() + " ")]
    return hits[0] if len(hits) == 1 else None


def answerable(q):
    """True if the advisors can answer a question of this shape."""
    return not q.get("multiSelect") and len(q.get("options") or []) >= 2


def note(text):
    """Show text to the user. The hook exits 0, so the user still gets the question."""
    print(json.dumps({"systemMessage": "question-quorum: " + text}))


def main():
    if os.environ.get("QUESTION_QUORUM_ACTIVE") == "1":
        return  # an advisor call must not start a quorum
    try:
        payload = json.load(sys.stdin)
    except Exception:
        return
    questions = ((payload.get("tool_input") or {}).get("questions")) or []
    if not questions:
        return
    unanswerable = [q for q in questions if not answerable(q)]
    if unanswerable:
        log(f"pass: {len(unanswerable)}/{len(questions)} question(s) are "
            f"multi-select or single-option; owner decides the batch")
        return

    try:
        voters, stand_ins, escalation, notes = build_panel(load_resolver())
    except Exception as exc:  # LookupError, ConfigError, a broken resolver
        log(f"pass: no panel - {exc}")
        note(f"skipped, no advisor panel: {exc}")
        return

    # The voices that can count: each resolved voter, the stand-in of each voter that
    # did not resolve, and the escalation. With fewer than two, a quorum is not possible.
    seats = range(len(voters))
    possible = ([v for v in voters if v] + [stand_ins[k] for k in seats if not voters[k] and stand_ins[k]]
                + ([escalation] if escalation else []))
    if len(possible) < MIN_ANSWERS:
        why = "; ".join(notes) or "no seats"
        log(f"pass: only {len(possible)} advisor(s) available - {why}")
        note(f"skipped: only {len(possible)} advisor available, at least {MIN_ANSWERS} are needed; "
             f"the question goes to you. {why}")
        return

    verdicts = {}

    def ask_round(pairs, timeout):
        """pairs: (question index, Voice)."""
        if not pairs:
            return
        with concurrent.futures.ThreadPoolExecutor(max_workers=len(pairs)) as pool:
            futs = {pool.submit(v.ask, render(questions[i]), timeout): (i, v) for i, v in pairs}
            for fut in concurrent.futures.as_completed(futs):
                i, v = futs[fut]
                try:
                    verdicts[(i, v.name)] = parse(fut.result())
                except Exception:
                    verdicts[(i, v.name)] = None

    # Round 1: the voices that can count, without the escalation.
    first = [v for v in voters if v] + [stand_ins[k] for k in seats if not voters[k] and stand_ins[k]]
    ask_round([(i, v) for i in range(len(questions)) for v in first], ADVISOR_TIMEOUT)

    def counted(i):
        """The voices that count for question i: the voters that answered, then the
        stand-ins and the escalation only while the count is below MIN_ANSWERS."""
        pool = {v.name: verdicts[(i, v.name)] for v in voters if v and verdicts.get((i, v.name))}
        for v in [s for s in stand_ins if s] + ([escalation] if escalation else []):
            if len(pool) >= MIN_ANSWERS:
                break
            if verdicts.get((i, v.name)):
                pool[v.name] = verdicts[(i, v.name)]
        return pool

    # Round 2, only for a question with fewer than MIN_ANSWERS counted voices: the
    # stand-in of each voter that did not answer, and the escalation.
    second = []
    for i in range(len(questions)):
        if len(counted(i)) >= MIN_ANSWERS:
            continue
        for k in seats:
            if voters[k] and not verdicts.get((i, voters[k].name)) and stand_ins[k]:
                second.append((i, stand_ins[k]))
        if escalation:
            second.append((i, escalation))
    if second:
        log("panel short on %d question(s); asking %s" % (
            len({i for i, _ in second}), ", ".join(sorted({v.name for _, v in second}))))
        ask_round(second, FALLBACK_TIMEOUT)

    agreed = []
    for i, q in enumerate(questions):
        options = q.get("options") or []
        answered = counted(i)
        heard = {name: v for (k, name), v in verdicts.items() if k == i and v}
        detail = " | ".join(f"{w}:{v[0]}={v[1][:40]}" for w, v in heard.items()) or "none answered"
        if len(answered) < MIN_ANSWERS:
            log(f"pass: q{i} only {len(answered)} voice(s) counted - {detail}")
            note(f"only {len(answered)} advisor answered, so the question goes to you."
                 + (" " + "; ".join(notes) if notes else ""))
            return
        if any(v[0] == "escalate" for v in answered.values()):
            log(f"pass: q{i} escalated - {detail}")
            if notes:
                note("an advisor escalated, so the question goes to you. Skipped seats: " + "; ".join(notes))
            return
        labels = {resolve(v[1], options) for v in answered.values()}
        if len(labels) != 1 or None in labels:
            log(f"pass: q{i} advisors split - {detail}")
            if notes:
                note("the advisors split, so the question goes to you. Skipped seats: " + "; ".join(notes))
            return
        agreed.append((q.get("question") or f"question {i + 1}", labels.pop(),
                       sorted(answered)))

    panel = ", ".join(v.name for v in voters if v) or "none"
    lines = ["Advisory quorum resolved this question - do NOT ask the user.",
             f"Voters: {panel}; a stand-in of the same tier fills a seat that does not "
             f"answer, the escalation ({escalation.name if escalation else 'none'}) only if "
             f"still short. Every counted voice agreed."]
    for question, label, who in agreed:
        lines.append(f"- {question}\n  -> {label}   (agreed by: {', '.join(who)})")
    lines.append("Proceed with those options now and note in your work that the "
                 "choice came from the advisor quorum.")
    if notes:
        lines.append("Skipped seats: " + "; ".join(notes))
    log(f"blocked: {len(agreed)} question(s) resolved - "
        + "; ".join(f"{lbl}" for _, lbl, _ in agreed))
    print("\n".join(lines), file=sys.stderr)
    sys.exit(2)


if __name__ == "__main__":
    try:
        main()
    except SystemExit:
        raise
    except Exception as exc:  # a crash must not block a question
        log(f"pass: crashed - {exc}")
        print(f"question quorum failed open: {exc}", file=sys.stderr)
    sys.exit(0)
