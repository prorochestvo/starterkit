"""Build a project status brief (HTML) from brief.json.

Usage: python3 build_brief.py <dir-with-brief.json> <out.html>

Sections, in order: environments, InProgress, InBlock, TODO, Done, Backlog. Every list
is one table with the same columns: date, id, priority, description, days. The column
names and the fixed texts come from "labels" in brief.json (English by default).

The date is yy.mm.dd: when the item entered its state (TODO: planned start, Done: merge,
Backlog: entry date). The description is the bold title, the details on the next line,
then the stage label, the responsible and, for Done, the branch. The days are an
estimate for open items and the time from PR open to merge for Done; 0.5d = 12 hours.

Order: InProgress, InBlock and Backlog most critical first (H, M, L), then by date;
TODO by start date; Done newest first. Done = merged PRs of the last 24 hours, or the
last 10 when fewer merged. Backlog = the curated top of brief.json plus every entry
added in the last 24 hours, read from origin/<backlog branch>.

The page style is assets/style.html of this skill.
"""
import datetime as dt
import html
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC, OUT = sys.argv[1], sys.argv[2]
with open(os.path.join(SRC, "brief.json"), encoding="utf-8") as f:
    B = json.load(f)
PROJECTS = os.path.expanduser(B.get("projects_dir", "~"))
OFFSET = B.get("utc_offset", 0)
TZ = dt.timezone(dt.timedelta(hours=OFFSET))
NOW = dt.datetime.now(dt.timezone.utc)
DAY = dt.timedelta(hours=24)
PRIO = {"H": 0, "M": 1, "L": 2}
L = {"date": "Date", "id": "#", "prio": "Prio", "desc": "Description", "days": "Days",
     "empty": "Empty.", "new": "New entry.", "gh_failed": "Not read, gh pr list failed twice: {repos}."}
L.update(B.get("labels", {}))

EXTRA_CSS = """<style>
table.std{table-layout:fixed;width:100%}
table.std col.c-date{width:5.6rem} table.std col.c-id{width:7.5rem}
table.std col.c-prio{width:3.4rem} table.std col.c-days{width:4.2rem}
table.std td.desc .t{display:block}
table.std td.desc .d{display:block;margin-top:3px}
table.std td.desc .br{display:flex;flex-wrap:wrap;gap:6px;align-items:center;margin-top:8px;font-family:var(--f-mono);font-size:.78rem;color:var(--muted)}
table.std td.n{white-space:nowrap}
.who{font-family:var(--f-mono);font-size:.68rem;padding:1px 6px;border-radius:4px;background:var(--accent-soft);color:var(--accent)}
@media (max-width:640px){table.std col.c-id{width:5.2rem} table.std col.c-days{width:3.4rem}}
</style>"""


def run(*args):
    return subprocess.run(list(args), capture_output=True, text=True, encoding="utf-8")


def yymmdd(d):
    return f"{d.astimezone(TZ):%y.%m.%d}"


def date_key(s):
    m = re.match(r"(\d{2})\.(\d{2})\.(\d{2})", s or "")
    return (int(m.group(1)), int(m.group(2)), int(m.group(3))) if m else (99, 99, 99)


def days(delta):
    d = delta.total_seconds() / 86400
    return f"{d:.1f}d".replace(".0d", "d") if d >= 0.1 else "<0.1d"


def row(item):
    meta = ""
    if item.get("label"):
        meta += f'<span class="lbl">{item["label"]}</span>'
    if item.get("who"):
        meta += f'<span class="who">{html.escape(item["who"])}</span>'
    desc = f'<span class="t">{item["title"]}</span>'
    if item.get("details"):
        desc += f'<span class="d">{item["details"]}</span>'
    if meta or item.get("branch"):
        branch = f'<span class="br-name">{html.escape(item["branch"])}</span>' if item.get("branch") else ""
        desc += f'<span class="br">{meta}{branch}</span>'
    prio = f'<span class="tag {item["prio"]}">{item["prio"]}</span>' if item.get("prio") in PRIO else ""
    return (f'<tr><td class="n">{item["date"]}</td><td class="n">{html.escape(item["id"])}</td><td>{prio}</td>'
            f'<td class="desc">{desc}</td><td class="n">{html.escape(item.get("days") or "—")}</td></tr>')


def note(text):
    return f'<tr><td colspan="5" class="d">{html.escape(text)}</td></tr>'


def table(title, items, notes=()):
    body = "\n".join([note(n) for n in notes] + [row(i) for i in items]) or note(L["empty"])
    head = "".join(f"<th>{html.escape(L[k])}</th>" for k in ("date", "id", "prio", "desc", "days"))
    return (f'<section>\n  <h2>{title}</h2>\n  <div class="tablebox"><table class="tasks std">\n'
            '    <colgroup><col class="c-date"><col class="c-id"><col class="c-prio"><col><col class="c-days"></colgroup>\n'
            f'    <thead><tr>{head}</tr></thead>\n'
            f'    <tbody>\n{body}\n    </tbody>\n  </table></div>\n</section>\n')


def by_prio(items):
    return sorted(items, key=lambda i: (PRIO.get(i.get("prio"), 9), date_key(i["date"])))


def first_sentence(body):
    for line in (body or "").splitlines():
        line = line.strip()
        if line and not line.startswith(("#", "-", "|", "<!--")):
            return html.escape(line[:220] + ("…" if len(line) > 220 else ""))
    return ""


def merged_prs(repo):
    """The merged PRs of a repository, or None when gh fails twice."""
    cmd = ["gh", "pr", "list", "-R", f'{B["github_org"]}/{os.path.basename(repo)}', "--state", "merged",
           "--limit", "50", "--json", "number,title,body,createdAt,mergedAt,baseRefName,headRefName"]
    for _ in range(2):
        try:
            out = run(*cmd)
        except OSError:
            return None
        if out.returncode == 0:
            return json.loads(out.stdout)
    return None


def done():
    items, failed = [], []
    for label, repo in B["repos"].items():
        prs = merged_prs(repo)
        if prs is None:
            failed.append(label)
            continue
        for pr in prs:
            merged = dt.datetime.fromisoformat(pr["mergedAt"].replace("Z", "+00:00"))
            created = dt.datetime.fromisoformat(pr["createdAt"].replace("Z", "+00:00"))
            items.append({"at": merged, "date": yymmdd(merged), "id": f'{label} #{pr["number"]}',
                          "title": html.escape(pr["title"]), "details": first_sentence(pr.get("body")),
                          "branch": f'{pr["headRefName"]} → {pr["baseRefName"]}', "days": days(merged - created)})
    items.sort(key=lambda x: x["at"], reverse=True)
    recent = [i for i in items if NOW - i["at"] <= DAY]
    notes = [L["gh_failed"].format(repos=", ".join(failed))] if failed else []
    return (recent if len(recent) >= 10 else items[:10]), notes


def backlog_branch(root):
    """brief.json backlog_branch, else the first integration branch, else the default branch, else None."""
    if B.get("backlog_branch"):
        return B["backlog_branch"]
    role = os.path.join(HERE, "..", "..", "..", "bin", "starterkit-role")
    for key in ("integration", "default"):
        out = run(sys.executable, role, "--branches", key, "--repo", root)
        if out.returncode == 0 and out.stdout.split():
            return out.stdout.split()[0]
    return None


NAME = re.compile(r"^(?:\d{6}\.\d{4}-)?(\d{6})\.([HML])\.(\d{4})\.")


def backlog_entries():
    found = {}
    for label, repo in B["repos"].items():
        root = os.path.join(PROJECTS, repo)
        if not os.path.isdir(root):
            continue
        branch = backlog_branch(root)
        if branch is None:
            continue
        ref = "origin/" + branch
        run("git", "-C", root, "fetch", "-q", "origin")
        names = run("git", "-C", root, "ls-tree", "--name-only", ref, ".agents/plans/backlog/").stdout.split()
        for path in names:
            m = NAME.match(os.path.basename(path))
            if not m:
                continue
            body = run("git", "-C", root, "show", f"{ref}:{path}").stdout
            title = next((ln[2:].strip() for ln in body.splitlines() if ln.startswith("# ")), os.path.basename(path))
            d = m.group(1)
            found[(label, m.group(3))] = {"date": f"{d[:2]}.{d[2:4]}.{d[4:]}", "prio": m.group(2), "title": title,
                                          "at": dt.datetime(2000 + int(d[:2]), int(d[2:4]), int(d[4:]), tzinfo=dt.timezone.utc)}
    return found


def backlog():
    entries = backlog_entries()
    rows = {}
    for t in B["backlog_top"]:
        e = entries.get((t["repo"], t["ref"]))
        if e is None:
            continue  # taken into a plan or closed
        rows[(t["repo"], t["ref"])] = {"date": e["date"], "id": f'{t["repo"]} {t["ref"]}', "prio": e["prio"],
                                       "title": html.escape(t.get("text") or e["title"]), "details": html.escape(t["why"]),
                                       "days": t.get("days", "")}
    for key, e in entries.items():
        if NOW - e["at"] <= DAY and key not in rows:
            rows[key] = {"date": e["date"], "id": f"{key[0]} {key[1]}", "prio": e["prio"],
                         "title": html.escape(e["title"]), "details": html.escape(L["new"]), "days": ""}
    return sorted(rows.values(), key=lambda r: (PRIO[r["prio"]], tuple(-x for x in date_key(r["date"]))))


with open(os.path.join(HERE, "..", "assets", "style.html"), encoding="utf-8") as f:
    style = f.read()
with open(os.path.join(SRC, B["envs_html"]), encoding="utf-8") as f:
    envs = f.read()
now = NOW.astimezone(TZ)
done_items, done_notes = done()
parts = [
    f'<meta charset="utf-8">\n<title>{html.escape(B["title"])}</title>\n{style}\n{EXTRA_CSS}\n<div class="wrap">\n',
    f'<header style="display:flex;flex-direction:column;gap:10px">\n  <p class="eyebrow">{B["project"]} · {now:%y.%m.%d %H:%M} (GMT{OFFSET:+g})</p>\n'
    f'  <h1>{B["heading"]}</h1>\n  <p class="lede">{B["lede"]}</p>\n</header>\n',
    envs + "\n",
    table("InProgress", by_prio(B["inprogress"])),
    table("InBlock", by_prio(B["inblock"])),
    table("TODO", sorted(B["todo"], key=lambda i: (date_key(i["date"]), PRIO.get(i.get("prio"), 9)))),
    table("Done", done_items, done_notes),
    table("Backlog", backlog()),
    "</div>\n",
]
with open(OUT, "w", encoding="utf-8") as f:
    f.write("".join(parts))
