# The landing lands the approved lanes

**Scope**: `2026-12-11-landing-the-approved-lanes`
**Closed**: 2026-12-12

## The symptom

Two lanes were approved by the review lane and could not land. The landing
asked its identity judge whether the replayed branch tip still carried the
reviewed change, and the judge answered `DIFFERENT` for both. The landing
refused them (`rc 32`, `THE_REPLAY_CHANGED_THE_CHANGE`), so `main` never
moved and nothing landed. The lanes' own ROWS were byte-identical between the
reviewed tip and the landing's own merge (2 of 2 for the flow lane, 5 of 5 for
the land lane); `docs/agents/nfi.md` as a FILE differs, because `main`'s own
commits moved that shared registry (= = it is the one file every lane
touches), and the verdict had already been earned.

## The root cause

Two defects, both in the landing tool, and neither of them in the lanes.

1. **The judge compared two windows.** The judge asked for the identity of the
   reviewed sha and of the replayed tip, and the reader behind it derives each
   side's base from `merge_base(main, sha)`. The reviewed side's base was the
   fork point the lane left `main` at; the replayed side's base was `main`
   itself. Two windows cover two different sets of commits, so the same change
   was diffed twice against different trees and read `DIFFERENT` every time.
   Measured in a throwaway clone against the real script: the old judge reads
   `DIFFERENT` on a faithful replay of the flow lane, and the new judge reads
   `SAME` on the same pair.

2. **The merge commit's subject failed CI.** The shape-A merge wrote
   `merge <branch> into main`. CI's own `lint-commits` job skips a subject
   only when it matches `^Merge` and otherwise requires one of nine
   conventional prefixes; the subject matched neither, and the merge commit
   sits at the tip, so every landing would have turned the job red.

## The fix

- The judge reads each side's range COMMIT BY COMMIT, so the two sequences
  are compared commit for commit and a replay that carried the change reads
  `SAME`. A file that git merges by KEY (the nervous-file registry) has its
  rows read WITHOUT their place, because a row's identity is its key and the
  merge driver moves rows; every other file keeps its rows in order, because
  there the place of a line IS the meaning.
- The shape-A merge writes git's own merge subject, `Merge branch '<branch>'
  into main`, which the CI job's own rule skips.

## What was measured, before and after

| reading | before | after |
| --- | --- | --- |
| the landing of the flow lane | refused (`rc 32`, `THE_REPLAY_CHANGED_THE_CHANGE`) | landed (`3c782fa07c68`) |
| the landing of the land lane | refused (`rc 32`, `THE_REPLAY_CHANGED_THE_CHANGE`) | landed (`8bd9543ebb0e`) |
| the judge on a faithful replay of the flow lane | `DIFFERENT` | `SAME` (26 commits, all equal) |
| the judge on a replay that dropped a foreign merge out of the range | `DIFFERENT` | `DIFFERENT` (26 against 18) |
| the judge on a replay that altered one commit | `DIFFERENT` | `DIFFERENT` (26 against 26, one differing) |
| the judge on a replay that carried an extra commit | `DIFFERENT` | `DIFFERENT` (26 against 30) |
| the shape-A merge's subject against CI's own `lint-commits` rule | `Bad commit subject` (rc 1) | `Commit message format check passed` (rc 0) |
| the reviewed sha's reachability from `main` after the landing | — | the merge's second parent IS the reviewed sha |

The order was measured, not reasoned: the flow lane lands first, and the ORDER
is what the PRE-FIX judge needed (= = the whole-range comparison read
`DIFFERENT` before the flow lane landed and `SAME` after it). The fixed judge
answers `SAME` in EITHER order, so the fix (= = and not the order) is what let
the land lane land.

## The tests

- `Tools/wenshu-devtool/tests/test_landing_change_identity.py` (new): the
  judge's own cases, built from the house's own registry, merge driver and
  attributes, and built so the two sides' windows DISAGREE (= the whole-range
  comparison reads `DIFFERENT` on it) = so the suite holds the fix up rather
  than the fixture.
- The suite is armed against the shape it holds: with the whole-range
  comparison put back it goes red at 6/8, and with the keyed rows read in
  place it goes red at 6/8 as well.
- The four landing suites (`test_land_card_shape_a.py` 49/49, `..._cas.py`,
  `..._gate_target.py`, `..._registry_kept.py`) stay green.
- The house battery (`pre_review_gate.py`) is green on the tree under review
  and on the merged tree.

## The open items

Named here, not fixed here (= adjacent, not causal).

- The flow scope's row `009`: its branch is gone from the repository, and its
  deliverable's successor is in the trunk this scope lands.
- The model-contract scope's four unnamed rows, and its uncommitted `004` work
  in `.worktrees/model-contract-x4d`.
- The shared checkout's staged set and the three edits on top of it (= another
  lane's parked state).
- `old-origin` (GitHub): `main` carries its tip (= = `git merge-base
  --is-ancestor old-origin/main main` exits 0). The count behind it was 7 at
  the scope's window (= = `main` = `f1df7357c9ab`, measured 2026-12-11
  18:30), and it is re-measured with `git rev-list --count
  old-origin/main..main`.
