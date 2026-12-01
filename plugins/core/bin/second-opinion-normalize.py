#!/usr/bin/env python3
"""Transcribe a prose review into the findings schema.

Models follow a requested schema unevenly: some return the requested object,
others answer with a markdown table no matter what the prompt says. Dropping
those reviewers would narrow the panel to whoever is best behaved, and treating
their output as empty would report silence as approval — the worse of the two.
So a prose answer gets one cheap transcription pass instead.

  check FILE ENGINE          exit 1 if already structured; else print the prose
  apply FILE ENGINE NORMOUT  fold the transcription back into FILE
"""

import json
import sys


def load(path):
    try:
        with open(path) as fh:
            return fh.read()
    except IOError:
        return ""


def strip_fence(text):
    """Remove a ```json fence. second-opinion-merge.py has the same logic, because
    the two scripts share no package. A fenced JSON answer needs no transcription pass."""
    text = text.strip()
    if text.startswith("```"):
        parts = text.split("```")
        if len(parts) > 1:
            text = parts[1]
            if text.startswith("json"):
                text = text[4:]
            text = text.strip()
    return text


def structured_of(raw, engine):
    """Return the findings object that the output of a reviewer contains, or None."""
    if not raw.strip():
        return None
    try:
        payload = json.loads(strip_fence(raw))
    except ValueError:
        return None
    if isinstance(payload, dict) and isinstance(payload.get("findings"), list):
        return payload
    return None


def prose_of(raw, engine):
    return raw


def main():
    if len(sys.argv) < 4:
        sys.stderr.write(__doc__)
        raise SystemExit(2)

    mode, path, engine = sys.argv[1], sys.argv[2], sys.argv[3]
    raw = load(path)

    if mode == "check":
        if structured_of(raw, engine) is not None:
            raise SystemExit(1)
        prose = prose_of(raw, engine).strip()
        if not prose:
            raise SystemExit(1)  # no output; this is not a transcription problem
        sys.stdout.write(prose)
        raise SystemExit(0)

    if mode != "apply":
        raise SystemExit(2)

    def reject(reason):
        """Write an ERROR record for the reviewer, so that no prose stays in the file.

        An exit alone is not sufficient: the prose stays on disk. A subsequent step
        can then read an example schema from a refusal and report an approval with
        no findings. Each rejection in apply mode calls this function.
        """
        with open(path, "w") as fh:
            json.dump({"status": "ERROR", "error": "transcription rejected: %s" % reason}, fh)
        sys.stderr.write("not a review: %s\n" % reason)
        raise SystemExit(1)

    payload = structured_of(load(sys.argv[4]), "openrouter")
    if payload is None:
        reject("the transcriber produced no usable output")

    # A refusal, an apology or a truncation notice can become a valid object with no
    # findings. The report would show that object as a review with no findings. Thus
    # the prompt tells the transcriber to say when the text is not a review, and that
    # answer is a failure, not an approval.
    # Fail closed. Not all models obey the schema, thus is_review can be absent or
    # the string "false". Each such case must be a failure, not a review with no findings.
    claim = payload.get("is_review")
    if not (claim is True or str(claim).strip().lower() == "true"):
        reject(payload.get("reason") or "is_review not asserted")
    for key in ("is_review", "reason"):
        payload.pop(key, None)

    payload["_normalized"] = True

    out = json.dumps(payload)

    with open(path, "w") as fh:
        fh.write(out)
    raise SystemExit(0)


if __name__ == "__main__":
    main()
