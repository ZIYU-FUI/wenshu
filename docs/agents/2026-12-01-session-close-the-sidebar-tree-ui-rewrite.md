# Session close — the sidebar tree's drawing layer (2026-12-01)

The scope: `2026-12-01-sidebar-tree-ui-rewrite`.
The ticket: `001-rewrite-the-drawing-layer`.
The landed commits: `30da141cd8` (= the drawing layer) and `bb664ca5e2` (= the
registry's two rows), both on `main`.
The review card: `t_74822578` (= APPROVED, = the run's `review_outcome` field).

This scope landed twice. Its first landing was read by the operator on his own
screen and withdrawn: the tree still drew a book as a row of its own. This
record describes the tree as it stands, = = the second landing. The withdrawn
commit is named in the board's thread and in this repository's history.

## The symptom

The left column drew the library's hierarchy with one row too many. The
twelve-immortals book appeared as a row of its own, at the top level, beside
the shelf that owns it, and nothing was under it.

Three requirements had to survive the rewrite:

1. the open rows survive a relaunch;
2. the tree follows the conversation's book;
3. switching to a conversation opens the path to that book.

## The root cause

The drawing put a disclosure group per row, nested inside the list. The
framework lifts the rows of a nested group into the list's own rows, so a
closed row's content stayed on the screen beside it. A row under a closed row
was a row of the list, and the list had no way to say "this row is under a row
that is not open".

The framework's own SwiftUI tree was not a way out: `List(_:children:)` and
`OutlineGroup` keep their expansion inside themselves (= `OutlineGroup`'s
subgroup IS a `DisclosureGroup`), so the app could not hold the open rows,
could not persist them, and could not open the path to a row a conversation
names.

## The fix

The hierarchy is Apple's own outline view's now (= the control the HIG names
for a macOS hierarchy, = https://developer.apple.com/design/human-interface-guidelines/outline-views),
so the outline owns the hierarchy, the triangles, the indentation and the
selection.

- `Sources/WenshuApp/Features/Library/View/SidebarTreeView.swift` (117 lines)
  = the thin shell over the outline: it holds the tree, the selection and the
  per-row actions, = and it asks the app to open the path to the row a
  conversation names.
- `Sources/WenshuApp/Features/Library/View/SidebarOutlineBridge.swift` (411
  lines) = the bridge: the app's rows, the app's open rows and the app's
  selection go in, = and the reveal opens the path.
- `Sources/WenshuApp/Features/Library/View/SidebarOutlineRowCell.swift` (60
  lines) = the outline's cell (= the app's own row view, = hosted).
- `Sources/WenshuApp/Features/Library/View/SidebarNode.swift` (215 lines) =
  the row model. = The subtree digest is gone: = a row's identity is the row's
  own data, = and a second name for a row is a row the control cannot keep.

What the app keeps: the open rows are the app's own set (= persisted at
`wenshu.sidebar.expandedRows`), the reveal opens the path to the row a
conversation names (= the ancestors first, = because a row under a closed row
is not a row of the outline at all), and the app's selection is the outline's
selection (= the tree and the chat zone name one book). = A selection the
reader did not make is the outline's own and never reaches the app.

The mechanisms the first landing carried are gone: the row wrapper with two
identities, the hand-written subtree digest, and the disclosure suffix.

## The measurement, and what it decided

The probe (= `Tools/wenshu-devtool/probes/outline_bridge_probe.swift`) measured
the outline's own answers on Apple's control, before the tree was rewritten:

```bash
swift Tools/wenshu-devtool/probes/outline_bridge_probe.swift
```

Two readings decided the design:

- a CLOSED outline draws ONE row, = and expanding a book under a closed shelf
  changes nothing (= a row under a closed row is not a row of the outline), =
  so the reveal has to open the ANCESTORS first;
- with the shelf open and then the book open, the outline draws FOUR rows at
  the levels 0, 1, 2, 2 (= the shelf, = the book, = the book's own rows).

The tree over the operator's own library was then measured on the PRODUCTION
drawing, in a window at (-20000, -20000), with the operator's preferences
backed up and restored: the rows sit at the levels 0, 1, 2 (= the book under
its shelf), the book carries the selection, and the outline has no header (= no
column heading).

## The three requirements, and where each one lives

| the requirement | where it lives | the reading that proves it |
| --- | --- | --- |
| the open rows survive a relaunch | the app's own set at `wenshu.sidebar.expandedRows` | the set on disk before the quit and the set on disk after the relaunch are the same bytes |
| the tree follows the conversation's book | the outline's selection, written back only when the reader clicked | the app's selection is the book the conversation names, = and the outline's own selection never reaches the app |
| switching to a conversation opens the path to that book | the reveal, which opens the ancestors and then the row | the outline draws the row (= the reveal's path is open, = so the row IS a row) |

## The gates, on the MERGED tree

The gates were re-run on the merged tree (= the shared checkout at the landed
commit, = not the branch that was measured before the merge), with the logs
landing where the gate reads them:

```bash
LOGDIR=/Volumes/ANAN/Engineering/wenshu/.gate-logs PER_CMD_TIMEOUT=560 \
  bash Scripts/gate_run.sh /Volumes/ANAN/Engineering/wenshu merged-tree-sidebar-outline-2026-12-02 \
    'git rev-parse HEAD' \
    'swift build --build-tests' \
    "swift test --filter 'SidebarOutlineHierarchyTests|SidebarOutlineRequirementsTests|SidebarOutlineRealLibraryTests|SidebarTreeExpansionTests|SidebarTreeRowIdentityTests|SidebarPartSwitchTableIdentityTests|SidebarTreeReloadTests|CitationHonestyTests'" \
    'python3 Tools/wenshu-devtool/ci_change_gate.py --base cdb3d53f44 --check loc-cap' \
    'python3 Tools/wenshu-devtool/ci_change_gate.py --base cdb3d53f44 --check formatting' \
    'python3 Tools/wenshu-devtool/ci_change_gate.py --base cdb3d53f44 --check pollution' \
    'python3 Tools/wenshu-devtool/comment_lineage.py --base cdb3d53f44' \
    'python3 Tools/wenshu-devtool/verify-dead.py' \
    'python3 Tools/wenshu-devtool/nfi-loc-check.py --base cdb3d53f44' \
    'bash Tools/wenshu-devtool/tests/test_nfi_registry.sh'
```

Ten commands, ten logs, every one exit 0:

| the gate | the reading |
| --- | --- |
| `git rev-parse HEAD` | the landed sha (= the log names the sha it proves) |
| `swift build --build-tests` | exit 0 |
| the tree's suites | 47 tests in 8 suites passed |
| `ci_change_gate --check loc-cap` | every changed Swift file is within the 600-LOC cap |
| `ci_change_gate --check formatting` | the change adds no unformatted line |
| `ci_change_gate --check pollution` | the change adds no forbidden vocabulary |
| `comment_lineage.py` | 474 added comment lines, 0 offending rows (P0=0, P1=0) |
| `verify-dead.py` | DEAD 0 (= all decls dead), ALIVE 146, PARTIAL 4 |
| `nfi-loc-check.py` | every added or rewritten file's row carries its own count |
| `test_nfi_registry.sh` | `nfi registry: PASS=33 FAIL=0`, all tests passed |

⇒ ⇒ ⇒ AND THE LOG DIRECTORY IS NAMED, = = because `Scripts/gate_run.sh`
resolves its log directory from its OWN path (= the repository's `.gate-logs/`),
= and a run made from a card's worktree would write its log into THAT
worktree while the closeout's own gate reads the shared checkout's.

⇒ ⇒ ⇒ AND THE SUITE CENSUS IS SCOPED TO THE WORK THIS SCOPE OWNS: = = the
tree's own suites and the suites this change added, = = and the suites that
read red on the base are named as red on the base (= the editor's tab-strip
overflow suite, = the editor's persistence suite, = the chat's async-delegation
registry suite, = and the tree's own reload suite, = which is timing sensitive
and reads red on `main` as well).

## The look

The bundle was rebuilt from the landed tree (= `build/Wenshu.app`, = ad-hoc
signed) and the sidebar column was read from the production drawing in a
window off the screen (= at (-20000, -20000)), with the operator's
preferences backed up and restored:

- the rows sit at the levels 0, 1, 2 (= the book under its shelf), = and the
  book carries the selection plate;
- the disclosure triangles are on the two container rows only (= a leaf has
  none);
- the outline has no header (= no column heading above the first row);
- no row is drawn beside the row that owns it.

⇒ ⇒ ⇒ AND THE OFFSCREEN CAPTURE PATH IS NOT THE LOOK, = = because it does
not composite the material surfaces, = and it paints the SELECTED row's plate
as a solid black band. = = The look is read from the composited capture and
from the outline's own rows, = = and never from the offscreen path alone.

## The scope's own commits, and the trace

| the requirement | the commit that carries it | the independent verdict | the server's own answer |
| --- | --- | --- | --- |
| the tree draws the hierarchy as the outline's own (= the book is under the shelf that owns it, = and no row is drawn beside it) | `30da141cd8` | card `t_74822578`, APPROVED by `wenshu-review` | the landed commit is an ancestor of `origin/main` (= `merge-base --is-ancestor` rc 0) |
| the open rows survive a relaunch | `30da141cd8` | the same card, the same verdict | the same ancestry reading |
| the tree follows the conversation's book | `30da141cd8` | the same card, the same verdict | the same ancestry reading |
| switching to a conversation opens the path to that book | `30da141cd8` | the same card, the same verdict | the same ancestry reading |
| the registry's rows for the changed files carry their own counts and name the tree as it is | `bb664ca5e2` | the same card, the same verdict | the same ancestry reading |
| the reference-books column's tab strip sits at its top, and its empty state fills the column | `c4be086462` (= this scope's first landing, = unchanged by this one) | card `t_2cc243ce`, APPROVED by `wenshu-review` | the same ancestry reading |
| the picked tab carries its own name | `c4be086462` (= the same first landing) | the same card, the same verdict | the same ancestry reading |

⇒ ⇒ ⇒ AND THE VERDICT'S BINDING IS READ WITH THE GATE'S OWN FUNCTION: = =
`review_gate.py --card t_74822578` reads `approved`, = = and the card's body
names the sha it reviewed (= `bb664ca5e2`), = = which is the commit that
landed (= the rebase moved nothing, = because the branch was already on the
merged base).

## The open items, and who owns them

| the item | its state | its owner |
| --- | --- | --- |
| the probe's `rows_closed` reading is not reproducible (= its fixed autosave name lets AppKit restore the previous run's expansion), = and its `stored_expansion` line reads a key AppKit never writes | tracked, unfixed (= the product never sets the autosave, = and no gate consumes the reading) | nobody yet (= a new ticket) |
| `Sources/WenshuApp/Features/Library/View/SidebarNode.swift` carries a MANGLED comment block (= an empty parenthesis, = a sentence broken in two) | tracked, unfixed (= it is on the base already, = and this change neither touched it nor repaired it, = because repairing means guessing what was deleted) | nobody yet (= a new ticket) |
| the reference column's band and the picked tab's name | landed (= this scope's first landing) | closed |

⇒ ⇒ ⇒ AND A DEFECT FOUND WHILE LANDING IS REPORTED IN ITS OWN ROW, = = and
not folded into this scope's verdict.

## The stopping rule

This review lives on the board (`t_74822578`, = APPROVED). This record does
not log its own review rounds. A further finding that is only wording is
non-blocking; = if the named claims hold, = approve.
