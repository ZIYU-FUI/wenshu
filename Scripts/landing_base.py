"""landing_base.py = = = what tree does a landing land ON?

WHY THIS EXISTS. `Scripts/land_card.sh` rebases a lane onto
`git rev-parse main`, and `main` is a LOCAL ref. MEASURED 2026-12-09 on
this repo: the local `main` sat 627 commits BEHIND the remote's tip, so a
landing that read it would rebase onto a tree the server had already left,
and then the compare-and-swap would move the local ref off the server's
history. => A LANDING MUST ASK THE SERVER, and the local ref is only a
claim about it.

THE SERVER'S ANSWER IS READ OVER `ls-remote`, not over the local tracking
ref: the tracking ref is updated BY the push, so it stays green while the
server is unreachable (= the house's own "an empty read-back is never
evidence of anything").

THE FOUR ANSWERS.
- `CURRENT`: the local `main` IS the server's tip (= the landing may use it).
- `STALE`: the local `main` is an ANCESTOR of the server's tip (= the server
  is ahead, so a rebase onto the local ref would UNDO the server's commits).
- `AHEAD`: the SERVER's tip is an ancestor of the local `main` (= the local
  ref carries commits the server has not seen, = = the state a sibling's
  unpushed landing leaves behind, = = and a landing may use it, = = because
  a rebase onto it does NOT undo the server's commits).
- `DIVERGED`: neither is an ancestor of the other (= the landing has no base).

= = = AND `AHEAD` WAS NOT A STATE, = = = and folding it into `DIVERGED` made
= = = this reader REFUSE a tree it could land. = = = MEASURED 2026-12-09: a
= = = lane's own commit had been merged into the local `main` and NOT pushed
= = = (= the shape a sibling's unpushed landing leaves), = = = the reader said
= = = `DIVERGED` (= = = "neither is an ancestor of the other"), = = = and then
= = = printed "the server's tip IS an ancestor of the local ref" = = = in the
= = = SAME output. = = = ⇒ ⇒ ⇒ ⇒ ⇒ A READER THAT CONTRADICTS ITSELF IN ONE
= = = ⇒ ⇒ ⇒ ⇒ ⇒ PRINT IS A READER THAT CANNOT BE TRUSTED, = = = and the
= = = refusal was wrong: = = = the local ref descends from the server's tip,
= = = so landing on it undoes NOTHING.

AND THE STALE CASE IS NOT FIXED HERE: moving a local ref is a write to a
checkout other sessions share, and this tool only READS.
"""
from __future__ import annotations

import argparse
import subprocess
import sys


def _git(repo: str, *args: str) -> str:
    proc = subprocess.run(
        ["git", "-C", repo, *args], capture_output=True, text=True, check=False
    )
    return proc.stdout.strip()


def _server_tip(repo: str, remote: str) -> str:
    """The SERVER's answer for `refs/heads/main`, read over `ls-remote`.

    NOT over the local tracking ref: = = = the tracking ref is updated BY the
    push, = = so it stays green while the server is unreachable
    (= = = the house's own "an empty read-back is never
    evidence of anything").
    """
    proc = subprocess.run(
        ["git", "-C", repo, "ls-remote", remote, "refs/heads/main"],
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        return ""
    line = proc.stdout.strip()
    if not line:
        return ""
    return line.split()[0]


def _has_object(repo: str, sha: str) -> bool:
    """Does this repository hold the object with this id?"""
    proc = subprocess.run(
        ["git", "-C", repo, "cat-file", "-e", f"{sha}^{{commit}}"],
        capture_output=True,
        text=True,
        check=False,
    )
    return proc.returncode == 0


def _fetch_object(repo: str, remote: str, sha: str) -> bool:
    """Bring the server's tip into this repository, so ancestry can be READ.

    WHY THIS EXISTS. The server's tip is read over `ls-remote`, and that
    sha is normally NOT a local object (the local repo has never fetched
    it). So `merge-base --is-ancestor` cannot answer the question at all
    (git says "not a valid object"), and the reader answered DIVERGED
    (the one state that means "this landing has no base") for a tree
    that is merely STALE.

    MEASURED 2026-12-09: the local `main` sat 627 commits BEHIND the
    server's tip, the server's tip was not a local object, and the reader
    printed DIVERGED with no way to fix it (the state that names NO
    remedy). => AND THE STATE THAT NAMES A REMEDY MUST BE THE STATE THE
    TREE IS IN.

    => SO THE OBJECT IS FETCHED FIRST, into a PRIVATE ref
    (`refs/landing-base/server-tip`, not `main`, and not the tracking
    ref), and the ancestry is read against that ref. => AND A FETCH THAT
    FAILS LEAVES NO ANSWER (UNKNOWN), because a tree whose ancestry
    cannot be read is not a tree the landing may claim to know. => AND
    THE PRIVATE REF IS REMOVED AFTERWARDS, because a reader that leaves
    a ref behind is a writer.
    """
    ref = "refs/landing-base/server-tip"
    proc = subprocess.run(
        ["git", "-C", repo, "fetch", "--quiet", remote, f"+{sha}:{ref}"],
        capture_output=True,
        text=True,
        check=False,
    )
    if proc.returncode != 0:
        subprocess.run(
            ["git", "-C", repo, "update-ref", "-d", ref],
            capture_output=True,
            text=True,
            check=False,
        )
        return False
    return True


def _is_ancestor(repo: str, ancestor: str, descendant: str) -> bool:
    proc = subprocess.run(
        ["git", "-C", repo, "merge-base", "--is-ancestor", ancestor, descendant],
        capture_output=True,
        text=True,
        check=False,
    )
    return proc.returncode == 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(
        description="What tree does a landing land on?"
    )
    parser.add_argument("--repo", default=".")
    parser.add_argument("--remote", default="origin")
    parser.add_argument("--local-ref", default="refs/heads/main")
    args = parser.parse_args(argv[1:])

    repo = args.repo
    local = _git(repo, "rev-parse", args.local_ref)
    if not local:
        print("UNKNOWN")
        return 2

    server = _server_tip(repo, args.remote)
    if not server:
        # = = = THE SERVER COULD NOT BE ASKED. = =         # = = An empty read-back is never evidence of anything,
        # = = so this tool does not fall back to the local ref
        # = = and call the answer CURRENT. = = =
        # = = ⇒ ⇒ ⇒ ⇒ THE LANDING MUST NOT GUESS.
        print("UNKNOWN")
        return 2

    if local == server:
        print("CURRENT")
        print(f"server_tip: {server}")
        return 0

    # = = = ⇒ ⇒ ⇒ ⇒ THE ANCESTRY IS READ AGAINST A LOCAL OBJECT, = = = = =
    # = = = because the server's tip is normally not one (= = = and an
    # = = = ancestry that cannot be read is not a "no"). = = = ⇒ ⇒ ⇒ ⇒ AND
    # = = = THE FETCH IS DONE ONCE, = = = = into the private ref, = = = = and
    # = = = = the ref is deleted again afterwards.
    fetched = False
    if _has_object(repo, server):
        fetched = True
    elif _fetch_object(repo, args.remote, server):
        fetched = True
    if not fetched:
        print("UNKNOWN")
        print(f"server_tip: {server}")
        print(f"local_tip: {local}")
        print(
            "the server's tip could not be fetched, so the ancestry cannot "
            "be read: a landing must not guess its base"
        )
        return 2

    try:
        stale = _is_ancestor(repo, local, server)
        ahead = (not stale) and _is_ancestor(repo, server, local)
    finally:
        subprocess.run(
            ["git", "-C", repo, "update-ref", "-d", "refs/landing-base/server-tip"],
            capture_output=True,
            text=True,
            check=False,
        )

    if stale:
        behind = _git(repo, "rev-list", "--count", f"{local}..{server}")
        print("STALE")
        print(f"server_tip: {server}")
        print(f"local_tip: {local}")
        print(f"behind: {behind}")
        print(
            "the local ref is an ancestor of the server's tip: "
            "a landing that rebases onto it would undo the server's commits"
        )
        print(f"fast_forward: git fetch {args.remote} main && git update-ref {args.local_ref} {server} {local}")
        return 0

    if ahead:
        # = = = THE LOCAL REF DESCENDS FROM THE SERVER'S TIP, = = = so a
        # = = = landing on it undoes NOTHING, = = = and the landing may use
        # = = = it. = = = AND THE PUSH WILL CARRY THE COMMITS THE SERVER HAS
        # = = = NOT SEEN, = = = so this reader NAMES THEM: = = = a push of
        # = = = `main` carries whatever `main` holds, = = = and the scope's
        # = = = own record has to name the siblings' commits it rides along
        # = = = with (= = = "maintenance of the shared server state, = = = not
        # = = = authorship").
        ahead_count = _git(repo, "rev-list", "--count", f"{server}..{local}")
        print("AHEAD")
        print(f"server_tip: {server}")
        print(f"local_tip: {local}")
        print(f"ahead: {ahead_count}")
        print(
            "the server's tip is an ancestor of the local ref: the local ref "
            "carries commits the server has not seen, and a landing on it "
            "undoes none of the server's commits (= so it may land)"
        )
        print(
            "the push will carry those commits: name them in the scope's own "
            "record (= = = a push of main carries whatever main holds)"
        )
        return 0

    print("DIVERGED")
    print(f"server_tip: {server}")
    print(f"local_tip: {local}")
    print("neither is an ancestor of the other: the landing has no base")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
