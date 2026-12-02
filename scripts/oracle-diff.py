#!/usr/bin/env python3
"""oracle-diff: fail a PR that weakens the oracle.

Usage: oracle-diff.py <base-ref> [<head-ref>=HEAD] [--allow-frozen]

Run from the product repo's checkout. Compares base...head and fails (exit 1)
when the diff
  - changes a frozen path (vectors, snapshots, CI, agent config, build.rs, …)
    unless --allow-frozen is given (the workflow passes it when a human has
    applied the `spec-change` label),
  - removes assertions or tests from a test file, or
  - adds #[ignore] / #[should_panic] / skips / fewer proptest cases,
  - adds test-only shortcuts to non-test code (`cfg(test)` in src/ of a file
    that had none, or reads of FACTORY_*/CI env vars).

It uses the same rules as the factory's guard hook, but over the whole diff
and from a factory commit the PR cannot modify. Emits GitHub annotations.
"""

from __future__ import annotations

import importlib.util
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location(
    "guard", HERE.parent / "plugins" / "factory-core" / "hooks" / "guard.py")
guard = importlib.util.module_from_spec(spec)
spec.loader.exec_module(guard)  # type: ignore[union-attr]


def git(*args: str) -> str:
    return subprocess.run(["git", *args], capture_output=True, text=True, check=True).stdout


def show(ref: str, path: str) -> str:
    r = subprocess.run(["git", "show", f"{ref}:{path}"], capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else ""


def annotate(path: str, msg: str) -> None:
    print(f"::error file={path}::{msg}")


def main(argv: list[str]) -> int:
    allow_frozen = "--allow-frozen" in argv
    args = [a for a in argv if not a.startswith("--")]
    if not args:
        print(__doc__, file=sys.stderr)
        return 2
    base, head = args[0], (args[1] if len(args) > 1 else "HEAD")
    root = Path(git("rev-parse", "--show-toplevel").strip())
    frozen = guard.FROZEN + guard.extra_frozen(root)
    merge_base = git("merge-base", base, head).strip()

    problems = 0
    for line in git("diff", "--name-status", "-M", merge_base, head).splitlines():
        parts = line.split("\t")
        status, paths = parts[0], parts[1:]
        old_path, new_path = paths[0], paths[-1]
        for p in {old_path, new_path}:
            if guard.matches(p, frozen) and not allow_frozen:
                annotate(p, "frozen path changed (oracle or agent config). A human must "
                            "apply the `spec-change` label after reviewing it.")
                problems += 1
        before = show(merge_base, old_path)
        after = "" if status.startswith("D") else show(head, new_path)

        if guard.matches(old_path, guard.TESTS) or guard.matches(new_path, guard.TESTS):
            lost = guard.strength(before) - guard.strength(after)
            weak = guard.weakeners(after) - guard.weakeners(before)
            if lost > 0:
                annotate(new_path, f"{lost} assertion(s)/test(s) removed. Tests are append-only.")
                problems += 1
            if weak > 0:
                annotate(new_path, "adds #[ignore]/#[should_panic]/skip or fewer proptest cases.")
                problems += 1
        elif new_path.endswith(".rs") and "/src/" in f"/{new_path}":
            shortcut = re.compile(r"cfg\s*\(\s*test\s*\)|env::var\(\s*\"(FACTORY_|CI\b|GITHUB_ACTIONS)")
            if len(shortcut.findall(after)) > len(shortcut.findall(before)):
                annotate(new_path, "adds cfg(test) or a CI/FACTORY env check in non-test code; "
                                   "make sure it is not a test-only shortcut.")
                problems += 1

    if problems:
        print(f"oracle-diff: {problems} problem(s). Fix the code, not the oracle.", file=sys.stderr)
        return 1
    print("oracle-diff: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
