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

THE THREE ANSWERS.
- `CURRENT`: the local `main` IS the server's tip (= the landing may use it).
- `STALE`: the local `main` is an ANCESTOR of the server's tip (= the server
  is ahead, so a rebase onto the local ref would UNDO the server's commits).
- `DIVERGED`: neither is an ancestor of the other (= the landing has no base).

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

    if _is_ancestor(repo, local, server):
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

    print("DIVERGED")
    print(f"server_tip: {server}")
    print(f"local_tip: {local}")
    print("neither is an ancestor of the other: the landing has no base")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
