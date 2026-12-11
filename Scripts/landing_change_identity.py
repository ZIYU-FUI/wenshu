#!/usr/bin/env python3
"""landing_change_identity.py = = = does the REPLAY carry the same CHANGE?

= = = WHY THIS EXISTS. = The landing may REPLAY the reviewed branch onto main
(= = = a rebase), = = = and a replay REWRITES the reviewed sha: = = = the
house's own words are "a rebase rewrites the cited commit away, = = = so
`review_gate` can no longer find a review card naming it". = = = BUT THE
VERDICT ATTACHES TO THE CHANGE, = = = so the question the landing asks is
whether the replayed tip carries the SAME change.

= = = AND THE ANSWER HAS THREE SHAPES, = = = and the landing reads all three:

- `SAME` = = = the replayed tip carries the same change (= = = the verdict
  governs it, = = and the rebase path is safe).
- `DIFFERENT` = = = the replayed tip carries a DIFFERENT change (= = = no
  verdict governs it, = = = and the landing must take the shape that keeps
  the reviewed sha).
- `UNKNOWN` = = = the identity could not be read (= = = the reader is not
  there, = = = or it could not answer). = = ⇒ ⇒ ⇒ ⇒ AND AN IDENTITY THAT
  CANNOT BE READ IS NOT AN IDENTITY THAT MATCHES: = = = = the landing treats
  it as DIFFERENT (= = = and keeps the reviewed sha), = = = because a landing
  that assumes the verdict survives is the shape of a check that cannot fail.

= = = HOW THE CHANGE IS MEASURED. = = = A range's change is the SEQUENCE of
its commits' changes, = = = and a replay rewrites every commit of the range
(= = = the same change lands on a different parent, = = = so the sha moves and
the commit's own diff is measured against a different tree). = = = So the two
sides are compared COMMIT BY COMMIT: = = = each side's own range (= = = from
where its branch left main) = = = is read in order, = = = and the two
sequences are equal exactly when the replay carried the change.

= = = AND MEASURED 2026-12-12, = = = against the real lanes and the real
script: = = = the WHOLE-RANGE comparison (= = = the two sides' diffs from
their own bases) = = = answers DIFFERENT for a replay that carried the lane's
change (= = = the reviewed side's base is the fork point and the replayed
side's base is main, = = = so the two diffs cover different windows, = = = and
main's own commits land inside one of them). = = = The COMMIT-BY-COMMIT
comparison answers SAME for that replay, = = = DIFFERENT for a replay that
dropped a commit out of the range, = = = and DIFFERENT for a replay that
altered one commit's content.

Usage:  python3 Scripts/landing_change_identity.py <reviewed> <replayed> <main>
Prints ONE word: SAME, = = = DIFFERENT, or UNKNOWN.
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
    # = = ⇒ = `git merge-base` with no `-C`), = = = = = = = = = = = = = =
    # = = ⇒ = so they read the WORKING DIRECTORY's repository, = = = = = =
    # = = ⇒ = = = = = = and the landing's own working directory is
    # = = ⇒ = = = = = = the card's worktree). = = = = = = = = = = = = = =
    # = = ⇒ = = = = = = = "UNKNOWN" for a tree whose change
    # = = ⇒ = = = = = = = it could have read, = = = = = = = = = = = = = =
    # = = ⇒ = = = = = = = and an UNKNOWN identity is a
    # = = ⇒ = = = = = = = REFUSAL. = = = = = = = = = = = = = = = = = = =
    # = = ⇒ = = = = = = = SO THE REPOSITORY IS
    # = = ⇒ = = = = = = = PASSED IN, = = = = = = = = = = = = = = = = = =
    # = = ⇒ and every git command runs THERE.
    repo = argv[4] if len(argv) > 4 else os.getcwd()
    if not os.path.isdir(os.path.join(repo, ".git")) and not os.path.isfile(
        os.path.join(repo, ".git")
    ):
        repo = os.path.dirname(here)
    previous = os.getcwd()
    try:
        os.chdir(repo)
        first = review_gate.commit_change_ids(reviewed, main_sha)
        second = review_gate.commit_change_ids(replayed, main_sha)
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
    # = = ⇒ ⇒ ⇒ ⇒ AND THE TWO SEQUENCES ARE EQUAL EXACTLY WHEN THE REPLAY
    # = = ⇒ = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    # = = ⇒ CARRIED THE CHANGE: = = = = = = = = = = = = = = = = = = = = = =
    # = = ⇒ a shorter sequence (= = = a commit dropped out of the range) = =
    # = = ⇒ = = = = = = and a different entry (= = = a commit's content
    # = = ⇒ = = = = = = altered) = = = both read DIFFERENT, = = = = = = = =
    # = = ⇒ and neither of them can pass for the change the verdict governs.
    print("SAME" if first == second else "DIFFERENT")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
