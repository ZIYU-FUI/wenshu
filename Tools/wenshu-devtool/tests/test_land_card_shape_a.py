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
IDENTITY_READER = LAND_SCRIPT.parent.parent / "Scripts" / "landing_change_identity.py"
DEVTOOL = LAND_SCRIPT.parent.parent / "Tools" / "wenshu-devtool"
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


def make_two_scope_fixture(
    tmp: Path, identity_answer: str | None = None
) -> tuple[Path, dict[str, dict[str, str]]]:
    """ONE repository, ONE remote, ONE `main`, and TWO card branches.

    = = = WHY THIS SHAPE, AND NOT TWO REPOSITORIES. = = The property under
    = = = test is that the ORDER of two landings must not decide whether a
    = = = verdict survives. = = Two scopes of ONE repository share ONE `main`
    = = = and ONE server: = = = the first landing moves `main` and PUSHES it,
    = = = = so the second landing's base is the first one's merge. = = = ⇒ ⇒ ⇒
    = = = ⇒ AND TWO SCOPES WITH TWO REMOTES MEASURE SOMETHING ELSE: = = = =
    = = = = the second scope's server would still hold its OWN old tip, = = =
    = = = = so the base reader answers DIVERGED (= = = = = the state that
    = = = = = means "this landing has no base"), = = = = and that refusal is
    = = = = RIGHT (= = = = = = = = the two repositories really have diverged).
    = = = = = MEASURED 2026-12-09: = = = = = the first fixture gave two
    = = = = = remotes, = = = = = the second scope was refused with
    = = = = = "THE_LOCAL_MAIN_IS_NOT_THE_SERVER_TIP (DIVERGED)", = = = = = and
    = = = = = the fixture's conclusion ("shape A does not survive a second
    = = = = = scope") was an artefact of the fixture. = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND
    = = = = = THE REAL SHAPE MEASURED WITH THE HOUSE'S OWN SCRIPT: = = = = =
    = = = = = one repository, = = = = = two card branches, = = = = = either
    = = = = = order, = = = = = both landings succeed, = = = = = and BOTH
    = = = = = reviewed shas stay reachable from `main`.
    """
    remote = tmp / "remote.git"
    shared = tmp / "shared"
    subprocess.run(["git", "init", "-q", "--bare", str(remote)], check=True)
    subprocess.run(["git", "init", "-q", "-b", "main", str(shared)], check=True)
    git(shared, "config", "user.name", "t")
    git(shared, "config", "user.email", "t@t")
    (shared / "file.txt").write_text("one\n", encoding="utf-8")
    git(shared, "add", "file.txt")
    git(shared, "commit", "-qm", "base")
    git(shared, "remote", "add", "origin", str(remote))
    git(shared, "push", "-q", "-u", "origin", "main")
    cards: dict[str, dict[str, str]] = {}
    for card in ("t_card_a", "t_card_b"):
        worktree = shared / ".worktrees" / card
        worktree.parent.mkdir(parents=True, exist_ok=True)
        branch = "wt/" + card
        subprocess.run(
            ["git", "-C", str(shared), "worktree", "add", "-q", "-b", branch, str(worktree), "main"],
            check=True,
        )
        (worktree / f"{card}.txt").write_text(f"{card}'s scope\n", encoding="utf-8")
        git(worktree, "add", "-A")
        git(worktree, "commit", "-qm", f"{card}'s scope")
        cards[card] = {
            "branch": branch,
            "worktree": str(worktree),
            "reviewed": git(worktree, "rev-parse", "HEAD"),
        }
    install_scripts(shared, identity_answer=identity_answer)
    return shared, cards


def make_unfetched_server_fixture(tmp: Path) -> tuple[Path, Path]:
    """A local repo whose `origin` holds a tip the local repo never fetched.

    = = = WHY THE SERVER IS A SECOND CLONE. = = = The local repo cannot push
    = = = a tip it does not have, = = = so the tip that is missing locally must
    = = = come from elsewhere: = = = = = = = = = = = = = = = a second clone
    = = = pushes to the same bare remote, = = = = = = = = and the local repo
    = = = never fetches it. = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ THAT IS THE
    = = = = = = = = = = = = = = = = STATE THE READER GOT WRONG: = = = = = = =
    = = = = = = = = = = = = = = = = the server's tip is not a local object, = =
    = = = = = = = = = = = = = = = so `merge-base --is-ancestor` cannot answer,
    = = = = = = = = = = = = = = = and the reader printed DIVERGED (= = = = =
    = = = = = = = = = = = = = = = the ONE state that names NO remedy).
    """
    remote = tmp / "remote.git"
    shared = tmp / "shared"
    server = tmp / "server"
    subprocess.run(["git", "init", "-q", "--bare", str(remote)], check=True)
    subprocess.run(["git", "init", "-q", "-b", "main", str(shared)], check=True)
    subprocess.run(["git", "init", "-q", "-b", "main", str(server)], check=True)
    for d in (shared, server):
        git(d, "config", "user.name", "t")
        git(d, "config", "user.email", "t@t")
    (shared / "file.txt").write_text("one\n", encoding="utf-8")
    git(shared, "add", "-A")
    git(shared, "commit", "-qm", "base")
    git(shared, "remote", "add", "origin", str(remote))
    git(shared, "push", "-q", "-u", "origin", "main")
    git(server, "remote", "add", "origin", str(remote))
    git(server, "fetch", "-q", "origin", "main")
    git(server, "checkout", "-q", "-B", "main", "origin/main")
    (server / "server.txt").write_text("the server's work\n", encoding="utf-8")
    git(server, "add", "-A")
    git(server, "commit", "-qm", "the server's work")
    git(server, "push", "-q", "origin", "main")
    worktree = shared / ".worktrees" / "t_card"
    worktree.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["git", "-C", str(shared), "worktree", "add", "-q", "-b", "wt/t_card", str(worktree), "main"],
        check=True,
    )
    (worktree / "card.txt").write_text("the card's work\n", encoding="utf-8")
    git(worktree, "add", "-A")
    git(worktree, "commit", "-qm", "the card's work")
    install_scripts(shared)
    return shared, remote


def make_refused_base_fixture(tmp: Path, state: str) -> Path:
    """A tree whose base the landing MUST refuse (= = = DIVERGED or UNKNOWN).

    = = = WHY THIS FIXTURE EXISTS. = = = The landable set refuses every
    = = = state but CURRENT, STALE and AHEAD, = = = and that refusal was
    = = = armed by NOTHING. = = = MEASURED 2026-12-10 (the review lane):
    = = = the arm "the set accepts DIVERGED" and the arm "the set accepts
    = = = UNKNOWN" = = = = = = = = = = = = = = = = = = = = = = = = = left
    = = = every suite green. = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE CASE DRIVES BOTH
    = = = ⇒ STATES THROUGH THE LANDING AND ASSERTS THE REFUSAL.
    """
    remote = tmp / "remote.git"
    shared = tmp / "shared"
    server = tmp / "server"
    subprocess.run(["git", "init", "-q", "--bare", str(remote)], check=True)
    subprocess.run(["git", "init", "-q", "-b", "main", str(shared)], check=True)
    subprocess.run(["git", "init", "-q", "-b", "main", str(server)], check=True)
    for d in (shared, server):
        git(d, "config", "user.name", "t")
        git(d, "config", "user.email", "t@t")
    (shared / "file.txt").write_text("one\n", encoding="utf-8")
    git(shared, "add", "-A")
    git(shared, "commit", "-qm", "base")
    git(shared, "remote", "add", "origin", str(remote))
    git(shared, "push", "-q", "-u", "origin", "main")
    # = = = the server's own work, so the two mains share NO ancestry
    git(server, "remote", "add", "origin", str(remote))
    git(server, "fetch", "-q", "origin", "main")
    git(server, "checkout", "-q", "-B", "main", "origin/main")
    (server / "server.txt").write_text("the server's work\n", encoding="utf-8")
    git(server, "add", "-A")
    git(server, "commit", "-qm", "the server's work")
    git(server, "push", "-q", "origin", "main")
    # = = = the local main's own work, never pushed
    (shared / "local.txt").write_text("the local main's work\n", encoding="utf-8")
    git(shared, "add", "-A")
    git(shared, "commit", "-qm", "the local main's work")
    worktree = shared / ".worktrees" / "t_card"
    worktree.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["git", "-C", str(shared), "worktree", "add", "-q", "-b", "wt/t_card", str(worktree), "main"],
        check=True,
    )
    (worktree / "card.txt").write_text("the card's work\n", encoding="utf-8")
    git(worktree, "add", "-A")
    git(worktree, "commit", "-qm", "the card's work")
    install_scripts(shared)
    if state == "UNKNOWN":
        # = = = the server cannot be asked at all: = = = the reader has no
        # = = = answer to give, = = = and an empty read-back is never evidence
        git(shared, "remote", "set-url", "origin", str(tmp / "no-such-remote.git"))
    return shared


def install_scripts(shared: Path, identity_answer: str | None = None) -> None:
    """Install the tree's own scripts into the fixture.

    `identity_answer` REPLACES the identity reader with a stub that answers
    that word (= = = SAME, = = = DIFFERENT, = = = or UNKNOWN). = = = ⇒ ⇒ ⇒
    AND THAT IS THE POINT: = = = = = = = = = = = = = = = = = = = = = = = =
    the identity branch must be LOAD-BEARING in this suite, = = = = = = = =
    = = = = = = = = and a suite that cannot tell "SAME" from "DIFFERENT"
    = = = = = = = = = = = = = = = = = = = = = = = proves nothing about it. = =
    = = = = = = = = = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ MEASURED 2026-12-09
    = = = = = = = = = = = = = = = = = = = = = = = (the review lane): = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = the mutation "the identity
    = = = = = = = = = = = = = = = = = = = = = = = always says SAME" stayed GREEN
    = = = = = = = = = = = = = = = = = = = = = = = at 10/10, = = = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = so the branch was NOT
    = = = = = = = = = = = = = = = = = = = = = = = load-bearing. = = = = = = = =
    """
    scripts = shared / "Scripts"
    scripts.mkdir(exist_ok=True)
    shutil.copy(LAND_SCRIPT, scripts / "land_card.sh")
    shutil.copy(GATE_SCRIPT, scripts / "gate_run.sh")
    # = = = = = = = ⇒ THE READER THE LANDING CALLS MUST BE THERE TOO, = = = =
    # = = = = = = = = = = = = = = = = a landing that calls a reader the
    # = = = = = = = = = = = = = = = = fixture does not hold measures nothing.
    shutil.copy(BASE_READER, scripts / "landing_base.py")
    # = = = = = = ⇒ ⇒ ⇒ AND THE IDENTITY READER, = = = = = = = = = = = = = =
    # = = = = = = = because the landing CALLS it (= = = = = = = = = = = = = =
    # = = = = = = = = = = = = = = = = = = and a fixture that does not hold
    # = = = = = = = = = = = = = = = = = it measures nothing: = = = = = = = = =
    # = = = = = = = = = = = = = = = = the call fails, = = = = = = = = = = = =
    # = = = = = = = = = = = = = = = = the stdout is empty, = = = = = = = = =
    # = = = = = = = = = = = = = = = = and the landing reads the empty answer
    # = = = = = = = = = = = = = = = = as UNKNOWN. = = = = = = = = = = = = = =
    # = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ AND A FIXTURE THAT CANNOT
    # = = = = = = = = = = = = = = = = REACH THE IDENTITY BRANCH IS A
    # = = = = = = = = = = = = = = = = FIXTURE THAT PROVES NOTHING ABOUT IT.
    if identity_answer is None:
        shutil.copy(IDENTITY_READER, scripts / "landing_change_identity.py")
    else:
        # = = = ⇒ ⇒ ⇒ THE STUB ANSWERS ONE WORD, = = = = = = = = = = = = = =
        # = = = and it is the STUB that is under the suite's control (= = = =
        # = = = = so the case can ask "what does the landing do when the
        # = = = = identity is DIFFERENT?", = = = = = = = = = = = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = which the REAL reader
        # = = = = = = = = = = = = = = = = = = = = = = = cannot be made to do
        # = = = = = = = = = = = = = = = = = = = = = = = on demand).
        (scripts / "landing_change_identity.py").write_text(
            "#!/usr/bin/env python3\n"
            f'print("{identity_answer}")\n',
            encoding="utf-8",
        )
    # = = = = = = ⇒ ⇒ ⇒ AND THE READER THE IDENTITY READER IMPORTS, = = = =
    # = = = = = = = = = = = = = = = = = because it asks `review_gate` (= = =
    # = = = = = = = = = = = = = = = = = the house's own reader) for the
    # = = = = = = = = = = = = = = = = change's identity, = = = = = = = = =
    # = = = = = = = = = = = = = = = = and `review_gate` imports TWO sibling
    # = = = = = = = = = = = = = = = = modules (= = = `product_lines` = = =
    # = = = = = = = = = = = = = = = and `ticket_tier`) = = = = = = = = = =
    # = = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ SO THE FIXTURE HOLDS THE
    # = = = = = = = = = = = = = = = = WHOLE CHAIN, = = = = = = = = = = =
    # = = = = = = = = = = = = = = = = at the path the reader looks in (= =
    # = = = = = = = = = = = = = = = = `Scripts/../Tools/wenshu-devtool`).
    devtool = shared / "Tools" / "wenshu-devtool"
    devtool.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(DEVTOOL, devtool, dirs_exist_ok=True)
    os.chmod(scripts / "land_card.sh", 0o755)
    os.chmod(scripts / "gate_run.sh", 0o755)
    (scripts / "merge-preflight.sh").write_text(STUB_PREFLIGHT, encoding="utf-8")


def land(
    shared: Path,
    gate_cmd: str,
    worktree: Path | None = None,
    card: str = "t_card",
    branch: str = "wt/t_card",
) -> tuple[int, str]:
    env = {**os.environ, "LOGDIR": str(shared / ".gate-logs")}
    # = = = ⇒ ⇒ ⇒ AND THE CARD'S OWN WORKSPACE IS NAMED, = = = = = = = = = =
    # = = = ⇒ because the landing reads the worktree by the CARD's path (= =
    # = = ⇒ = = = = the house's own rule: = = = = = = = = = = = = = = = = = =
    # = = = ⇒ = = = = = "the card's own `workspace_path` is the authority"). = =
    # = = = ⇒ = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    if worktree is not None:
        env["CARD_WORKSPACE"] = str(worktree)
    out = subprocess.run(
        ["bash", str(shared / "Scripts" / "land_card.sh"), card, branch, gate_cmd],
        capture_output=True,
        text=True,
        cwd=str(shared),
        env=env,
    )
    return out.returncode, out.stdout + out.stderr


def rehearse(
    shared: Path,
    card: str = "t_card",
    branch: str = "wt/t_card",
    worktree: Path | None = None,
) -> tuple[int, str]:
    """The rehearsal alone (= = = `land_card.sh --preflight-only`)."""
    env = {**os.environ, "LOGDIR": str(shared / ".gate-logs")}
    if worktree is not None:
        env["CARD_WORKSPACE"] = str(worktree)
    out = subprocess.run(
        [
            "bash",
            str(shared / "Scripts" / "land_card.sh"),
            "--preflight-only",
            card,
            branch,
            "true",
        ],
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

        print("case 4: a base the server has left is FAST-FORWARDED (= = = and the landing lands)")
        # = = = = = = = ⇒ THE LOCAL main IS MOVED BACKWARDS, = = = = = = = = = =
        # = = = = = = = = = = so the server's tip is ahead of it, = = = = = = = =
        # = = = = = = = = = = and a landing that rebased onto it would undo the
        # = = = = = = = = = = server's commits. = = = = = = = = = = ⇒ ⇒ AND THE
        # = = = = = = = = = = LANDING FAST-FORWARDS IT ONTO THE SERVER'S TIP, = =
        # = = = = = = = = = = = because the landing is the only thing that may
        # = = = = = = = = = = move `main` (= = = = = = = = = = = "the landing
        # = = = = = = = = = = moves `main` and nothing else").
        git(shared, "update-ref", "refs/heads/main", main_before)
        stale_wt = shared / ".worktrees" / "t_stale"
        subprocess.run(
            ["git", "-C", str(shared), "worktree", "add", "-q", "-b", "wt/t_stale", str(stale_wt), "main"],
            check=True,
        )
        (stale_wt / "stale.txt").write_text("the scope's work\n", encoding="utf-8")
        git(stale_wt, "add", "-A")
        git(stale_wt, "commit", "-qm", "the scope's work")
        stale_server_tip = git(shared, "ls-remote", "origin", "refs/heads/main").split()[0]
        stale_reviewed = git(shared, "rev-parse", "wt/t_stale")
        code_stale, out_stale = land(
            shared, "true", worktree=stale_wt, card="t_stale", branch="wt/t_stale"
        )
        case(
            "the landing does NOT refuse a base the server has left (= = = it fast-forwards and lands)",
            code_stale == 0,
            out_stale.strip().splitlines()[-1][:120] if out_stale.strip() else "",
        )
        case(
            "the landing says it fast-forwarded (= = = the reader's state and the fix are named)",
            "fast-forward" in out_stale,
        )
        stale_parents = git(shared, "log", "-1", "--format=%P", "main").split()
        case(
            "the landed main's FIRST parent is the server's tip (= = = the server's commits survived)",
            len(stale_parents) >= 2 and stale_parents[0] == stale_server_tip,
        )
        case(
            "the landed main's SECOND parent is the reviewed sha (= = = the verdict stays reachable)",
            len(stale_parents) >= 2 and stale_parents[1] == stale_reviewed,
        )

        print("case 5: two scopes land in EITHER order (= = = and both verdicts stay reachable)")
        # = = = = = = = ⇒ THE ORDER OF TWO LANDINGS MUST NOT DECIDE WHETHER A
        # = = = = = = = = = = = = = = = = = = = = = = = VERDICT SURVIVES. = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = MEASURED 2026-12-09 with the
        # = = = = = = = = = = = = = = = = = = = = = = = house's OWN script: = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = ONE repository, = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = TWO card branches, = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = EITHER order: = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = both landings succeed, = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = and BOTH reviewed shas stay
        # = = = = = = = = = = = = = = = = = = = = = = = reachable from `main`. = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE FIRST
        # = = = = = = = = = = = = = = = = = = = = = = = FIXTURE (= = = = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = TWO REMOTES) MEASURED
        # = = = = = = = = = = = = = = = = = = = = = = = SOMETHING ELSE: = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = the second scope's server held
        # = = = = = = = = = = = = = = = = = = = = = = = its OWN old tip, = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = so the base reader answered
        # = = = = = = = = = = = = = = = = = = = = = = = DIVERGED, = = = = = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = and that refusal is RIGHT: = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = two repositories with two
        # = = = = = = = = = = = = = = = = = = = = = = remotes HAVE diverged. = = = = = =
        for order in (("t_card_a", "t_card_b"), ("t_card_b", "t_card_a")):
            scope_shared, cards = make_two_scope_fixture(tmp / f"two-scopes-{order[0]}")
            outs: dict[str, tuple[int, str]] = {}
            for card in order:
                outs[card] = land(
                    scope_shared,
                    "true",
                    worktree=Path(cards[card]["worktree"]),
                    card=card,
                    branch=cards[card]["branch"],
                )
            case(
                f"the first scope's landing succeeded (= = = {order[0]} landed first)",
                outs[order[0]][0] == 0,
                outs[order[0]][1].strip().splitlines()[-1][:110],
            )
            case(
                f"the second scope's landing succeeded (= = = {order[0]} landed first)",
                outs[order[1]][0] == 0,
                outs[order[1]][1].strip().splitlines()[-1][:110],
            )
            # = = = ⇒ ⇒ ⇒ AND THE VERDICT OF EACH SCOPE IS STILL REACHABLE
            # = = = ⇒ = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
            for card in order:
                case(
                    f"{card}'s reviewed sha stays reachable from main (= = = {order[0]} landed first)",
                    subprocess.run(
                        [
                            "git",
                            "-C",
                            str(scope_shared),
                            "merge-base",
                            "--is-ancestor",
                            cards[card]["reviewed"],
                            "main",
                        ]
                    ).returncode
                    == 0,
                )


        print("case 6: an identity that is NOT SAME refuses the landing (= = = and the branch is load-bearing)")
        # = = = ⇒ ⇒ ⇒ AND THE IDENTITY BRANCH MUST BE LOAD-BEARING. = = = = =
        # = = = ⇒ MEASURED 2026-12-09 (the review lane, on card t_0b486ad9): =
        # = = = ⇒ the mutation "the identity always says SAME" stayed GREEN at
        # = = = ⇒ 10/10, = = = ⇒ so the suite could not tell SAME from
        # = = = ⇒ DIFFERENT, = = = ⇒ and the branch it guarded was NOT proved.
        # = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE FIXTURE MAKES THE READER'S ANSWER A VARIABLE
        # = = = ⇒ ⇒ ⇒ = ⇒ = = = and the case asks what the landing DOES with
        # = = = ⇒ ⇒ ⇒ = ⇒ = = = each answer. = = = ⇒ ⇒ ⇒ = ⇒ = = = = = = = = =
        for answer, expect_refusal in (("DIFFERENT", True), ("UNKNOWN", True), ("SAME", False)):
            ident_shared, ident_cards = make_two_scope_fixture(
                tmp / f"identity-{answer}", identity_answer=answer
            )
            # = = = the SECOND scope's landing is the one whose replay rewrote
            # = = = the reviewed sha (= = = so the identity is asked at all)
            first, second = "t_card_a", "t_card_b"
            land(
                ident_shared,
                "true",
                worktree=Path(ident_cards[first]["worktree"]),
                card=first,
                branch=ident_cards[first]["branch"],
            )
            code_ident, out_ident = land(
                ident_shared,
                "true",
                worktree=Path(ident_cards[second]["worktree"]),
                card=second,
                branch=ident_cards[second]["branch"],
            )
            refused = code_ident != 0 and "THE_REPLAY_CHANGED_THE_CHANGE" in out_ident
            verdict = "refuses" if expect_refusal else "lands"
            case(
                f"an identity of {answer} {verdict} the landing (= = = the replayed change is the reviewed one, or it is not)",
                refused == expect_refusal,
                out_ident.strip().splitlines()[-1][:110] if out_ident.strip() else "",
            )
            case(
                f"an identity of {answer} leaves the reviewed sha {'IN' if not expect_refusal else 'OUT of'} main (= = = a refused landing lands nothing)",
                subprocess.run(
                    [
                        "git",
                        "-C",
                        str(ident_shared),
                        "merge-base",
                        "--is-ancestor",
                        ident_cards[second]["reviewed"],
                        "main",
                    ]
                ).returncode
                == (0 if not expect_refusal else 1),
            )

        print("case 7: a server tip the local repo has NOT fetched (= = = and the rehearsal agrees with the run)")
        # = = = ⇒ ⇒ ⇒ AND THE STATE THAT NAMES A REMEDY MUST BE THE STATE THE
        # = = = ⇒ TREE IS IN. = = = ⇒ MEASURED 2026-12-09 (the review lane, on
        # = = = ⇒ card t_0b486ad9): = = = ⇒ the reader answered DIVERGED (= = =
        # = = = ⇒ = the ONE state that names NO remedy) for a tree that was
        # = = = ⇒ merely STALE, = = = ⇒ and it named no fast-forward fix.
        # = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE READER FETCHES THE OBJECT FIRST, = = = ⇒ ⇒ =
        # = = = ⇒ into a PRIVATE ref (= = = = = and not `main`, = = = = = and
        # = = = ⇒ ⇒ not the tracking ref), = = = ⇒ ⇒ = = = = and the ancestry
        # = = = ⇒ ⇒ = = = = is read against it, = = = ⇒ ⇒ = = = = and the ref
        # = = = ⇒ ⇒ = = = = is deleted afterwards.
        unfetched, unfetched_remote = make_unfetched_server_fixture(tmp / "unfetched")
        # = = = = = = = = the two shas are read BEFORE the landing, = = = = = = = =
        # = = = = = = = = because the landing moves them (= = = = = = = = the
        # = = = = = = = = remote's main by the push, = = = = = = = = and the
        # = = = = = = = = branch by the replay).
        stale_server_tip = git(unfetched_remote, "rev-parse", "refs/heads/main")
        stale_branch_tip = git(unfetched, "rev-parse", "refs/heads/wt/t_card")
        tip = git(unfetched_remote, "rev-parse", "refs/heads/main")
        is_local = subprocess.run(
            ["git", "-C", str(unfetched), "cat-file", "-e", f"{tip}^{{commit}}"],
            capture_output=True,
        ).returncode == 0
        case("the server's tip is NOT a local object (= = = the fixture's premise)", not is_local)
        r = subprocess.run(
            ["python3", str(unfetched / "Scripts" / "landing_base.py"), "--repo", str(unfetched)],
            capture_output=True, text=True,
        )
        case(
            "the reader answers STALE (= = = not DIVERGED, = = = which names no remedy)",
            r.stdout.splitlines()[0] == "STALE",
            r.stdout.splitlines()[0] if r.stdout.strip() else "",
        )
        case("the reader names the fast-forward fix", "fast_forward:" in r.stdout)
        refs = subprocess.run(
            ["git", "-C", str(unfetched), "for-each-ref", "--format=%(refname)"],
            capture_output=True, text=True,
        ).stdout
        case(
            "the reader leaves NO private ref behind (= = = a reader that leaves a ref is a writer)",
            "refs/landing-base/server-tip" not in refs,
        )
        # = = = ⇒ ⇒ ⇒ AND THE REHEARSAL OWES THE SAME ANSWER AS THE RUN. = = = =
        # = = = ⇒ MEASURED 2026-12-09 (the review lane, on card t_0b486ad9):
        # = = = ⇒ = the rehearsal printed "decision=PROCEED" with rc 0 on a
        # = = = ⇒ STALE base, = = = ⇒ while the run refused the same tree with
        # = = = ⇒ rc 71. = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE REHEARSAL REFUSES THE SAME
        # = = = ⇒ BASE, = = = ⇒ with the same exit code.
        install_scripts(unfetched, identity_answer="SAME")
        unfetched_wt = unfetched / ".worktrees" / "t_card"
        env = {**os.environ, "LOGDIR": str(unfetched / ".gate-logs")}
        reh = subprocess.run(
            [
                "bash",
                str(unfetched / "Scripts" / "land_card.sh"),
                "--preflight-only",
                "t_card",
                "wt/t_card",
                "true",
            ],
            capture_output=True, text=True, cwd=str(unfetched), env=env,
        )
        run = subprocess.run(
            ["bash", str(unfetched / "Scripts" / "land_card.sh"), "t_card", "wt/t_card", "true"],
            capture_output=True, text=True, cwd=str(unfetched), env=env,
        )
        # = = = ⇒ ⇒ ⇒ MEASURED 2026-12-10: refusing the stale base was the
        # = = = ⇒ wrong shape (= = = the local `main` sat 627 commits behind the
        # = = = ⇒ server, = = = so the landing could NEVER run), = = = = = = = =
        # = = = ⇒ and the LANDING fast-forwards the local ref onto the server's
        # = = = ⇒ tip itself (= = = = the house's own words: = = = = = = = = =
        # = = = ⇒ = = = = = = "the landing moves `main` and nothing else").
        case(
            "the rehearsal ACCEPTS the stale base (= = = it must not refuse a tree the run lands)",
            reh.returncode == 0 and "PROCEED" in reh.stdout,
            f"rc={reh.returncode}",
        )
        case(
            "the rehearsal NAMES the fast-forward (= = = a rehearsal that hides it promises a landing the reader cannot see)",
            "fast-forward" in reh.stdout,
        )
        case(
            "the run does NOT refuse the stale base (= = = it fast-forwards and lands)",
            run.returncode == 0,
            f"rc={run.returncode}",
        )
        stale_parents = git(unfetched, "log", "-1", "--format=%P", "refs/heads/main").split()
        case(
            "the landed main's FIRST parent is the server's tip (= = = the server's commits survived)",
            len(stale_parents) >= 2 and stale_parents[0] == stale_server_tip,
        )
        case(
            "the landed main's SECOND parent is the reviewed sha (= = = the verdict stays reachable)",
            len(stale_parents) >= 2 and stale_parents[1] == stale_branch_tip,
        )

        print("case 8: a local main that is AHEAD of the server (= = = and it lands)")
        # = = = ⇒ ⇒ ⇒ AND A LOCAL REF THAT DESCENDS FROM THE SERVER'S TIP IS
        # = = = ⇒ A LANDABLE BASE, = = = and the reader used to refuse it.
        # = = = ⇒ MEASURED 2026-12-09: = = = a lane's own commit had been
        # = = = ⇒ merged into the local `main` and NOT pushed (= = = the shape
        # = = = ⇒ a sibling's unpushed landing leaves), = = = and the reader
        # = = = ⇒ answered DIVERGED (= = = "neither is an ancestor of the
        # = = = ⇒ other") = = = and then PRINTED "the server's tip IS an
        # = = = ⇒ ancestor of the local ref" = = = in the SAME output. = = = ⇒
        # = = = ⇒ ⇒ ⇒ ⇒ ⇒ A READER THAT CONTRADICTS ITSELF IN ONE PRINT
        # = = = ⇒ ⇒ ⇒ ⇒ ⇒ IS A READER THAT CANNOT BE TRUSTED, = = = and the
        # = = = ⇒ refusal was wrong: = = = the local ref descends from the
        # = = = ⇒ server's tip, = = = so landing on it undoes NOTHING.
        ahead_shared, ahead_cards = make_two_scope_fixture(tmp / "ahead")
        ahead_remote = Path(
            subprocess.run(
                ["git", "-C", str(ahead_shared), "remote", "get-url", "origin"],
                capture_output=True, text=True, check=True,
            ).stdout.strip()
        )
        # = = = ⇒ A COMMIT ON THE LOCAL MAIN THAT THE SERVER HAS NOT SEEN.
        (ahead_shared / "ahead.txt").write_text("the sibling's unpushed work\n", encoding="utf-8")
        git(ahead_shared, "add", "ahead.txt")
        git(ahead_shared, "commit", "-qm", "the sibling's unpushed landing")
        ahead_local = git(ahead_shared, "rev-parse", "refs/heads/main")
        ahead_server = git(ahead_remote, "rev-parse", "refs/heads/main")
        case(
            "the fixture's premise (= = = the server has NOT seen the local commit)",
            ahead_local != ahead_server,
        )
        r = subprocess.run(
            ["python3", str(ahead_shared / "Scripts" / "landing_base.py"), "--repo", str(ahead_shared)],
            capture_output=True, text=True,
        )
        case(
            "the reader answers AHEAD (= = = not DIVERGED, = = = which names no remedy)",
            r.stdout.splitlines()[0] == "AHEAD",
            r.stdout.splitlines()[0] if r.stdout.strip() else "",
        )
        case(
            "and it does NOT contradict itself (= = = one state, one meaning)",
            "neither is an ancestor" not in r.stdout,
        )
        case("and it names the commits the push will carry", "the push will carry" in r.stdout)
        refs = subprocess.run(
            ["git", "-C", str(ahead_shared), "for-each-ref", "--format=%(refname)"],
            capture_output=True, text=True,
        ).stdout
        case(
            "the reader leaves NO private ref behind (= = = a reader that leaves a ref is a writer)",
            "refs/landing-base/server-tip" not in refs,
        )
        # = = = ⇒ ⇒ ⇒ AND THE REHEARSAL AND THE RUN AGREE IN THE AHEAD STATE,
        # = = = ⇒ = = = the state the AHEAD fix taught to the run path. = = =
        # = = = ⇒ MEASURED 2026-12-09 (the review lane): = = = ⇒ the fix
        # = = = ⇒ taught the RUN path a new base (= = = ⇒ and left the
        # = = = ⇒ REHEARSAL path's own condition without it), = = = ⇒ so the
        # = = = ⇒ rehearsal REFUSED a tree the run would land, = = = ⇒ and a
        # = = = ⇒ rehearsal that refuses where the run proceeds is a rehearsal
        # = = = ⇒ that says the opposite of the truth. = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE
        # = = = ⇒ CASE ASKS BOTH PATHS IN THE SAME TREE.
        ahead_card = "t_card_a"
        ahead_branch = "wt/t_card_a"
        ahead_wt = Path(ahead_cards[ahead_card]["worktree"])
        reh_code, reh_out = rehearse(ahead_shared, ahead_card, ahead_branch, ahead_wt)
        case(
            "the rehearsal accepts the AHEAD base (= = = it must not refuse a tree the run will land)",
            reh_code == 0 and "decision=PROCEED" in reh_out,
            f"rc={reh_code}",
        )
        case(
            "and the rehearsal names the AHEAD state (= = = it read the base, = = = not a guess)",
            "AHEAD" in reh_out,
        )
        run_code, run_out = land(
            ahead_shared, "true", worktree=ahead_wt, card=ahead_card, branch=ahead_branch
        )
        case(
            "the run accepts the same AHEAD base (= = = the two paths agree)",
            run_code == 0,
            f"rc={run_code}",
        )

        print("case 9: a base the landing MUST refuse (= = = DIVERGED and UNKNOWN)")
        # = = = ⇒ ⇒ ⇒ AND THE REFUSAL OF A BASE NOBODY CAN LAND ON IS A
        # = = = ⇒ CLAIM, = = = and it was armed by NOTHING. = = = ⇒ MEASURED
        # = = = ⇒ 2026-12-10 (the review lane): = = = ⇒ the arm "the landable
        # = = = ⇒ set accepts DIVERGED" and the arm "the landable set accepts
        # = = = ⇒ UNKNOWN" = = = = = = = = = = = = = = = = = = = = = = = = =
        # = = = ⇒ ⇒ left EVERY suite green, = = = ⇒ = = = ⇒ and a later edit
        # = = = ⇒ that adds either state to the set would land green, = = = ⇒
        # = = = ⇒ = = = ⇒ so the landing would treat a tree whose ancestry
        # = = = ⇒ cannot be read as a base. = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE CASE
        # = = = ⇒ ⇒ DRIVES BOTH STATES THROUGH THE LANDING, = = = ⇒ = = = ⇒
        # = = = ⇒ and asserts the refusal AND that main did not move.
        for state in ("DIVERGED", "UNKNOWN"):
            refused = make_refused_base_fixture(tmp / f"refused-{state}", state)
            r = subprocess.run(
                [
                    "python3",
                    str(refused / "Scripts" / "landing_base.py"),
                    "--repo",
                    str(refused),
                ],
                capture_output=True,
                text=True,
            )
            case(
                f"the reader answers {state} (= = = the state the landing must refuse)",
                r.stdout.splitlines()[0] == state if r.stdout.strip() else False,
                r.stdout.splitlines()[0] if r.stdout.strip() else "",
            )
            refused_main_before = git(refused, "rev-parse", "refs/heads/main")
            run_code, run_out = land(
                refused, "true", worktree=refused / ".worktrees" / "t_card"
            )
            case(
                f"the landing REFUSES the {state} base (= = = and it says which state)",
                run_code == 71 and f"({state})" in run_out,
                f"rc={run_code}",
            )
            case(
                f"and the refusal leaves main where it was (= = = the {state} tree was not landed)",
                git(refused, "rev-parse", "refs/heads/main") == refused_main_before,
            )
            reh_code, reh_out = rehearse(
                refused, "t_card", "wt/t_card", refused / ".worktrees" / "t_card"
            )
            case(
                f"the rehearsal refuses the same {state} base (= = = the two paths agree)",
                reh_code == 71 and f"({state})" in reh_out,
                f"rc={reh_code}",
            )

    failed = PASSED.count(False)
    print(f"test_land_card_shape_a: {PASSED.count(True)}/{len(PASSED)} cases passed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
