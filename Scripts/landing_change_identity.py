#!/usr/bin/env python3
"""landing_change_identity.py = = = does the REPLAY carry the same CHANGE?

= = = WHY THIS EXISTS. = The landing may REPLAY the reviewed branch onto main
(= = = a rebase), = = and a replay REWRITES the reviewed sha: = = = the
house's own words are "a rebase rewrites the cited commit away, = = = so
`review_gate` can no longer find a review card naming it". = = = BUT THE
VERDICT ATTACHES TO THE CHANGE, = = = so the question the landing asks is
whether the replayed tip carries the SAME change (= = =
`review_gate.change_id`).

= = = AND THE ANSWER HAS THREE SHAPES, = = = and the landing reads all three:

- `SAME` = = = the replayed tip carries the same change (= = = the verdict
  governs it, = = = and the rebase path is safe).
- `DIFFERENT` = = = the replayed tip carries a DIFFERENT change (= = = no
  verdict governs it, = = = and the landing must take the shape that keeps the
  reviewed sha).
- `UNKNOWN` = = = the identity could not be read (= = = the reader is not
  there, = = = or it could not answer). = = = ⇒ ⇒ ⇒ ⇒ AND AN IDENTITY THAT
  CANNOT BE READ IS NOT AN IDENTITY THAT MATCHES: = = = = the landing treats
  it as DIFFERENT (= = = and keeps the reviewed sha), = = = because a landing
  that assumes the verdict survives is the shape of a check that cannot fail.

Usage:  python3 Scripts/landing_change_identity.py <reviewed> <replayed> <main>
Prints ONE word: SAME, = = = DIFFERENT, = = = or UNKNOWN.
"""
from __future__ import annotations

import os
import sys


def main(argv: list[str]) -> int:
    if len(argv) < 4:
        print("UNKNOWN")
        return 2
    reviewed, replayed, main_sha = argv[1], argv[2], argv[3]
    here = os.path.dirname(os.path.abspath(__file__))
    sys.path.insert(0, os.path.join(here, os.pardir, "Tools", "wenshu-devtool"))
    try:
        import review_gate
    except Exception:
        print("UNKNOWN")
        return 0
    # = = ⇒ ⇒ ⇒ ⇒ AND THE READER READS THE REPOSITORY THE CALLER NAMED, = =
    # = = ⇒ = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    # = = ⇒ MEASURED 2026-12-09: = = = = = = = = = = = = = = = = = = = = =
    # = = ⇒ `review_gate` runs its git commands WITHOUT a repository (= = =
    # = = ⇒ = = = = = = `git merge-base` with no `-C`), = = = = = = = = = =
    # = = ⇒ so they read the WORKING DIRECTORY's repository, = = = = = = = =
    # = = ⇒ = = = = = = = = = = = and the landing's own working directory is
    # = = ⇒ = = = = = = = = = = = = = = = not the repository's root (= = = =
    # = = ⇒ = = = = = = = = = = = = = = = the card's worktree). = = = = =
    # = = ⇒ = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE READER ANSWERED
    # = = ⇒ = = = = = = = = = = = = = = = "UNKNOWN" for a tree whose change
    # = = ⇒ = = = = = = = = = = = = = = = it could have read, = = = = = = =
    # = = ⇒ = = = = = = = = = = = = = = and an UNKNOWN identity is a
    # = = ⇒ = = = = = = = = = = = = = = REFUSAL. = = = = = = = = = = = = =
    # = = ⇒ = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE REPOSITORY IS
    # = = ⇒ = = = = = = = = = = = = = = PASSED IN, = = = = = = = = = = =
    # = = ⇒ = = = = = = = = = = = = = = and every git command runs THERE.
    repo = argv[4] if len(argv) > 4 else os.getcwd()
    if not os.path.isdir(os.path.join(repo, ".git")) and not os.path.isfile(
        os.path.join(repo, ".git")
    ):
        repo = os.path.dirname(here)
    previous = os.getcwd()
    try:
        os.chdir(repo)
        first = review_gate.change_id(reviewed, main_sha)
        second = review_gate.change_id(replayed, main_sha)
    except Exception:
        print("UNKNOWN")
        return 0
    finally:
        try:
            os.chdir(previous)
        except OSError:
            pass
    if first is None or second is None:
        print("UNKNOWN")
        return 0
    print("SAME" if first == second else "DIFFERENT")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
