#!/usr/bin/env python3
"""Merge independent reviewer verdicts into one ranked report.

This script reads a manifest that second-opinion.sh writes. It gets the structured
findings from the output of each reviewer. It clusters the findings that describe
one defect, and it ranks the result. The report shows agreement between reviewers:
a defect that two independent models report is much more probably real than a defect
that one model reports.

Usage: second-opinion-merge.py MANIFEST.json OUT.json
"""

import json
import re
import sys
import textwrap

SEVERITY_ORDER = {"P0": 0, "P1": 1, "P2": 2, "P3": 3}
LINE_WINDOW = 8  # the maximum line distance between two reports of one defect

# Below this word overlap, two findings stay separate defects. The value is high on
# purpose. An incorrect merge hides a real defect in the "also" line of a different
# defect. A missed merge only adds a duplicate entry. If findings for one defect
# stay in the single-reviewer section, decrease the value toward 0.25.
SIMILARITY_FLOOR = 0.32
WRAP = 96

STOPWORDS = set("""the and are its this that with for from not can will would should when
then than into out over under between within without which where what because but only
also more most other some such very already still just they them their there here have has
had been being does did doing use used using call called calls line code file function
method value values case cases return returns result results error errors issue issues
problem problems change changes new old same different possible potential may might could
""".split())


def die(msg):
    sys.stderr.write("second-opinion-merge: %s\n" % msg)
    raise SystemExit(1)


def extract(entry):
    """Return (verdict, summary, findings, error) for one reviewer."""
    try:
        with open(entry["file"]) as fh:
            raw = fh.read().strip()
    except IOError as exc:
        return None, None, [], "no output (%s)" % exc

    if not raw:
        return None, None, [], "empty output"

    payload = coerce_json(raw)
    if isinstance(payload, dict) and payload.get("status") == "ERROR":
        return None, None, [], payload.get("error") or "engine failure"

    # Do not report a reviewer with unparsed output as a reviewer with no findings:
    # no answer is not an approval.
    if not isinstance(payload, dict):
        return None, None, [], "output was prose, not structured findings"
    if not isinstance(payload.get("findings"), list):
        return None, None, [], "output had no findings list"

    entry["normalized"] = bool(payload.get("_normalized"))
    return payload.get("verdict"), payload.get("summary"), payload["findings"], None


def coerce_json(text):
    """Parse an answer that is fully JSON, with or without a fence.

    On purpose, this function does not search for JSON in prose. Such a search cannot
    identify if the JSON is a report or an example that a reviewer quotes in a refusal.
    An incorrect selection changes a refusal into a review with no findings. The transcriber
    handles prose: it reads the full text and can say that the text is not a review.
    """
    if not text:
        return None
    text = text.strip()
    if text.startswith("```"):
        text = text.split("```")[1]
        if text.startswith("json"):
            text = text[4:]
        text = text.strip()
    try:
        return json.loads(text)
    except ValueError:
        return None


def describe(f):
    """Return the distinctive words of a finding, to compare two findings."""
    text = ((f.get("title") or "") + " " + (f.get("failure") or "")).lower()
    words = re.findall(r"[a-z_][a-z0-9_]{2,}", text)
    return set(w for w in words if w not in STOPWORDS)


def overlap(a, b):
    """Return the overlap coefficient. It tolerates one reviewer that uses many more words."""
    ta, tb = describe(a), describe(b)
    if not ta or not tb:
        return 0.0
    return len(ta & tb) / float(min(len(ta), len(tb)))


def cluster(findings):
    """Group findings that describe one defect.

    A check of the line distance alone merges too much: one function can have
    unrelated findings that are a few lines apart. Thus a group needs the same file,
    a small line distance and overlapping words. A group has a maximum of one finding
    for each reviewer: two findings from one reviewer are two defects.
    """
    groups = []
    for f in findings:
        path = (f.get("file") or "?").strip().lstrip("./")
        try:
            line = int(f.get("line") or 0)
        except (TypeError, ValueError):
            line = 0

        best, best_score = None, 0.0
        for g in groups:
            if g["file"] != path:
                continue
            if any(i["_reviewer"] == f["_reviewer"] for i in g["items"]):
                continue
            near = line == 0 or g["line"] == 0 or abs(g["line"] - line) <= LINE_WINDOW
            if not near:
                continue
            score = max(overlap(f, i) for i in g["items"])
            if score >= SIMILARITY_FLOOR and score > best_score:
                best, best_score = g, score

        if best is not None:
            best["items"].append(f)
            if best["line"] == 0:
                best["line"] = line
        else:
            groups.append({"file": path, "line": line, "items": [f]})
    return groups


def sev(value):
    """Return the severity rank. Case is ignored: the answer "p0" must not rank as P3."""
    return SEVERITY_ORDER.get(str(value or "").strip().upper(), 3)


def worst(items):
    return min((sev(i.get("severity")) for i in items))


def reviewers_of(group):
    seen, out = set(), []
    for i in group["items"]:
        r = i["_reviewer"]
        if r not in seen:
            seen.add(r)
            out.append(r)
    return out


def block(label, text, indent="      "):
    if not text:
        return
    body = textwrap.fill(str(text).strip(), width=WRAP,
                         initial_indent=indent + label + ": ",
                         subsequent_indent=indent + " " * (len(label) + 2))
    print(body)


def main():
    if len(sys.argv) != 3:
        die("usage: second-opinion-merge.py MANIFEST.json OUT.json")

    with open(sys.argv[1]) as fh:
        manifest = json.load(fh)

    all_findings, reviewer_rows = [], []
    for entry in manifest:
        verdict, summary, findings, error = extract(entry)
        for f in findings:
            if isinstance(f, dict):
                f["_reviewer"] = entry["reviewer"]
                all_findings.append(f)
        severities = [f.get("severity") for f in findings if isinstance(f, dict)]
        reviewer_rows.append({
            "reviewer": entry["reviewer"],
            "engine": entry.get("engine"),
            "verdict": verdict,
            "summary": summary,
            "count": len(findings),
            "worst": min([sev(s) for s in severities]) if severities else None,
            "normalized": entry.get("normalized", False),
            "duration": entry.get("duration"),
            "tokens": entry.get("usage"),
            "error": error,
        })

    groups = cluster(all_findings)
    groups.sort(key=lambda g: (worst(g["items"]), -len(reviewers_of(g)), g["file"], g["line"]))
    agreed = [g for g in groups if len(reviewers_of(g)) > 1]
    solo = [g for g in groups if len(reviewers_of(g)) == 1]

    live = [r for r in reviewer_rows if not r["error"]]
    print("SECOND OPINION — %d/%d reviewers answered, %d findings, %d agreed"
          % (len(live), len(reviewer_rows), len(groups), len(agreed)))
    print("")
    print("  %-26s %-18s %8s %8s %9s" % ("reviewer", "verdict", "findings", "seconds", "tokens"))
    for r in reviewer_rows:
        if r["error"]:
            print("  %-26s %s" % (r["reviewer"], "FAILED: " + r["error"]))
            continue
        print("  %-26s %-18s %8d %8s %9s%s" % (
            r["reviewer"], r["verdict"] or "-", r["count"],
            ("%.1f" % r["duration"]) if r["duration"] else "-",
            r["tokens"] if r["tokens"] else "-",
            "  transcribed" if r.get("normalized") else ""))
    # A reviewer that approves and also reports a P0 or P1 contradicts itself.
    # Its verdict gets no weight, but its findings stay because they can be real.
    for r in reviewer_rows:
        if r["verdict"] == "approve" and r["worst"] is not None and r["worst"] <= 1:
            print("  ! %s approved while reporting a %s — treat its verdict as unreliable."
                  % (r["reviewer"], ["P0", "P1"][r["worst"]]))

    print("")
    for r in reviewer_rows:
        if r["summary"]:
            block(r["reviewer"], r["summary"], indent="  ")

    def render(section, title):
        if not section:
            return
        print("")
        print(title)
        for g in section:
            items = sorted(g["items"], key=lambda i: sev(i.get("severity")))
            lead = items[0]
            names = reviewers_of(g)
            unverified = all(i.get("confidence") == "unverified" for i in items)
            loc = "%s:%d" % (g["file"], g["line"]) if g["line"] else g["file"]
            print("")
            print("  %-3s %s  %s%s" % (str(lead.get("severity") or "?").upper(), loc, lead.get("title", ""),
                                       "  [unverified]" if unverified else ""))
            print("      seen by: %s" % ", ".join(names))
            block("failure", lead.get("failure"))
            block("fix", lead.get("fix"))
            if lead.get("evidence_needed"):
                block("to settle", lead.get("evidence_needed"))
            for extra in items[1:]:
                if extra.get("title") and extra["title"].lower() != (lead.get("title") or "").lower():
                    block("also (%s)" % extra["_reviewer"], extra["title"])

    render(agreed, "AGREED — flagged independently by more than one reviewer")
    render(solo, "SINGLE REVIEWER — weigh these yourself")

    if not groups:
        print("")
        if live:
            print("  No findings. Every reviewer that answered came back clean.")
        else:
            # An empty report with no reviewer answer is not an approval. The text
            # must make that clear.
            print("  NOTHING WAS REVIEWED. Every reviewer failed — see the errors above.")
            print("  This is not an approval; the change is exactly as unreviewed as before.")

    with open(sys.argv[2], "w") as fh:
        json.dump({"reviewers": reviewer_rows, "groups": groups}, fh, indent=2)
    print("")
    print("  merged JSON: %s" % sys.argv[2])

    # If no reviewer answered, exit with a non-zero status. A caller that reads only
    # the exit code then does not accept an unreviewed change as reviewed.
    if not live:
        raise SystemExit(3)


if __name__ == "__main__":
    main()
