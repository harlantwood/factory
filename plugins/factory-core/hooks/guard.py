#!/usr/bin/env python3
"""Factory guard hooks: keep the agent away from its own judges.

One entry point, several modes (the first argument):

  protect-oracle   PreToolUse on Edit|Write|NotebookEdit
  bash             PreToolUse on Bash
  dep-change       PostToolUse on Edit|Write|Bash
  stop-gate        Stop

Hooks are a speed bump, not a wall: the real gates are CODEOWNERS, branch
rules, the sandbox and CI's oracle-diff job. These hooks stop honest mistakes
and the cheap hacks early, and tell the agent why.

Policy, per path class (paths relative to the repo root):

  frozen  never edited by the agent: vectors, snapshots, golden files, CI,
          agent config, evals, build scripts, supply-chain policy.
  tests   append-only: new test files are fine; edits may not remove
          assertions or tests, nor add #[ignore] / #[should_panic].

A product repo can add frozen globs, one per line, in .factory/frozen-paths.
Standard library only, so it runs anywhere python3 does.
"""

from __future__ import annotations

import fnmatch
import json
import os
import re
import shlex
import subprocess
import sys
from pathlib import Path

FROZEN = [
    ".github/**",
    ".claude/**",
    "CLAUDE.md",
    "AGENTS.md",
    "**/CLAUDE.md",
    "**/AGENTS.md",
    "CODEOWNERS",
    "**/CODEOWNERS",
    ".factory/**",
    "evals/**",
    "**/evals/**",
    "**/tests/vectors/**",
    "**/test-vectors/**",
    "**/testdata/golden/**",
    "**/golden/**",
    "**/*.golden",
    "**/*.snap",
    "**/snapshots/**",
    "**/*.proptest-regressions",
    "**/build.rs",
    "build.rs",
    ".cargo/**",
    "**/.cargo/**",
    "deny.toml",
    "rust-toolchain",
    "rust-toolchain.toml",
    "**/SHA256SUMS",
    ".config/nextest.toml",
    ".cargo/mutants.toml",
]

TESTS = [
    "tests/**",
    "**/tests/**",
    "**/*_test.rs",
    "**/test_*.rs",
    "**/*.test.*",
    "**/*.spec.*",
]

# Things whose disappearance from a test file means the oracle got weaker.
STRENGTH = [
    re.compile(r"\bassert\w*(?:!|\s*\()"),  # assert!, assert_eq!, assert(...)
    re.compile(r"#\[\s*(tokio::)?test\b"),
    re.compile(r"\bproptest!\s*\{"),
    re.compile(r"\.(success|failure|code|stdout|stderr)\s*\("),  # assert_cmd
    re.compile(r"\bexpect\s*\("),
    re.compile(r"\b(it|test)\s*\("),  # JS
]
# Things whose appearance in a test file weakens it.
WEAKENERS = [
    re.compile(r"#\[\s*ignore\b"),
    re.compile(r"#\[\s*should_panic\b"),
    re.compile(r"#\[\s*mutants::skip\b"),
    re.compile(r"\b(it|test|describe)\.skip\s*\("),
    re.compile(r"\bProptestConfig::with_cases\s*\(\s*[0-9]\s*\)"),
]


# ---------------------------------------------------------------- helpers

def repo_root(cwd: str) -> Path:
    try:
        out = subprocess.run(
            ["git", "rev-parse", "--show-toplevel"],
            cwd=cwd or None, capture_output=True, text=True, timeout=5,
        )
        if out.returncode == 0 and out.stdout.strip():
            return Path(out.stdout.strip())
    except (OSError, subprocess.SubprocessError):
        pass
    return Path(cwd or ".").resolve()


def rel(path: str, root: Path, cwd: str) -> str | None:
    p = Path(path)
    if not p.is_absolute():
        p = Path(cwd or ".") / p
    try:
        return p.resolve().relative_to(root.resolve()).as_posix()
    except ValueError:
        return None  # outside the repo: not ours to guard


def extra_frozen(root: Path) -> list[str]:
    f = root / ".factory" / "frozen-paths"
    if not f.exists():
        return []
    return [ln.strip() for ln in f.read_text().splitlines()
            if ln.strip() and not ln.lstrip().startswith("#")]


def matches(relpath: str, globs: list[str]) -> bool:
    # A directory matches if anything inside it would (so `rm -rf evals` counts).
    if not relpath.endswith("/") and _match(relpath + "/x", globs):
        return True
    return _match(relpath, globs)


def _match(relpath: str, globs: list[str]) -> bool:
    for g in globs:
        if fnmatch.fnmatchcase(relpath, g):
            return True
        if g.startswith("**/") and fnmatch.fnmatchcase(relpath, g[3:]):
            return True
    return False


def strength(text: str) -> int:
    return sum(len(r.findall(text)) for r in STRENGTH)


def weakeners(text: str) -> int:
    return sum(len(r.findall(text)) for r in WEAKENERS)


def deny(reason: str, event: str = "PreToolUse") -> None:
    print(json.dumps({
        "hookSpecificOutput": {
            "hookEventName": event,
            "permissionDecision": "deny",
            "permissionDecisionReason": "[factory guard] " + reason,
        }
    }))
    sys.exit(0)


def context(text: str, event: str) -> None:
    print(json.dumps({
        "hookSpecificOutput": {"hookEventName": event, "additionalContext": "[factory guard] " + text}
    }))
    sys.exit(0)


def disabled() -> bool:
    # A human can switch the guards off for a session: FACTORY_GUARD=off.
    return os.environ.get("FACTORY_GUARD", "").lower() in {"off", "0", "false"}


# ---------------------------------------------------------- protect-oracle

def protect_oracle(ev: dict) -> None:
    ti = ev.get("tool_input") or {}
    path = ti.get("file_path") or ti.get("notebook_path")
    if not path:
        return
    cwd = ev.get("cwd") or os.getcwd()
    root = repo_root(cwd)
    r = rel(path, root, cwd)
    if r is None:
        return

    if matches(r, FROZEN + extra_frozen(root)):
        deny(f"{r} is frozen: it is part of the oracle or the factory's own "
             "config, so the agent may not change it. If the change is truly "
             "needed, stop and say so in the PR description; a human will make it.")

    if not matches(r, TESTS):
        return

    tool = ev.get("tool_name")
    full = root / r
    if tool == "Edit":
        before, after = ti.get("old_string", ""), ti.get("new_string", "")
        if ti.get("replace_all") and full.exists():
            n = full.read_text(errors="replace").count(before)
            before, after = before * n, after * n
    elif tool == "Write":
        if not full.exists():
            return  # new test files are welcome
        before, after = full.read_text(errors="replace"), ti.get("content", "")
    else:
        return

    lost = strength(before) - strength(after)
    added_weak = weakeners(after) - weakeners(before)
    if lost > 0:
        deny(f"this edit to {r} removes {lost} assertion(s) or test(s). Tests are "
             "append-only for the factory: add new tests or new assertions, never "
             "weaken existing ones. If an existing test is wrong, stop and explain "
             "why in the PR; a human decides.")
    if added_weak > 0:
        deny(f"this edit to {r} adds #[ignore], #[should_panic], a skip, or fewer "
             "proptest cases. That weakens the oracle; fix the code instead.")


# -------------------------------------------------------------------- bash

BASH_RULES: list[tuple[re.Pattern, str]] = [
    (re.compile(r"\bgit\s+push\b[^|;&]*\s(-f|--force|--force-with-lease|--force-if-includes)\b"),
     "force-pushing rewrites history; push a new commit instead."),
    (re.compile(r"\bgit\s+push\b[^|;&]*\b(origin\s+)?(HEAD:)?(refs/heads/)?(main|master)\b"),
     "the factory never pushes to main/master; push a factory/* branch and open a PR."),
    (re.compile(r"\bgit\s+(commit|push|merge|rebase)\b[^|;&]*--no-verify\b"),
     "--no-verify skips the repo's checks."),
    (re.compile(r"\bgit\s+rebase\b[^|;&]*(--exec|-x)\b"),
     "rebase --exec runs arbitrary commands across history."),
    (re.compile(r"\bgit\s+config\b[^|;&]*--(global|system)\b"),
     "don't change global git config."),
    (re.compile(r"\bgit\s+(reset\s+--hard|clean\s+-[a-z]*f)"),
     "destructive git command; it can discard work."),
    (re.compile(r"\bgh\s+pr\s+(merge|review\s+[^|;&]*--approve)\b"),
     "the factory never merges or approves PRs; a human does."),
    (re.compile(r"\bgh\s+(repo\s+(delete|edit|rename)|secret|variable|release\s+(create|delete|upload)|workflow\s+(enable|disable))\b"),
     "repository settings, secrets and releases are human-only."),
    (re.compile(r"\bgh\s+api\b[^|;&]*(/merge\b|/collaborators|/branches/[^ ]*/protection|/rulesets|/actions/secrets|-X\s*DELETE|--method\s+DELETE)"),
     "that GitHub API call changes settings, merges, or deletes; human-only."),
    (re.compile(r"(curl|wget)\b[^|;&]*\|\s*(sudo\s+)?(ba|z|da)?sh\b"),
     "piping a download into a shell runs unreviewed code."),
    (re.compile(r"(^|[;&|]\s*)sudo\b"),
     "no sudo."),
    (re.compile(r"\brm\s+-[a-zA-Z]*r[a-zA-Z]*f?\s+(/|~|\$HOME)(\s|/?$)"),
     "refusing to delete a home or root directory."),
    (re.compile(r"\bcargo\s+install\b"),
     "installing tools changes the environment; ask a human to add it to the workflow."),
    (re.compile(r"\b(TRYCMD=overwrite|SNAPSHOTS=overwrite|INSTA_UPDATE=(always|new|unseen)|INSTA_FORCE_PASS)\b"),
     "approving snapshots is a spec change; a human approves new snapshots."),
    (re.compile(r"\bcargo\s+insta\s+(accept|review)\b"),
     "approving snapshots is a spec change; a human approves new snapshots."),
    (re.compile(r"(^|[;&|]\s*)(env|printenv|set)\s*($|[;&|>])"),
     "dumping the environment can leak credentials."),
    (re.compile(r"(cat|less|head|tail|cp|scp)\b[^|;&]*(~|\$HOME)/\.(ssh|aws|gnupg|config/gh|netrc|docker)"),
     "reading credential files is not allowed."),
]

WRITERS = {"tee", "mv", "cp", "rm", "truncate", "chmod", "ln", "patch", "dd", "install", "touch"}
REDIRECT = re.compile(r"(?<![0-9&])>>?\s*([^\s;&|<>]+)|[0-9]>>?\s*([^\s;&|<>&][^\s;&|<>]*)")


def write_targets(cmd: str) -> list[str]:
    """Paths a shell command may write: redirect targets, plus the arguments
    of commands that write files (sed -i, tee, mv, rm, git checkout/restore …)."""
    targets = [a or b for a, b in REDIRECT.findall(cmd) if (a or b) and not (a or b).startswith("&")]
    for seg in re.split(r"&&|\|\||[;|\n]", cmd):
        try:
            words = shlex.split(seg, posix=True)
        except ValueError:
            words = seg.split()
        while words and re.match(r"^[A-Za-z_][A-Za-z0-9_]*=", words[0]):
            words = words[1:]  # leading VAR=value assignments
        if not words:
            continue
        head, args = os.path.basename(words[0]), words[1:]
        writes = (
            head in WRITERS
            or (head in ("sed", "perl") and any(re.match(r"^-[a-zA-Z]*i", a) for a in args))
            or (head == "git" and args[:1] and args[0] in ("checkout", "restore", "apply", "rm", "mv"))
        )
        if writes:
            targets += [a for a in args if not a.startswith("-")]
    return targets


def bash(ev: dict) -> None:
    cmd = (ev.get("tool_input") or {}).get("command", "")
    for rx, why in BASH_RULES:
        if rx.search(cmd):
            deny(f"blocked command: {why}")

    # Shell writes to frozen paths (best effort: the sandbox's read-only
    # mounts and CI's oracle-diff are the real gates).
    targets = write_targets(cmd)
    if not targets:
        return
    cwd = ev.get("cwd") or os.getcwd()
    root = repo_root(cwd)
    frozen = FROZEN + extra_frozen(root)
    for w in targets:
        w = w.strip("'\"")
        if not w or w in ("/dev/null", "-"):
            continue
        r = rel(w, root, cwd)
        if r and r != "." and matches(r, frozen):
            deny(f"this shell command looks like it writes to {r}, which is frozen. "
                 "Frozen paths are part of the oracle or the factory's config.")


# -------------------------------------------------------------- dep-change

def dep_change(ev: dict) -> None:
    tool = ev.get("tool_name")
    ti = ev.get("tool_input") or {}
    hit = False
    if tool in ("Edit", "Write"):
        hit = Path(ti.get("file_path", "")).name in ("Cargo.toml", "package.json")
    elif tool == "Bash":
        hit = bool(re.search(r"\b(cargo\s+add|npm\s+(i|install|add)|pnpm\s+add|yarn\s+add)\b",
                             ti.get("command", "")))
    if hit:
        context(
            "a dependency manifest changed. Every new dependency needs human review: "
            "say in the PR which crate/package was added, why, its license and its "
            "maintenance status, and add the label needs-human-dep-review. Run "
            "`cargo deny check` if it is available. Prefer the standard library or "
            "a crate already in Cargo.lock.",
            "PostToolUse",
        )


# --------------------------------------------------------------- stop-gate

def stop_gate(ev: dict) -> None:
    """Send Claude back to work while the repo's fast gate fails.

    Off unless the repo opts in: $FACTORY_STOP_GATE holds the gate command, or
    .factory/stop-gate does (e.g. `cargo fmt --all --check && cargo clippy
    --workspace --all-targets -- -D warnings && cargo test --workspace`).
    Gives up after $FACTORY_STOP_GATE_MAX attempts (default 3) per session, so
    a stuck agent stops and reports instead of looping.
    """
    cwd = ev.get("cwd") or os.getcwd()
    root = repo_root(cwd)
    cmd = os.environ.get("FACTORY_STOP_GATE", "").strip()
    f = root / ".factory" / "stop-gate"
    if not cmd and f.exists():
        cmd = " ".join(ln.strip() for ln in f.read_text().splitlines()
                       if ln.strip() and not ln.startswith("#"))
    if not cmd:
        return

    # Nothing changed, nothing to check.
    st = subprocess.run(["git", "status", "--porcelain"], cwd=root,
                        capture_output=True, text=True)
    if st.returncode == 0 and not st.stdout.strip():
        return

    max_tries = int(os.environ.get("FACTORY_STOP_GATE_MAX", "3"))
    state_dir = Path(os.environ.get("TMPDIR", "/tmp")) / "factory-stop-gate"
    state_dir.mkdir(parents=True, exist_ok=True)
    counter = state_dir / (re.sub(r"[^A-Za-z0-9_-]", "_", ev.get("session_id", "x")) + ".count")
    tries = int(counter.read_text()) if counter.exists() else 0
    if tries >= max_tries:
        print(f"[factory guard] stop gate still failing after {tries} attempts; "
              "stopping so a human can look. Say what is failing in your summary.",
              file=sys.stderr)
        return

    run = subprocess.run(cmd, shell=True, cwd=root, capture_output=True, text=True,
                         timeout=int(os.environ.get("FACTORY_STOP_GATE_TIMEOUT", "900")))
    if run.returncode == 0:
        counter.unlink(missing_ok=True)
        return
    counter.write_text(str(tries + 1))
    tail = (run.stdout + "\n" + run.stderr).strip().splitlines()[-60:]
    print("[factory guard] the repo's gate failed (`" + cmd + "`). Fix the code "
          "(not the tests) until it passes. Last lines:\n" + "\n".join(tail),
          file=sys.stderr)
    sys.exit(2)


# -------------------------------------------------------------------- main

def main() -> None:
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    if disabled():
        return
    try:
        ev = json.load(sys.stdin)
    except json.JSONDecodeError:
        return
    {
        "protect-oracle": protect_oracle,
        "bash": bash,
        "dep-change": dep_change,
        "stop-gate": stop_gate,
    }.get(mode, lambda _ev: None)(ev)


if __name__ == "__main__":
    main()
