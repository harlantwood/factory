#!/usr/bin/env python3
"""Factory scorecard: how is the factory doing, per product repo?

    scripts/scorecard.py [--days 30] [--repo owner/name ...]

Reads factory PRs (label `ai-generated`) with `gh` and prints a markdown
table. Throughput and stability side by side, because AI raises both (DORA
2025). Standard library + the gh CLI only.

Metrics per repo:
  opened, merged, closed unmerged, open now
  merge rate               merged / (merged + closed unmerged)
  rework rate              merged PRs with commits by non-factory authors
  review rounds            mean CHANGES_REQUESTED reviews per merged PR
  median hours to merge
  reverts                  merged PRs later reverted (a "Revert" PR names them)
"""

from __future__ import annotations

import argparse
import json
import os
import statistics
import subprocess
import sys
from datetime import datetime, timedelta, timezone

FACTORY_AUTHORS = {"factory", "claude", "github-actions"}  # substrings of bot logins


def gh(*args: str) -> object:
    out = subprocess.run(["gh", *args], capture_output=True, text=True)
    if out.returncode != 0:
        print(out.stderr.strip(), file=sys.stderr)
        return []
    return json.loads(out.stdout or "[]")


def is_factory(login: str) -> bool:
    login = (login or "").lower()
    return login.endswith("[bot]") or any(s in login for s in FACTORY_AUTHORS)


def parse(ts: str | None) -> datetime | None:
    return datetime.fromisoformat(ts.replace("Z", "+00:00")) if ts else None


def repo_row(repo: str, since: datetime) -> dict:
    prs = gh("pr", "list", "-R", repo, "--label", "ai-generated", "--state", "all",
             "--limit", "200", "--json",
             "number,state,createdAt,mergedAt,closedAt,reviews,title")
    prs = [p for p in prs if parse(p["createdAt"]) >= since]
    merged = [p for p in prs if p["mergedAt"]]
    closed = [p for p in prs if p["state"] == "CLOSED" and not p["mergedAt"]]
    open_ = [p for p in prs if p["state"] == "OPEN"]

    def human_commits(n: int) -> bool:
        d = gh("pr", "view", str(n), "-R", repo, "--json", "commits")
        commits = d.get("commits", []) if isinstance(d, dict) else []
        return any(not is_factory(a.get("login", ""))
                   for c in commits for a in c.get("authors", []))

    rework = sum(1 for p in merged if human_commits(p["number"]))
    rounds = [sum(1 for r in p.get("reviews", []) if r.get("state") == "CHANGES_REQUESTED")
              for p in merged]
    hours = [(parse(p["mergedAt"]) - parse(p["createdAt"])).total_seconds() / 3600 for p in merged]

    reverts = gh("pr", "list", "-R", repo, "--state", "merged", "--search", "Revert in:title",
                 "--limit", "100", "--json", "title,body")
    nums = {f"#{p['number']}" for p in merged}
    reverted = sum(1 for r in reverts if any(n in (r.get("title", "") + r.get("body", "")) for n in nums))

    decided = len(merged) + len(closed)
    return {
        "repo": repo,
        "opened": len(prs),
        "merged": len(merged),
        "closed": len(closed),
        "open": len(open_),
        "merge_rate": (len(merged) / decided) if decided else None,
        "rework_rate": (rework / len(merged)) if merged else None,
        "review_rounds": statistics.mean(rounds) if rounds else None,
        "hours_to_merge": statistics.median(hours) if hours else None,
        "reverts": reverted,
    }


def pct(v: float | None) -> str:
    return "n/a" if v is None else f"{v:.0%}"


def num(v: float | None) -> str:
    return "n/a" if v is None else f"{v:.1f}"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--days", type=int, default=30)
    ap.add_argument("--repo", action="append",
                    help="product repo to score (repeatable; default: $FACTORY_REPOS, space- or comma-separated)")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    since = datetime.now(timezone.utc) - timedelta(days=a.days)
    repos = a.repo or os.environ.get("FACTORY_REPOS", "").replace(",", " ").split()
    if not repos:
        ap.error("no repos: pass --repo or set FACTORY_REPOS")
    rows = [repo_row(r, since) for r in repos]
    if a.json:
        print(json.dumps(rows, indent=2))
        return
    print(f"## Factory scorecard: last {a.days} days\n")
    print("| repo | opened | merged | closed | open | merge rate | rework | review rounds | h to merge | reverts |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for r in rows:
        print(f"| {r['repo']} | {r['opened']} | {r['merged']} | {r['closed']} | {r['open']} | "
              f"{pct(r['merge_rate'])} | {pct(r['rework_rate'])} | {num(r['review_rounds'])} | "
              f"{num(r['hours_to_merge'])} | {r['reverts']} |")
    print("\nCost per merged PR and the visible-pass / hidden-fail count come from "
          "run artifacts (`factory-run.json`) and the holdout job; see docs/autonomy.md.")


if __name__ == "__main__":
    main()
