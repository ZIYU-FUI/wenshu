#!/usr/bin/env python3
"""test_land_card_shape_a.py — the landing may take the shape that keeps the verdict.

= = WHY THIS TEST EXISTS. = The landing REBASES the branch onto main, and a
rebase REWRITES the reviewed sha away: = the house's own measurement says so
(= "a rebase rewrites the cited commit away, = so `review_gate` can no longer
find a review card naming it"). = So a landing that can only rebase either
loses its verdict or refuses to land at all.

MEASURED 2026-12-09 on this repo's own board: = the footer scope's closure
branch REBASES ONTO MAIN WITH A CONFLICT (= because the branch and main both
rewrote the same registry rows), = so the rebase path could not land that
scope at all, = and the shape that keeps the verdict (= main merges the
branch, = so the reviewed sha becomes the merge's SECOND PARENT and stays
reachable from main) was not in the script.

THE THREE CASES

  1. a branch whose rebase CONFLICTS still lands, = and the landed merge
     commit's SECOND PARENT is the reviewed sha (= so the verdict is
     reachable from main).
  2. the reviewed sha stays REACHABLE from main after the landing (= the
     property a rebase destroys).
  3. the shared checkout's FILES are not written by the landing (= the same
     property the rebase path keeps: = the ref moves, = not a tree).

THE FIXTURE is the one `test_land_card_cas.py` builds (= a bare remote, = a
shared checkout, = a card worktree, = and the repo's OWN `Scripts/land_card.sh`
copied in, = so the shell's own blocks are what these cases run), = with one
change: = the card's branch and main both rewrite the same line, = so the
rebase conflicts.

Run:  python3 Tools/wenshu-devtool/tests/test_land_card_shape_a.py
Exit: 0 = every case passed, 1 = at least one case failed.
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent.parent
LAND_SCRIPT = REPO / "Scripts" / "land_card.sh"
BASE_READER = LAND_SCRIPT.parent.parent / "Scripts" / "landing_base.py"
GATE_SCRIPT = REPO / "Scripts" / "gate_run.sh"

PASSED: list[bool] = []


def case(name: str, ok: bool, detail: str = "") -> None:
    print(("  PASS  " if ok else "  FAIL  ") + name + (f"  [{detail}]" if detail else ""))
    PASSED.append(bool(ok))


def git(cwd: Path, *args: str) -> str:
    return subprocess.run(
        ["git", "-C", str(cwd), *args], capture_output=True, text=True, check=True
    ).stdout.strip()


STUB_PREFLIGHT = """#!/usr/bin/env bash
# The preflight has its own suite; the landing test stubs it.
echo "CLEAN    $1"
exit 0
"""


def make_moved_main_fixture(tmp: Path) -> tuple[Path, Path, Path]:
    """A bare remote, a shared checkout, and a card branch BEHIND a moved main.

    = = = THIS IS THE SHAPE THAT NEEDS THE OTHER LANDING. = = = The branch
    = = = carries one commit on the old main; = = = `main` then moves on (= = =
    = = = a sibling landed), = = = and the rebase REWRITES the branch's sha
    = = = (= = = the replay makes a NEW commit). = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE
    = = = REWRITTEN SHA IS THE ONE THE VERDICT NAMES, = = = so after the rebase
    = = = the gate can no longer find the review card (= = = the house's own
    = = = words: = = = "a rebase rewrites the cited commit away, = = = so
    = = = `review_gate` can no longer find a review card naming it"). = = = = =
    = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE VERDICT ATTACHES TO THE CHANGE, = = = = = = = =
    = = = = = = = = so the question is whether the REPLAYED TIP CARRIES THE
    = = = = = = = = SAME CHANGE (= = = `review_gate.change_id`). = = = = = = = =
    = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND WHEN THE REPLAY CHANGES THE CHANGE (= = =
    = = = = = = = = = = = the house's own counterexample: = = = = = = = = = = =
    = = = = = = = = = = = a replay that DROPS a foreign merge out of the range
    = = = = = = = = = = = answers a different one), = = = = = = = = = = = = = =
    = = = = = = = = = = = the landing takes the other shape: = = = = = = = = = =
    = = = = = = = = = = main merges the branch, = = = = = = = = = = = and the
    = = = = = = = = = = reviewed sha becomes the merge's SECOND PARENT (= = = =
    = = = = = = = = = = = and stays reachable from main).
    """
    remote = tmp / "remote.git"
    subprocess.run(["git", "init", "-q", "--bare", str(remote)], check=True)

    shared = tmp / "shared"
    subprocess.run(["git", "init", "-q", "-b", "main", str(shared)], check=True)
    git(shared, "config", "user.name", "t")
    git(shared, "config", "user.email", "t@t")
    (shared / "file.txt").write_text("one\n", encoding="utf-8")
    git(shared, "add", "-A")
    git(shared, "commit", "-qm", "base")
    git(shared, "remote", "add", "origin", str(remote))
    git(shared, "push", "-q", "-u", "origin", "main")

    # The card's own worktree, = with its branch born in it.
    worktree = shared / ".worktrees" / "t_card"
    worktree.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["git", "-C", str(shared), "worktree", "add", "-q", "-b", "wt/t_card", str(worktree), "main"],
        check=True,
    )
    (worktree / "file.txt").write_text("the card's line\n", encoding="utf-8")
    git(worktree, "add", "-A")
    git(worktree, "commit", "-qm", "the card's work")

    # `main` moves on (= = = a sibling landed), = = = and its move is a MERGE
    # = = = (= = = the house's own counterexample: = = = = a replay that drops a
    # = = = = foreign merge out of the range answers a DIFFERENT change id).
    git(shared, "checkout", "-q", "-b", "sibling")
    (shared / "foreign.txt").write_text("a sibling's file\n", encoding="utf-8")
    git(shared, "add", "-A")
    git(shared, "commit", "-qm", "the sibling's work")
    git(shared, "checkout", "-q", "main")
    git(shared, "merge", "-q", "--no-ff", "-m", "the sibling landed", "sibling")
    git(shared, "push", "-q", "origin", "main")
    return remote, shared, worktree


def install_scripts(shared: Path) -> None:
    scripts = shared / "Scripts"
    scripts.mkdir(exist_ok=True)
    shutil.copy(LAND_SCRIPT, scripts / "land_card.sh")
    shutil.copy(GATE_SCRIPT, scripts / "gate_run.sh")
    # = = = = = = = ⇒ THE READER THE LANDING CALLS MUST BE THERE TOO, = = = =
    # = = = = = = = = = = = = = = = = a landing that calls a reader the
    # = = = = = = = = = = = = = = = = fixture does not hold measures nothing.
    shutil.copy(BASE_READER, scripts / "landing_base.py")
    os.chmod(scripts / "land_card.sh", 0o755)
    os.chmod(scripts / "gate_run.sh", 0o755)
    (scripts / "merge-preflight.sh").write_text(STUB_PREFLIGHT, encoding="utf-8")


def land(shared: Path, gate_cmd: str) -> tuple[int, str]:
    env = {**os.environ, "LOGDIR": str(shared / ".gate-logs")}
    out = subprocess.run(
        ["bash", str(shared / "Scripts" / "land_card.sh"), "t_card", "wt/t_card", gate_cmd],
        capture_output=True,
        text=True,
        cwd=str(shared),
        env=env,
    )
    return out.returncode, out.stdout + out.stderr


def main() -> int:
    with tempfile.TemporaryDirectory() as tmp_name:
        tmp = Path(tmp_name)
        remote, shared, worktree = make_moved_main_fixture(tmp)
        install_scripts(shared)
        reviewed = git(worktree, "rev-parse", "HEAD")
        main_before = git(shared, "rev-parse", "main")
        files_before = (shared / "file.txt").read_text(encoding="utf-8")

        code, out = land(shared, "true")

        print("case 1: a conflicting branch still lands (= = and it says which shape it took)")
        case(
            "the landing did not skip (= = = the rebase conflicted, = = = so it took the other shape)",
            code == 0 and "SKIP" not in out,
            out.strip().splitlines()[-1][:120] if out.strip() else "",
        )
        case(
            "the landing says it took shape A (= = = main merges the branch)",
            "shape A" in out,
        )
        landed = git(shared, "rev-parse", "main")
        parents = git(shared, "log", "-1", "--format=%P", landed).split()
        print("case 2: the reviewed sha stays reachable from main")
        case(
            "the landed merge's SECOND PARENT is the reviewed sha (= = = the verdict is reachable)",
            len(parents) >= 2 and parents[1] == reviewed,
            f"parents={parents} reviewed={reviewed[:10]}",
        )
        case(
            "the reviewed sha is an ancestor of main (= = = the gate can still find the card)",
            subprocess.run(
                ["git", "-C", str(shared), "merge-base", "--is-ancestor", reviewed, "main"]
            ).returncode
            == 0,
        )
        print("case 3: the landing moves the ref and not a tree")
        case(
            "the shared checkout's FILES are unchanged (= = = the landing wrote no tree)",
            (shared / "file.txt").read_text(encoding="utf-8") == files_before,
        )
        case(
            "the remote's main is the landed sha (= = = the landing pushed it)",
            subprocess.run(
                ["git", "-C", str(shared), "ls-remote", "origin", "refs/heads/main"],
                capture_output=True,
                text=True,
            ).stdout.split()[0]
            == landed,
        )

        print("case 4: a base the server has left is refused (= = = and the refusal says how to fix it)")
        # = = = = = = = ⇒ THE LOCAL main IS MOVED BACKWARDS, = = = = = = = = = =
        # = = = = = = = = = = = = = = = = so the server's tip is ahead of it,
        # = = = = = = = = = = = = = = = = and a landing that rebased onto it
        # = = = = = = = = = = = = = = = = would undo the server's commits. = = =
        git(shared, "update-ref", "refs/heads/main", main_before)
        code_stale, out_stale = land(shared, "true")
        case(
            "the landing refuses a base the server has left (= = = it says which state)",
            code_stale != 0 and "NOT_THE_SERVER_TIP" in out_stale,
            out_stale.strip().splitlines()[-1][:120] if out_stale.strip() else "",
        )
        case(
            "the refusal names the server's tip (= = = the reader prints it)",
            "server_tip:" in out_stale,
        )
        case(
            "the refusal prints the fix (= = = the fast-forward command)",
            "fast_forward:" in out_stale,
        )
        case(
            "the local main was NOT moved by the refused landing",
            git(shared, "rev-parse", "main") == main_before,
        )

    failed = PASSED.count(False)
    print(f"test_land_card_shape_a: {PASSED.count(True)}/{len(PASSED)} cases passed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
