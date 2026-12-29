#!/usr/bin/env python3
"""Is a branch residue (= = does it have to be cleaned), and how?

WHY THIS FILE EXISTS
====================
The repo accumulates branches, and the question "may I delete this one?" has
three answers that are NOT the same question:

1. A branch whose change is ALREADY ON `main` (= = `git diff main...branch`
   is empty) carries nothing. Deleting it loses no work. That is RESIDUE.

2. A branch whose change is NOT on `main` carries work. Deleting it LOSES
   work, = = whatever lane made it has not landed it yet. That is NOT
   residue, = = and the tool says so instead of deleting it.

3. A branch NAMED BY A SCOPE'S INDEX ROW is the scope's RECORD, = = and the
   scope's own gate (`closeout_gate.py`) reads that name to decide whether
   the ticket landed (= = `ticket_landed` = = `rev_parse(branch)` + the
   ancestry test). Deleting it flips a LANDED row to NOT LANDED. So the
   name has to SURVIVE, = = and a same-name TAG keeps it resolvable
   (= = `rev_parse` resolves a tag, = = and the residue scan reads only
   `refs/heads`).

THE THREE VERDICTS
==================
- `RESIDUE`    = = the change is on `main` and no scope row names it
                  = = safe to delete the branch and its worktree.
- `KEEP`       = = the change is not on `main`
                  = = another lane's in-flight work, = = do not touch it.
- `KEEP_THE_NAME` = = the change is on `main` BUT a scope row names it
                  = = delete the branch, = = leave a same-name tag
                     pointing at the sha that landed.

WHAT IT MEASURES
================
- `git diff --name-only main...<branch>` empty = = the change is on main.
- `git rev-list --count main..<branch>` = = the commits main lacks.
- every scope's `issues/_index.md` (= = the plan of record) = = the rows
  that name a branch.
- the worktrees under `.worktrees/` = = the disk residue (= = the bytes,
  = = and only the bytes, = = are residue; = = the branch is a record).

USAGE
=====
    python3 Tools/wenshu-devtool/branch_residue.py
    python3 Tools/wenshu-devtool/branch_residue.py --json
    python3 Tools/wenshu-devtool/branch_residue.py --scope 2026-12-02-editor-zone-rewrite
    python3 Tools/wenshu-devtool/branch_residue.py --explain wt/foo
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]


def _shared_checkout() -> Path:
    """The checkout that holds the PLAN OF RECORD (= = `.scratch/`).

    ⇒ ⇒ ⇒ AND THIS IS NOT THE WORKTREE: = = a scope's `issues/_index.md`
    lives in the SHARED checkout's `.scratch/`, = = and a worktree has no
    `.scratch/` of its own. = = MEASURED 2026-12-29: = = the same repo read
    from the worktree and from the shared checkout printed DIFFERENT
    verdicts for the branches a scope names (= = the worktree could not see
    the scope rows, = = so it called them residue). = = A tool that answers
    differently depending on where it runs is worse than no tool, = = so the
    plan of record is read from the checkout that holds it.

    ⇒ ⇒ ⇒ AND THE COMMON DIR IS THE DOOR: = = `git rev-parse --git-common-dir`
    names the shared checkout from any worktree (= = and from the shared
    checkout itself it names the same place).
    """
    proc = subprocess.run(
        ["git", "rev-parse", "--path-format=absolute", "--git-common-dir"],
        cwd=str(REPO),
        capture_output=True,
        text=True,
    )
    common = (proc.stdout or "").strip()
    if not common or not common.startswith("/"):
        return REPO
    # the common dir is `<checkout>/.git` (= = or `<checkout>/.git/worktrees/<name>`)
    root = Path(common)
    if root.name == ".git":
        root = root.parent
    elif root.parent.name == ".git":
        root = root.parent.parent
    # = = AND THE FALLBACK IS THE REPO, = = never a path off the root:
    # = = a failed `git rev-parse` must not send the plan of record to
    # = = `/.scratch`.
    if root.parent == root or len(root.parts) < 3:
        return REPO
    return root


PLAN_ROOT = _shared_checkout() / ".scratch"

# A branch-shaped token: = = a path-like name with at least one separator.
_TOKEN = r"[A-Za-z0-9][A-Za-z0-9._-]*/[A-Za-z0-9][A-Za-z0-9._/-]*"

# The branch names the plan of record names, = = per scope.
_ROW = re.compile(r"\|\s*([^|]+?)\s*\|\s*([^|]*?)\s*\|\s*(`?" + _TOKEN + r"`?)\s*\|")


def git(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run(
        ["git", *args], cwd=str(REPO), capture_output=True, text=True
    )


def git_out(*args: str) -> str:
    return git(*args).stdout.strip()


def branches() -> list[str]:
    """Every local branch name.

    A same-name tag makes `%(refname:short)` ambiguous (= = git answers
    `heads/wt/foo`), = = so the full ref is read and the prefix stripped
    here (= = the branch's name is what a scope row names).
    """
    out = git_out("for-each-ref", "--format=%(refname)", "refs/heads")
    names = []
    for line in out.splitlines():
        line = line.strip()
        if not line:
            continue
        names.append(line[len("refs/heads/"):] if line.startswith("refs/heads/") else line)
    return names


def tags() -> set[str]:
    out = git_out("for-each-ref", "--format=%(refname)", "refs/tags")
    names = set()
    for line in out.splitlines():
        line = line.strip()
        if not line:
            continue
        names.add(line[len("refs/tags/"):] if line.startswith("refs/tags/") else line)
    return names


def worktrees() -> dict[str, str]:
    """branch name -> the worktree that holds it."""
    out = git_out("worktree", "list", "--porcelain")
    held: dict[str, str] = {}
    current = ""
    for line in out.splitlines():
        if line.startswith("worktree "):
            current = line[len("worktree "):].strip()
        elif line.startswith("branch refs/heads/"):
            held[line[len("branch refs/heads/"):].strip()] = current
    return held


def named_by_a_scope_row() -> dict[str, list[str]]:
    """branch name -> the scopes that name it.

    THREE SOURCES, because the gate reads THREE:

    1. a scope's index row (= = `closeout_gate.index_branch`),
    2. a scope's ISSUE FILE body (= = `closeout_gate.named_branch`), = =
       and
    3. a card body on the board.

    ⇒ ⇒ ⇒ AND THE READERS ARE THE GATE'S OWN: = = `index_branch` and
    `named_branch` are imported from `closeout_gate.py`, = = so the census
    and the gate cannot answer differently about the same name (= = one
    reader, = = one answer). = = MEASURED 2026-12-29: = = a branch named
    ONLY in a scope's issue file body (= = its index row's branch cell
    reads "—") = = is a name the gate resolves, = = and a census that
    reads only the index row calls it RESIDUE (= = "safe to delete").

    ⇒ ⇒ ⇒ AND THE SECOND SOURCE IS NOT OPTIONAL EITHER: = =
    `closeout_gate.py`'s `scope_cards` reads a card's BODY first, = = and
    a review card names the branch it reviews there. = = Measured
    2026-12-29: = = 34 live local branches are named in a card body and in
    no index row.

    ⇒ ⇒ ⇒ AND ONLY A REAL BRANCH COUNTS: = = an index row also holds FILE
    paths (= = `Tests/.../QuietWindow.swift`), = = and a path is not a
    branch. = = So the map is intersected with the local branches.
    """
    named: dict[str, list[str]] = {}
    live = set(branches())
    for scope, branch in _scope_branches():
        if branch and branch in live:
            named.setdefault(branch, [])
            if scope not in named[branch]:
                named[branch].append(scope)
    for name, scopes in named_in_a_card_body(live).items():
        for scope in scopes:
            named.setdefault(name, [])
            if scope not in named[name]:
                named[name].append(scope)
    return named


def _scope_branches() -> list[tuple[str, str]]:
    """(scope, branch) for every branch a scope's own plan names.

    The gate's readers, applied to the scope's index row AND to each
    issue file's body.
    """
    import closeout_gate

    found: list[tuple[str, str]] = []
    scratch = PLAN_ROOT
    if not scratch.is_dir():
        return found
    for issues in sorted(scratch.glob("*/issues")):
        scope = issues.parent.name
        index = issues / "_index.md"
        if index.is_file():
            _header, rows = closeout_gate.parse_index(index)
            for row in rows.values():
                branch = closeout_gate.index_branch(row)
                if branch:
                    found.append((scope, branch))
        for issue in sorted(issues.glob("*.md")):
            if issue.name == "_index.md":
                continue
            branch = closeout_gate.named_branch(
                issue.read_text(encoding="utf-8"), str(REPO)
            )
            if branch:
                found.append((scope, branch))
    return found


def named_in_a_card_body(live: set[str]) -> dict[str, list[str]]:
    """The live branches a card body names.

    The board is read read-only, = = and a card that cannot be read is
    skipped (= = the census then says LESS, = = never more).

    ⇒ ⇒ ⇒ AND THE SOURCE IS NAMED, = = not the scope: = = a card body is
    not keyed by a scope (= = a card may name a branch of another scope's
    lane), = = so the label is the SOURCE (= = "a card body"), = = and the
    scope's own index rows keep their scope name.
    """
    found: dict[str, list[str]] = {}
    bodies = _card_bodies()
    if not bodies:
        return found
    for name in live:
        if any(name in text for text in bodies):
            found.setdefault(name, [])
            if "a card body" not in found[name]:
                found[name].append("a card body")
    return found


def _card_bodies() -> list[str]:
    """Every card body on the board, as text."""
    import sqlite3

    from product_lines import DEFAULT_BOARD, board_db

    path = board_db(DEFAULT_BOARD)
    if not path or not os.path.exists(path):
        return []
    conn = None
    try:
        conn = sqlite3.connect(f"file:{path}?mode=ro", uri=True, timeout=30)
        conn.row_factory = sqlite3.Row
        rows = conn.execute("SELECT title, body FROM tasks").fetchall()
    except sqlite3.Error:
        return []
    finally:
        if conn is not None:
            try:
                conn.close()
            except sqlite3.Error:
                pass
    bodies: list[str] = []
    for row in rows:
        body = row["body"]
        if isinstance(body, (bytes, bytearray)):
            body = body.decode("utf-8", "replace")
        if not isinstance(body, str):
            continue
        bodies.append(body + "\n" + (row["title"] or ""))
    return bodies


def on_main(branch: str) -> bool:
    """Is the branch's whole change already on main? (= = the diff is empty.)"""
    diff = git_out("diff", "--name-only", f"main...{branch}")
    return not diff


def commits_main_lacks(branch: str) -> int:
    proc = git("rev-list", "--count", f"main..{branch}")
    return int(proc.stdout.strip() or 0)


def worktree_dirty(path: str) -> int:
    proc = git("-C", path, "status", "--porcelain")
    return len([l for l in proc.stdout.splitlines() if l.strip()])


def classify() -> list[dict]:
    named = named_by_a_scope_row()
    held = worktrees()
    rows: list[dict] = []
    for branch in branches():
        if branch == "main":
            continue
        landed = on_main(branch)
        scopes = named.get(branch, [])
        wt = held.get(branch)
        if not landed:
            verdict = "KEEP"
            why = "the change is not on main (= = another lane's in-flight work)"
        elif scopes:
            verdict = "KEEP_THE_NAME"
            why = (
                "the change is on main, but the scope's index row names this branch "
                f"(= = {', '.join(scopes)}), = = and closeout_gate.py reads that name to "
                "decide whether the ticket landed (= = delete the branch, = = leave a "
                "same-name tag at the sha that landed)"
            )
        else:
            verdict = "RESIDUE"
            why = "the change is on main and no scope row names it (= = safe to delete)"
        rows.append({
            "branch": branch,
            "verdict": verdict,
            "why": why,
            "commits_main_lacks": commits_main_lacks(branch),
            "named_by_scope": scopes,
            "worktree": wt,
            "worktree_dirty": worktree_dirty(wt) if wt else None,
        })
    return rows


def explain(branch: str) -> int:
    rows = [r for r in classify() if r["branch"] == branch]
    if not rows:
        print(f"no such branch: {branch}")
        return 2
    row = rows[0]
    print(f"branch        : {row['branch']}")
    print(f"verdict       : {row['verdict']}")
    print(f"why           : {row['why']}")
    print(f"main lacks    : {row['commits_main_lacks']} commit(s)")
    print(f"named by      : {', '.join(row['named_by_scope']) or '(no scope row)'}")
    if row["worktree"]:
        print(f"worktree      : {row['worktree']} (= = {row['worktree_dirty']} dirty line(s))")
    else:
        print("worktree      : (none)")
    print(f"a same-name tag: {'yes' if branch in tags() else 'no'}")
    return 0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("USAGE")[0])
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--scope", help="only the rows this scope names")
    ap.add_argument("--explain", metavar="BRANCH")
    args = ap.parse_args(argv)

    if args.explain:
        return explain(args.explain)

    rows = classify()
    if args.scope:
        rows = [r for r in rows if args.scope in r["named_by_scope"]]

    counts: dict[str, int] = {}
    for row in rows:
        counts[row["verdict"]] = counts.get(row["verdict"], 0) + 1

    if args.json:
        print(json.dumps({"counts": counts, "rows": rows}, ensure_ascii=False, indent=2))
        return 0

    print("the branch census (= = every local branch, = = and what may be done with it)")
    print(f"  repo: {REPO}")
    print(f"  counts: {counts}")
    print()
    for row in rows:
        marker = {
            "RESIDUE": "may delete (= = the change is on main)",
            "KEEP": "keep (= = in-flight work)",
            "KEEP_THE_NAME": "delete the branch, = = leave a same-name tag",
        }[row["verdict"]]
        print(f"  {row['verdict']:14} {row['branch']}")
        print(f"                {marker}")
        if row["worktree"]:
            print(f"                worktree {row['worktree']} (= = {row['worktree_dirty']} dirty)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
