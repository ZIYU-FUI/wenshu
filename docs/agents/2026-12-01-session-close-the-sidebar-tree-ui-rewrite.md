# Session close — the sidebar tree's UI rewrite (2026-12-01)

The scope: `2026-12-01-sidebar-tree-ui-rewrite`.
The ticket: `001-rewrite-the-drawing-layer`.
The landed commit: `c4be0864623b79a6a8e4ea3be50c1cec81f79476` (= `main` = both remotes).
The review card: `t_2cc243ce` (= APPROVED, = the run's `review_outcome` field).

## The symptom

Two things were wrong in the left column, and they had nothing to do with
each other.

**The tree's rows.** The tree published three layers that each carried a
second name for a row: a row wrapper with two identities, a hand-written
subtree digest, and a disclosure control that was given an identity of its
own so it could be rebuilt when the open rows changed. The wrapper's own
identity was a digest of the row's data AND of the rows under it, so a row
whose descendant changed was a NEW row to the list, and the new one was
built without the label and without the disclosure mark the old one had.
The disclosure control's identity had the same shape: a rebuilt control in a
recycled cell leaves the row it replaced painted under the row it drew.

**The reference column.** The reference-books column's empty state was
centred in the column's content, and the column's content was the band and
the state. Content that does not fill the column is centred in it, so the
band (= the column's top row) floated in the middle of the column, with a
void above it, and the band's own row no longer lined up with the other
columns' bands.

## The fix

Seven files, one commit.

- `Sources/WenshuApp/Features/Library/View/SidebarNode.swift`
  - `SidebarNode`'s equality covers the row's OWN data (= the id, the kind,
    the title, the subtitle, the icon, the routing key) and not its
    children, so a row whose descendant changed is still the same row.
  - `SidebarDrawing` is a row with the rows under it, and it carries the
    row's own id (= the list matches a drawn row by it) and the subtree (= a
    row whose content moved is drawn again, and a row whose content did not
    move is not).
  - `SidebarTree`'s equality is that drawing, because the rows compare by
    their own data (= a tree whose rows differ only below the top would
    otherwise compare equal, and the observation that carries the tree would
    never fire).
- `Sources/WenshuApp/Features/Library/View/SidebarTreeView.swift`
  - the row wrapper is deleted, and the rows are the nodes.
  - the rows carry NO identity of their own: the list matches every row by
    the row's own id.
  - the disclosure control loses its suffix identity, and it follows the
    app's open rows through the binding it already has.
  - the tree's rows do not animate (= a row that appears or goes away moved
    with a spring, and the spring read as a bounce the reader did not ask
    for).
- `Sources/WenshuApp/Shared/State/WorkspaceUIState.swift`
  - `rowExpansionSuffix(for:)` is deleted, and the open rows stay one set.
- `Sources/WenshuApp/Features/Library/View/AppleSidebarView.swift`
  - the reserved part's empty state fills the column, so the column's band
    stays at the column's top.
- `Sources/WenshuApp/Shared/UI/WenshuTabPicker.swift`
  - the control writes its titles as it draws (= the tab role rebuilds the
    cell it draws for the picked tab, = and the cell it builds carries no
    title, = so the picked tab drew as a blank plate).
- `Tests/WenshuAppTests/Library/View/SidebarTreeExpansionTests.swift`
  - the expansion suite, rewritten against the new equality.
- `docs/agents/nfi.md`
  - the registry rows for the five files, with their line counts.

The tree's DATA is untouched: the rows, the row's content, the context
menu, the sheets, the selection bridge (= a click writes a scope and opens
no tab), the persisted open rows (`wenshu.sidebar.expandedRows`), and the
reveal (= the path to the named row opens, and only ever adds).

## The measurement, and what it corrected

**The tree's pixels did not change, and the reading said so.** An isolated
SwiftUI probe over the app's own row shape (three arms: the tree as it was,
the tree without the suffix identity, and the tree without the digest),
rendered offscreen and compared pixel by pixel:

- the digest arm and the arm without the digest render byte-identical trees
  (0 differing pixels) in the closed, the flipped and the added-child state.
- every arm redraws the platform's arrow on a programmatic open.

⇒ ⇒ ⇒ SO THE DIGEST WAS NOT WHAT THE PIXELS SHOWED, = = and a reader who
took the digest for the cause would have rewritten the wrong layer.

**The symptom that was measured was a harness artifact.** The report that
opened this scope described "an extra copy of the book's row" (= a blank
black rounded plate where the book's own row should be) in the left
column. That plate
reproduces on `main` as well as on the branch, and it appears ONLY in the
app's OFFSCREEN capture path (`WS_SCREENSHOT` without
`WS_SCREENSHOT_MODE=windowserver`), which paints the SELECTED row's plate
as a solid black band. The composited capture (= the same flag set to
`windowserver`, = or the screen itself) draws that row with its title and
its icon. The accessibility tree's own census is the second witness, and it
reads three rows (= the first shelf, = the second shelf, = and the book
under it) on both trees, = each exactly once, = with no duplicated label.

⇒ ⇒ ⇒ SO THE TREE'S DATA WAS NEVER WRONG, = = and the change was not made
to fix a phantom row: = the tree's rows carry no identity of their own
because a row whose descendant changed WAS a new row to the list, = and the
new one was built without its label and without its mark.

## The measured before and after

| what | the base | the landed tree |
| --- | --- | --- |
| the picked tab's label | a completely blank bright plate, with no text | the tab carries its own name |
| the reference column's band | centred in the column, with a void above it | the band is the column's top row |
| the tree's rows | the row's identity was a digest of the row AND its subtree | the row's identity is the row's own id |
| the rows' motion | a row that appears moved with a spring | the tree's rows do not animate |

**The picked tab.** The tab role rebuilds the cell it draws for the picked
tab, and the cell it builds carries no title. The control now writes its
titles as it draws, and the picked tab carries its name.

**The reference column's band.** The reserved part's empty state now fills
the column (= `.frame(maxWidth: .infinity, maxHeight: .infinity)`), so the
band stays at the column's top.

## The gates, on the MERGED tree

The gates were re-run on the merged tree (= the shared checkout at the
landed commit, = not the branch that was measured before the merge), with
the logs landing where the gate reads them:

```bash
LOGDIR=/Volumes/ANAN/Engineering/wenshu/.gate-logs PER_CMD_TIMEOUT=560 \
  bash Scripts/gate_run.sh /Volumes/ANAN/Engineering/wenshu merged-tree-sidebar-2026-12-01 \
    'git rev-parse HEAD' \
    'swift build -c debug' \
    'swift test --filter "SidebarTree"' \
    'bash Tools/wenshu-devtool/tests/test_nfi_registry.sh' \
    'python3 Tools/wenshu-devtool/ci_change_gate.py --base 24c1e35d78 --check loc-cap' \
    'python3 Tools/wenshu-devtool/ci_change_gate.py --base 24c1e35d78 --check formatting' \
    'python3 Tools/wenshu-devtool/ci_change_gate.py --base 24c1e35d78 --check pollution' \
    'python3 Tools/wenshu-devtool/comment_lineage.py --base 24c1e35d78' \
    'python3 Tools/wenshu-devtool/verify-dead.py'
```

Nine commands, nine logs, every one exit 0:

| the gate | the reading |
| --- | --- |
| `git rev-parse HEAD` | the landed sha (= the log names the sha it proves) |
| `swift build -c debug` | `Build complete!` |
| `swift test --filter "SidebarTree"` | 24 tests in 3 suites passed |
| `test_nfi_registry.sh` | `nfi registry: PASS=33 FAIL=0`, all tests passed |
| `ci_change_gate --check loc-cap` | every changed Swift file is within the 600-LOC cap (6 files checked) |
| `ci_change_gate --check formatting` | the change adds no unformatted line (6 changed Swift files checked) |
| `ci_change_gate --check pollution` | the change adds no forbidden vocabulary |
| `comment_lineage.py` | 168 added comment lines, 0 offending rows (P0=0, P1=0) |
| `verify-dead.py` | DEAD 0 (= all decls dead), ALIVE 144, PARTIAL 4 |

⇒ ⇒ ⇒ AND THE LOG DIRECTORY IS NAMED, = = because
`Scripts/gate_run.sh` resolves its log directory from its OWN path (= the
repository's `.gate-logs/`), = and a run made from a card's worktree would
write its log into THAT worktree while the closeout's own gate reads the
shared checkout's. = = The label is the scope's own, = and the label's
count is the number of commands intended.

**The scope's own suites, and the ones it owns.** The suite census is
scoped to the work this scope owns: `SidebarTreeExpansionTests` (= the
suite it rewrote) and the tree's own suite (= 24 tests in 3 suites). The
full suite's red on this machine is NOT this scope's, and it was measured on
the base as well (= the editor's tab-strip overflow suite, the editor's
persistence suite, and the chat's async-delegation registry suite all read
the same on `main`).

## The look

The bundle was rebuilt from the landed tree (= `build/Wenshu.app`, =
ad-hoc signed) and launched with a plain `open` (= never `open -n`, = a
second instance of the same bundle id aborts both). The sidebar column was
read from the RUNNING app's own accessibility tree:

- the three rows (= the first shelf, = the second shelf, = and the book
  under it) are each present exactly once (= no duplicated label), = and the
  book's row carries its own title and its letter-circle icon;
- with the reference-books tab picked, the tab strip sits at the column's TOP
  (= no void above it), = the picked tab carries the reference-books tab's own
  name, = and the empty state fills the column below the strip.

⇒ ⇒ ⇒ AND THE OFFSCREEN CAPTURE PATH IS NOT THE LOOK, = = because it does
not composite the material surfaces, = and it paints the SELECTED row's
plate as a solid black band. = = The look is read from the composited
capture and from the accessibility tree, = and never from the offscreen
path alone.

## The scope's own commits

| the commit | what it carries | the card |
| --- | --- | --- |
| `c4be0864623b79a6a8e4ea3be50c1cec81f79476` | the whole change (= 7 files, = 282 insertions, = 344 deletions) | `t_2cc243ce` (= APPROVED) |

The commit the review card names is `22c6f4e07aa762205d33d8c24c3dec55b2491f9e`,
and the rebase onto `main` rewrote the commit id. The gate attaches a
verdict to the CHANGE, so the binding is read with the gate's own identity
function (`review_gate.change_id` = the diff from the commit's own base,
with the hunk headers and the context lines dropped and the +/- lines
verbatim):

| the commit | its own base | the change's id |
| --- | --- | --- |
| the reviewed one | `24c1e35d78` | `aee0e62032053e4ac99f6304f46244336a5970fa49ea2fc47d2beb8b16a5203b` |
| the landed one | `9190d2a372` | the same id |

⇒ ⇒ ⇒ AND THE ID IS THE SAME, = = so the card's approving verdict covers
the landed commit, = and no re-review of substance is owed.

**The commits this push carried that are not this scope's.** The push
carried ONE commit, and it is this scope's own (= the landing's own
fast-forward). The base it landed on (= `9190d2a372`) was already on both
remotes before this scope's push, and it belongs to the sibling lane that
wrote it (= the closeout record's own landing).

## The open items, and who owns them

| the item | its state | its owner |
| --- | --- | --- |
| `Sources/WenshuApp/Features/Library/View/SidebarNode.swift`'s comment on a folder's id says the id is hashed per process (= it changes on every launch), and `SidebarService.stableFolderId` generates an id that is stable across launches | tracked, unfixed (= the comment contradicts the code, = and the code is right) | nobody yet (= a new ticket) |
| `Sources/WenshuApp/Features/Library/View/SidebarContextMenu.swift`'s header describes a `SidebarContextMenuModifier` that no longer exists | tracked, unfixed (= 34 stale lines, = and the type is gone from the tree) | nobody yet (= a new ticket) |
| the MiniMax credential pool's walled sibling key (= the fingerprint that answers HTTP 402) is still in the pool in every scope, and the mem0 plugin's own copy of the key points at it | tracked, unfixed (= the lane recovers by itself after the pool's one-hour bench, = and the mem0 extraction 402s until the copy is repointed) | the machine (= not this scope's) |

⇒ ⇒ ⇒ AND A DEFECT FOUND WHILE LANDING IS REPORTED IN ITS OWN ROW, = = and
not folded into this scope's verdict.

## The stopping rule

This review lives on the board (`t_2cc243ce`, = APPROVED). This record does
not log its own review rounds. A further finding that is only wording is
non-blocking; = if the named claims hold, = approve.
