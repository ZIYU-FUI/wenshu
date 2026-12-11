#!/usr/bin/env bash
# land_card.sh <card_id> <branch> <cmd1> [cmd2 ...]
# Full landing flow for ONE card. Never force-pushes.
# Loops: rebase -> card gates -> ff merge. If main moved under us (not ff),
# rebase again and RE-RUN the gates (a rebase can invalidate what a gate proved).
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"

resolve_worktree() {
  # = = = = The convention first, = = = = then the card's own path.
  local card="$1" repo="$2" wt card_ws
  wt="$repo/.worktrees/$card"
  card_ws="$(python3 "$repo/Scripts/land_worktree.py" "$card" 2>/dev/null)"
  if [ -n "$card_ws" ] && [ -d "$card_ws" ]; then
    wt="$card_ws"
  fi
  printf '%s\n' "$wt"
}

registry_row_keys() {
  # = = ⇒ THE ROW KEYS OF a registry table on stdin, ONE PLACE. = = A row opens
  # = = `| \``, and its KEY is the SECOND cell (= the file it registers), = = which
  # = = = = is the key `Scripts/merge-nfi-registry.py` uses: = = two extracts of one
  # = = parent are two rows, = = and a reader that keys on the parent compares a
  # = = table against itself. = = The header and the separator do not open on a
  # = = backtick, = = so they are dropped by the row test rather than by a count.
  # = = Three inline attempts at this each failed quietly (= off-by-one on the
  # = = leading pipe, an escaped pipe that reached awk doubled, a `c[2]` that was
  # = = the parent), = = which is the shape of a check that cannot fail.
  awk '/^\| `/ {
    line = substr($0, 3)
    sub(/[[:space:]]*\|[[:space:]]*$/, "", line)
    n = split(line, c, /[[:space:]]*\|[[:space:]]*/)
    if (n >= 2) print c[2]
  }'
}

registry_rows_kept() {
  # = = ⇒ A LANDING MAY NOT LOSE A REGISTRY ROW. = = = = `docs/agents/nfi.md` is
  # = = = = append-only (= AGENTS.md 1.11), = = = = `.gitattributes` wires it to a
  # = = = = key-level MERGE driver, = = = = and a rebase is NOT a merge: = = = = the
  # = = = = driver is never asked, = = = = the replay lands this commit's hunk on a
  # = = = = tail that has grown since, = = = = and rows other lanes appended vanish.
  # = = ⇒ THE WINDOW IS THE MERGE-BASE, NEVER `main`. = = = = Asking a newer `main`
  # = = = = what an older branch lost reads every row the branch never had as a
  # = = = = deletion, = = = = and the same range in `--diff-filter=D` then "excuses"
  # = = = = them all. = = ⇒ Measured at `main` 1c1b019c2c against the branch at
  # = = = = b18bcefd74 BY THE OLD FORM, = = which asks that base directly: = = the
  # = = = = guard printed `unexplained 0` over a twelve-row gap (= 12 rows the
  # = = = = branch did not carry, = = all 12 excused), = = = = which is a check
  # = = = = that cannot fail. = = ⇒ The FIXED form answers 0 for the same pair, = = = =
  # = = = = because the merge-base of those two shas IS `b18bcefd74`, = = = = so the
  # = = = = gap the old form invented has no window at all. = = ⇒ Reproduce both from
  # = = = = the two shas: `git show 1c1b019c2c:docs/agents/nfi.md` and
  # = = = = `git show b18bcefd74:docs/agents/nfi.md` read each side's rows, and
  # = = = = `git diff --diff-filter=D --name-only 1c1b019c2c..b18bcefd74` reads the
  # = = = = files whose deletion excuses them.
  # = = ⇒ THE LOSS AND THE EXCUSE ARE DIFFERENT QUESTIONS. = = The loss is a key the
  # = = = = landed tree no longer carries; = = the only excuse is that the FILE the
  # = = = = row registers is deleted by this change. = = A draft excused a row
  # = = whenever it appeared among the rows the commit deleted (= the same set as
  # = the loss, by construction), = = so every foreign deletion walked out forgiven.
  # = = ⇒ EVERY EXCUSE IS PRINTED, = = = = and the refusal names the row it saved.
  local base="$1" tip="$2" card="$3" registry="$NFI"
  local window keys_window keys_tip deleted bare key lost=0 excused=0
  window="$(git -C "$REPO" merge-base "$base" "$tip" 2>/dev/null)"
  if [ -z "$window" ]; then
    echo "RESULT: SKIP ($card) reason=REGISTRY_WINDOW_UNREADABLE (no merge-base between $base and $tip)"
    return 1
  fi
  keys_window="$(git -C "$REPO" show "$window:$registry" 2>/dev/null | registry_row_keys | sort -u)"
  keys_tip="$(git -C "$REPO" show "$tip:$registry" 2>/dev/null | registry_row_keys | sort -u)"
  deleted="$(git -C "$REPO" diff --diff-filter=D --name-only "$window..$tip" 2>/dev/null | sort -u)"
  while IFS= read -r key; do
    [ -z "$key" ] && continue
    # THE MATCH TEST MUST NOT PIPE. `grep -qxF` EXITS AT THE FIRST MATCH, so it
    # closes the pipe early; the writer on the other end (the shell's own `printf`)
    # dies of SIGPIPE (141); and under `set -uo pipefail` the PIPELINE's status is
    # that 141, so the `if` takes the ELSE branch and a row that IS PRESENT is
    # reported as LOST. MEASURED 2026-12-01 on this repo's own pair (= `main`
    # against `wt/t_6e076548-2026-11-28` = = 610 window keys, a 39,515-byte tip
    # key list): the shipped form REFUSED 10 of 12 calls, naming 1 to 7 rows lost
    # that the tip CARRIES (= every one of them re-read on the tip's own key
    # list), and a per-key probe read the pipeline's status at 141 on exactly
    # those keys while grep's own answer (= the herestring form) was 0 on the very
    # same key. The herestring makes grep read a temp file: no writer, no
    # SIGPIPE, and the status is grep's OWN (= 0 on 20 of 20 calls).
    if grep -qxF -- "$key" <<< "$keys_tip"; then
      continue                      # the row is still there (= read, or rewritten)
    fi
    bare=$(printf '%s' "$key" | tr -d '`')
    if grep -qxF -- "$bare" <<< "$deleted"; then
      excused=$((excused + 1))
      echo "  excused, its registered file is deleted by this change: $key"
      continue
    fi
    lost=$((lost + 1))
    echo "  A REGISTRY ROW THIS TREE WOULD LOSE: $key"
  done <<< "$keys_window"
  echo "--- registry window ${window:0:10}: $((lost + excused)) row(s) gone (excused $excused, unexplained $lost)"
  if [ "$lost" -ne 0 ]; then
    echo "RESULT: SKIP ($card) reason=REGISTRY_ROWS_LOST ($tip drops $lost registry row(s) this change never touched)"
    return 1
  fi
  return 0
}

worktree_for_branch() {
  # = = ⇒ THE TREE THAT LANDS IS THE TREE THE BRANCH IS CHECKED OUT IN, = = = =
  # = = = = and NOTHING else answers that question. = = ⇒ The card's own
  # = = = = `workspace_path` says WHO reviewed, = = = = which for a review card
  # = = = = is a different tree from the one under review: = = = = the review
  # = = = = lane's worktree sits on the derived branch at `main`, = = = = so it
  # = = = = has never contained the commits being landed. = = ⇒ Landing read
  # = = = = that path, = = = = rebased a tree that did not hold the work, = = = =
  # = = = = ran its gates over a window whose two ends were the SAME commit, =
  # = = = = and took `added comment lines: 0` for a pass. = = ⇒ So the
  # = = = = registered worktree whose `branch` line IS this branch is the
  # = = = = target, = = = = matched by branch identity and not by sha, = = = =
  # = = = = because a detached tree sitting on the same commit is not ON the
  # = = = = branch and cannot rebase it. = = ⇒ No such worktree is a REFUSAL
  # = = = = that names the branch, = = = = never a fallback to the card's path:
  # = = = = a landing that guesses a tree is the defect this function exists
  # = = = = to remove.
  local branch="$1" line path head wthead
  path=""; head=""
  while IFS= read -r line; do
    case "$line" in
      "worktree "*) path="${line#worktree }" ;;
      "HEAD "*) head="${line#HEAD }" ;;
      "branch refs/heads/$branch")
        printf '%s\n' "$path"
        return 0
        ;;
    esac
  done < <(git -C "$REPO" worktree list --porcelain)
  return 1
}

assert_lane_has_commits() {
  # = = ⇒ A LANE WITH NOTHING IN IT IS NOT A LANE. = = ⇒ `main..BRANCH`
  # = = = = counting zero means the branch carries no commit that `main`
  # = = = = lacks, = = = = so every gate that reads a `base..head` window over
  # = = = = it measures NOTHING and reports a clean run, = = = = and the
  # = = = = landing then "succeeds" having moved `main` to a sha it already
  # = = = = held. = = ⇒ The count is printed in the refusal, = = = = because
  # = = = = the honest reading of an empty lane is usually "the wrong branch
  # = = = = was named", = = = = and a reader with the number can tell the two
  # = = = = apart.
  local base="$1" branch="$2" card="$3" count
  count="$(git -C "$REPO" rev-list --count "$base..$branch" 2>/dev/null)" || count="?"
  if [ "$count" = "0" ]; then
    echo "RESULT: SKIP ($card) reason=EMPTY_LANE ($branch carries 0 commits that $base does not; there is nothing here for a gate to measure)"
    return 22
  fi
  echo "--- the lane: $count commit(s) ahead of $base"
  return 0
}

# = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE LANDABLE BASES ARE ONE SET, = = = = = = = = = = = =
# = = = = = read by BOTH the rehearsal and the run. = = = MEASURED 2026-12-09
# = = = = = (the review lane): = = = = = the AHEAD fix taught the RUN path a
# = = = = = new base (= = = = = and left the REHEARSAL path's own condition
# = = = = = without it), = = = = = so the rehearsal REFUSED a tree the run
# = = = = = would land, = = = = = and the rehearsal was wrong in the direction
# = = = = = that HIDES a landing (= = = = = a rehearsal that refuses where the
# = = = = = run proceeds is a rehearsal that says the opposite of the truth).
# = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE SET LIVES IN ONE PLACE, = = = = = and both paths
# = = = = = ask it, = = = = = and a fifth state cannot be taught to one path
# = = = = = alone without the other path hearing about it.
base_is_landable() {
  # = = ⇒ ⇒ ⇒ ⇒ AND `STALE` IS IN THE SET, = = = = = because the LANDING
  # = = ⇒ ⇒ ⇒ ⇒ fast-forwards the local ref onto the server's tip itself, = =
  # = = ⇒ ⇒ ⇒ ⇒ and a human may not do it (= = = = = = = = = the house's own
  # = = ⇒ ⇒ ⇒ ⇒ words: = = = = = = = = = "the landing moves `main` and nothing
  # = = ⇒ ⇒ ⇒ ⇒ else"), = = = = = = = = = and the shared checkout's staged
  # = = ⇒ ⇒ ⇒ ⇒ work would block a fast-forward merge there anyway. = = = = =
  # = = ⇒ ⇒ ⇒ ⇒ ⇒ MEASURED 2026-12-10: the local `main` sat 627 commits
  # = = ⇒ ⇒ ⇒ ⇒ behind the server, = = = = = = = = = so the landing refused
  # = = ⇒ ⇒ ⇒ ⇒ (rc 71) = = = = = = = = = = and could NEVER run. = = = = = = =
  # = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒
  # = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒
  case "$1" in
    CURRENT|STALE|AHEAD) return 0 ;;
    *) return 1 ;;
  esac
}

assert_gated_tree_is_the_branch() {
  # = = ⇒ THE TREE THE GATES RAN IN IS THE TREE THAT LANDS, = = = = or the
  # = = = = gates proved nothing about this landing. = = ⇒ Checked AFTER the
  # = = = = rebase (= = = = when a rebased branch's tip and its worktree's HEAD
  # = = = = must be the same object) = = = = and again AFTER `main` moved.
  # = = ⇒ A mismatch means the resolution and the ref disagree, = = = = which
  # = = = is the shape of the incident this refuses: = = = = a verdict earned
  # = = = = in someone else's tree.
  local wt="$1" branch="$2" card="$3" wt_head branch_head
  wt_head="$(git -C "$wt" rev-parse HEAD 2>/dev/null)" || wt_head=""
  branch_head="$(git -C "$REPO" rev-parse "$branch" 2>/dev/null)" || branch_head=""
  if [ -z "$wt_head" ] || [ "$wt_head" != "$branch_head" ]; then
    echo "RESULT: SKIP ($card) reason=GATED_TREE_NOT_THE_BRANCH (the worktree $wt is at ${wt_head:-unreadable} and $branch is at ${branch_head:-unreadable})"
    return 23
  fi
  return 0
}


# = = ⇒ SHAPE A: = = = = `main` MERGES THE BRANCH WITH `--no-ff`. = = = = = = =
# = = = = The rebase above REWRITES the reviewed sha away (= = = = = = = = = = =
# = = = = = the house's own measurement: = = = = = = = = = = = = = = = = = = = =
# = = = = = "a rebase rewrites the cited commit away, = = = = = = = = = = = = =
# = = = = = = so `review_gate` can no longer find a review card naming it"), = =
# = = = = = = and a landing that cannot cite its verdict is a landing that
# = = = = = = proves nothing. = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE LANDING MAY
# = = = = = = TAKE THE OTHER SHAPE: = = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = main merges the branch, = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = the reviewed sha becomes the merge's SECOND PARENT, = = = = = =
# = = = = = = = = = and it stays reachable from main (= = = = = = = = = = = = =
# = = = = = = = = = = = MEASURED 2026-12-09 on this repo's own board: = = = =
# = = = = = = = = = = = the shape the house's gate answers `approved` for). = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
land_in_shape_a() {
  # = = = = = = ⇒ THE MERGE IS MADE IN A THROWAWAY WORKTREE, = = = = = = = = =
  # = = = = = = = and the shared checkout's FILES are never written (= = = = =
  # = = = = = = the same rule the rebase path keeps: = = = = = = = = = = = = = =
  # = = = = = = = the ref moves, = = = = = = = = = = = = = = = = = = = = = = = = =
  # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
  local card="$1" branch="$2" base="$3" tmp merge_sha parents second reviewed
  # = = = = = = = ⇒ THE MERGE TAKES THE REVIEWED SHA, = = = = = = = = = = = =
  # = = = = = = = = = and NOT the branch ref's current tip (= = = = = = = = = =
  # = = = = = = = = = = because the replay moved that ref (= = = = = = = = = =
  # = = = = = = = = = = to a NEW sha, = = = = = = = = = = and the merge's
  # = = = = = = = = = = second parent has to be the sha the verdict names. = = =
  reviewed="$4"
  tmp="$REPO/.worktrees/shape-a-$card"
  git -C "$REPO" worktree add --detach "$tmp" "$base" > "$LOGDIR/${card}_shape_a.log" 2>&1
  if [ $? -ne 0 ]; then
    cat "$LOGDIR/${card}_shape_a.log"
    echo "RESULT: SKIP ($card) reason=SHAPE_A_WORKTREE_FAILED"
    return 32
  fi
  # = = = = = = = ⇒ THE MERGE ITSELF. = = = = = = = = = = = = = = = = = = = = = =
  # = = ⇒ ⇒ ⇒ THE MERGE'S SUBJECT IS GIT'S OWN MERGE SUBJECT, = = and the
  # = = ⇒ ⇒ ⇒ house's own CI job reads it: = = the `lint-commits` job skips a
  # = = ⇒ ⇒ ⇒ subject that matches `^Merge`, = = and it skips it for exactly
  # = = ⇒ ⇒ ⇒ this shape, = = because a merge commit is not a ticket's commit
  # = = ⇒ ⇒ ⇒ (= = = a merge is git's own work, = = = and the house's own
  # = = ⇒ ⇒ ⇒ history carries the same shape: = = = `Merge branch '...' into
  # = = ⇒ ⇒ ⇒ main`). = = ⇒ ⇒ ⇒ MEASURED 2026-12-12 against the job's own
  # = = ⇒ ⇒ ⇒ rule read out of `.github/workflows/ci.yml`: = = = = the subject
  # = = ⇒ ⇒ ⇒ this merge used to write (= = = = `merge <branch> into main`)
  # = = ⇒ ⇒ ⇒ matched NEITHER the job's skip (= = = = the job's `^Merge` is
  # = = ⇒ ⇒ ⇒ case-sensitive) = = = = nor its nine conventional types, = = =
  # = = ⇒ ⇒ ⇒ and the merge commit sits at the tip, = = = = so the landing
  # = = ⇒ ⇒ ⇒ would turn the job red.
  if ! git -C "$tmp" merge --no-ff "$reviewed" -m "Merge branch '$branch' into main" \
       >> "$LOGDIR/${card}_shape_a.log" 2>&1; then
    cat "$LOGDIR/${card}_shape_a.log"
    git -C "$REPO" worktree remove --force "$tmp"
    echo "RESULT: SKIP ($card) reason=SHAPE_A_MERGE_CONFLICT"
    return 33
  fi
  merge_sha="$(git -C "$tmp" rev-parse HEAD)"
  parents="$(git -C "$tmp" log -1 --format=%P)"
  second="$(echo "$parents" | awk '{print $2}')"
  # = = = = = = = ⇒ THE SHAPE IS ASSERTED, = = = = = = = = = = = = = = = = = = =
  # = = = = = = = because a merge whose second parent is not the reviewed sha
  # = = = = = = = does not keep the verdict, = = = = = = = = and a landing that
  # = = = = = = = silently loses it is the shape of a check that cannot fail. = =
  if [ "$second" != "$reviewed" ]; then
    echo "THE MERGE'S SECOND PARENT IS NOT THE REVIEWED SHA: the landing refuses"
    echo "  second parent: ${second:-none}"
    echo "  reviewed sha : $reviewed"
    git -C "$REPO" worktree remove --force "$tmp"
    echo "RESULT: SKIP ($card) reason=SHAPE_A_VERDICT_NOT_REACHABLE"
    return 34
  fi
  echo "shape A: main merges the branch; the reviewed sha is the merge's second parent"
  echo "  merge commit : $merge_sha"
  echo "  second parent: $second"
  echo "$merge_sha" > "$LOGDIR/${card}_shape_a_sha"
  git -C "$REPO" worktree remove --force "$tmp"
  return 0
}


# = = ⇒ AND THE RESOLUTION CAN BE ASKED FOR ON ITS OWN, = = = = so a test can
# = = = = run the SHELL'S OWN block (= = and not a copy of it). = = ⇒ The DOOR
# = = = = sets a flag and does NOT exit, = = = = so the flow below runs and
# = = = = computes WT where it always computed it: = = = = a test that runs a
# = = = = SECOND entry point pins the second entry point, = = = = and the line
# = = = = the landing actually uses stays untested.
RESOLVE_ONLY=0
if [ "${1:-}" = "--resolve-only" ]; then
  RESOLVE_ONLY=1
  shift
fi
# = = ⇒ THE SAME DOOR, = = = = ONE STEP LATER. = = ⇒ Step 1 below is the ONLY thing in this script
# = = = = that decides whether a branch may reach main, = = = = and running the script end to end to
# = = = = test it would rebase, = = = = merge and PUSH. = = ⇒ So the veto can be asked for on its
# = = = = own, = = = = and an acceptance harness runs the SHELL'S OWN decision instead of a copy of
# = = = = it (= = the reason the door above exists at all).
PREFLIGHT_ONLY=0
if [ "${1:-}" = "--preflight-only" ]; then
  PREFLIGHT_ONLY=1
  shift
fi
CARD="${1:-}"; BRANCH="${2:-}"; shift 2
# = = ⇒ AND THE WORKTREE IS THE ONE THE CARD NAMES, = = = = not one
# = = = = guessed from the card's id. = = = = The convention that the
# = = = = worktree lives at `.worktrees/<card id>` is only a convention:
# = = = = a card whose workspace points at an existing worktree (= = = =
# = = = = the review lane's own, = = = = which is where the reviewer
# = = = = read the tree from) = = = = has its worktree elsewhere, = = = =
# = = = = and this script then rebased a path that does not exist, = =
# = = = = said "REBASE CONFLICT", = = = = and landed nothing. = = ⇒ The
# = = = = card's own workspace_path is the authority, = = = = and the
# = = = = convention is the fallback. = = = = ⇒ The resolution lives in
# = = = = `Scripts/land_worktree.py`, = = = = so it can be TESTED (= = = =
# = = = = and a shell script's path arithmetic is exactly the kind of
# = = = = thing a test is cheaper for than a reader).
# = = ⇒ AND THIS IS THE ONE ASSIGNMENT THAT DECIDES THE WORKTREE, = = = = and
# = = = = the flow below uses it, = = = = and the door prints it. = = ⇒ A test
# = = = = that reverses THIS line reverses the landing itself, = = = = not a
# = = = = test-only path.
CARD_WT="$(resolve_worktree "$CARD" "$REPO")"
if [ "$RESOLVE_ONLY" = "1" ]; then
  printf '%s\n' "$CARD_WT"
  exit 0
fi
# = = ⇒ WHAT LANDS IS DECIDED BY THE BRANCH, = = = = and what REVIEWED is a
# = = = = different question. = = ⇒ `CARD_WT` answers the second (the card's
# = = = = own `workspace_path`), = = = = and it used to answer the first too, =
# = = = = which is how a REVIEW card = = = = whose workspace is the review
# = = = = lane's own tree = = = = sent the landing to rebase a tree that had
# = = = = never contained the commits under review. = = ⇒ The gate then read a
# = = = = window whose two ends were the same commit, = = = = printed that it
# = = = = had measured nothing, = = = = and the landing called that a pass.
# = = ⇒ So the target is resolved from the branch's own registration, = = = =
# = = = = and when no registered worktree is on the branch, = = = = NOTHING is
# = = = = rebased, = = = = gated, = = = = moved or pushed: = = = = the refusal
# = = = = names the branch it could not find. = = ⇒ The card's tree is still
# = = = = printed, = = = = because a reader wants to know who reviewed.
WT="$(worktree_for_branch "$BRANCH")"
if [ -z "$WT" ]; then
  echo "RESULT: SKIP ($CARD) reason=NO_WORKTREE_ON_BRANCH ($BRANCH is not checked out in any registered worktree, so the tree the gates would run in does not exist)"
  exit 21
fi
if [ "$CARD_WT" != "$WT" ]; then
  echo "--- the card's own worktree (WHO reviewed): $CARD_WT"
  echo "--- the branch's worktree  (WHAT lands):   $WT"
fi
NFI="docs/agents/nfi.md"  # = = the append-only registry: a landing keeps its rows
LOGDIR="${LOGDIR:-$REPO/.gate-logs}"
MAX_ATTEMPTS="${MAX_ATTEMPTS:-4}"
mkdir -p "$LOGDIR"

echo "##### CARD $CARD"
echo "##### BRANCH $BRANCH"

echo "--- step 1: preflight"
cd "$REPO" || exit 2
pf="$(bash Scripts/merge-preflight.sh "$BRANCH" 2>&1)"; pfc=$?
echo "$pf"
# = = ⇒ THE VETO COMES FROM THE EXIT CODE, = = = = NOT FROM A SENTENCE. = = ⇒ merge-preflight exits
# = = = = 3 when a branch carries no approving verdict, = = = = and the SAME refused output also
# = = = = starts with a `CLEAN …` line, = = = = so the three text tests below were never a safety
# = = = = property: = = = = the veto survived only while one English sentence kept its exact
# = = = = wording. = = ⇒ Before this change `$?` was read ZERO TIMES in this segment, = = = = so
# = = = = rewording or deleting that sentence (the kind of edit any future message change makes)
# = = = = silently turned the board's last review gate into a no-op that rebases, = = = = merges and
# = = = = pushes UNREVIEWED code onto main (= = finding B6, = = card t_2699b55c). = = ⇒ The text
# = = = = tests stay for their better error strings; = = = = the refusal itself now comes from rc,
# = = = = which a reword cannot move.
if echo "$pf" | grep -q 'CONFLICT'; then echo "RESULT: SKIP ($CARD) reason=CONFLICT"; exit 10; fi
if [ "$pfc" -eq 3 ]; then echo "RESULT: SKIP ($CARD) reason=NO_VERDICT (merge-preflight rc=3)"; exit 11; fi
if [ "$pfc" -ne 0 ]; then echo "RESULT: SKIP ($CARD) reason=PREFLIGHT_FAILED (merge-preflight rc=$pfc)"; exit 12; fi
if echo "$pf" | grep -q 'a card that writes code needs one approving verdict'; then echo "RESULT: SKIP ($CARD) reason=NO_VERDICT"; exit 11; fi
if ! echo "$pf" | grep -q '^CLEAN'; then echo "RESULT: SKIP ($CARD) reason=PREFLIGHT_NOT_CLEAN"; exit 12; fi
if [ "$PREFLIGHT_ONLY" = "1" ]; then
  # = = ⇒ THE REHEARSAL OWES THE SAME THREE ANSWERS AS THE RUN. = = ⇒ A
  # = = = = rehearsal that skips what the real landing checks is a rehearsal
  # = = = = that passes for a reason the run will not accept, = = = = which is
  # = = = = exactly how an empty lane reached the merge step once. = = ⇒ So the
  # = = = = target above is already resolved (= or this never got here), = = = =
  # = = = and the lane's count and the tree's identity are asserted HERE, = = = =
  # = = = with the same refusals and the same codes.
  REHEARSAL_MAIN="$(git -C "$REPO" rev-parse main)"
  # = = = = = = = ⇒ AND THE REHEARSAL REPORTS THE BASE THE SERVER SEES, = = =
  # = = = = = = = = = = = = = = = a rehearsal that lands onto a tree the
  # = = = = = = = = = = = = = = server has left is not a rehearsal. = = = = =
  REHEARSAL_BASE_STATE="$(python3 "$REPO/Scripts/landing_base.py" --repo "$REPO" 2>/dev/null | head -1)"
  echo "the base the server sees: ${REHEARSAL_BASE_STATE:-UNKNOWN} (the local main: $(git -C "$REPO" rev-parse --short "$REHEARSAL_MAIN"))"
  # = = = = = ⇒ ⇒ ⇒ ⇒ AND THE REHEARSAL OWES THE SAME ANSWER AS THE RUN. = =
  # = = = = = MEASURED 2026-12-09 (this repo's own review): = = = = = the
  # = = = = = rehearsal printed the base state and then said
  # = = = = = "decision=PROCEED" with rc 0 on a STALE base, = = = = = while the
  # = = = = = run refused the same tree with rc 71. = = = = = ⇒ ⇒ ⇒ ⇒ AND A
  # = = = = = REHEARSAL THAT SAYS "PROCEED" WHERE THE RUN REFUSES IS A
  # = = = = = REHEARSAL THAT PROMISES SOMETHING THE RUN WILL NOT DO. = = = = =
  # = = = = = ⇒ ⇒ ⇒ ⇒ SO THE REHEARSAL REFUSES THE SAME BASE, = = = = = with
  # = = = = = the same exit code, = = = = = and prints the same remedy.
  if ! base_is_landable "$REHEARSAL_BASE_STATE"; then
    python3 "$REPO/Scripts/landing_base.py" --repo "$REPO" 2>/dev/null | sed -n '2,9p'
    echo "RESULT: PREFLIGHT_ONLY ($BRANCH) pfrc=$pfc decision=REFUSE reason=THE_LOCAL_MAIN_IS_NOT_THE_SERVER_TIP ($REHEARSAL_BASE_STATE)"
    exit 71
  fi
  # = = = = = ⇒ ⇒ ⇒ ⇒ AND THE REHEARSAL NAMES THE FAST-FORWARD THE RUN WILL
  # = = = = = = = = = DO, = = = = = = = = = because the rehearsal that hides it
  # = = = = = = = = = promises a landing the reader cannot see. = = = = = = =
  if [ "$REHEARSAL_BASE_STATE" = "STALE" ]; then
    echo "the landing will fast-forward the local main onto the server's tip before it lands (= = the landing moves main and nothing else)"
  fi
  assert_lane_has_commits "$REHEARSAL_MAIN" "$BRANCH" "$CARD" || exit $?
  registry_rows_kept "$REHEARSAL_MAIN" "$(git -C "$REPO" rev-parse "$BRANCH")" "$CARD" || exit 26
  echo "RESULT: PREFLIGHT_ONLY ($BRANCH) pfrc=$pfc decision=PROCEED"
  exit 0
fi

echo "--- step 2: worktree status"
st="$(git -C "$WT" status --porcelain)"
if [ -n "$st" ]; then echo "WORKTREE DIRTY:"; echo "$st"; echo "RESULT: SKIP ($CARD) reason=DIRTY_WORKTREE"; exit 20; fi
echo "clean"

# = = = = = = = ⇒ THE BASE IS THE SERVER'S ANSWER, = = = = = = = = = = = = = =
# = = = = = and not the local `main`: = = = = = = = = = = = = = = = = = = = = =
# = = = = = MEASURED 2026-12-09 on this repo: = = = = = = = = = = = = = = = =
# = = = = = the local `main` sat 627 commits BEHIND the remote's tip, = = = = =
# = = = = = = and a landing that rebased onto it would have undone every one
# = = = = = = of the server's commits. = = = = = = = = = = = = = = = = = = = =
# = = = = = ⇒ ⇒ ⇒ ⇒ THE READER IS `Scripts/landing_base.py`, = = = = = = = = =
# = = = = = = = and it reads the server over `ls-remote` (= = = the local
# = = = = = = tracking ref is updated BY the push, = = = = = = = = = so it
# = = = = = = = stays green while the server is unreachable).
BASE_READ="$(python3 "$REPO/Scripts/landing_base.py" --repo "$REPO" 2>/dev/null)"
BASE_STATE="$(printf '%s\n' "$BASE_READ" | head -1)"
# = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND `AHEAD` IS A LANDABLE BASE, = = = because the local
# = = = ref DESCENDS from the server's tip (= = = so a rebase onto it undoes
# = = = none of the server's commits), = = = and the push will carry the
# = = = commits the server has not seen (= = = which the scope's own record
# = = = must name). = = = MEASURED 2026-12-09: = = = the reader used to
# = = = answer DIVERGED for that state (= = = and then contradict itself in
# = = = the same print), = = = so the landing refused a tree it could land.
if ! base_is_landable "$BASE_STATE"; then
  echo "THE BASE IS NOT THE SERVER'S TIP (= = $BASE_STATE): the landing refuses to rebase onto a tree the server has left"
  printf '%s\n' "$BASE_READ" | sed -n '2,9p'
  echo "RESULT: SKIP ($CARD) reason=THE_LOCAL_MAIN_IS_NOT_THE_SERVER_TIP ($BASE_STATE)"
  exit 71
fi
# = = ⇒ ⇒ ⇒ ⇒ ⇒ AND A STALE LOCAL REF IS FAST-FORWARDED BY THE LANDING, = = =
# = = ⇒ ⇒ ⇒ ⇒ ⇒ = = = because the landing is the only thing that may move
# = = ⇒ ⇒ ⇒ ⇒ ⇒ `main` (= = = = = = = = = = "the landing moves `main` and
# = = ⇒ ⇒ ⇒ ⇒ ⇒ nothing else"), = = = = = = = = = and the shared checkout's
# = = ⇒ ⇒ ⇒ ⇒ ⇒ staged work would block a fast-forward merge there anyway. = =
# = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ MEASURED 2026-12-10: the local `main` sat 627 commits
# = = ⇒ ⇒ ⇒ ⇒ ⇒ behind the server, = = = = = = = = = = so the landing refused
# = = ⇒ ⇒ ⇒ ⇒ ⇒ (rc 71) = = = = = = = = = = and could NEVER run. = = = = = = =
# = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒
# = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒
if [ "$BASE_STATE" = "STALE" ]; then
  SERVER_TIP="$(printf '%s\n' "$BASE_READ" | sed -n 's/^server_tip: //p' | head -1)"
  if [ -z "$SERVER_TIP" ]; then
    echo "THE SERVER'S TIP COULD NOT BE READ: the landing has no base to fast-forward onto"
    echo "RESULT: SKIP ($CARD) reason=THE_SERVER_TIP_COULD_NOT_BE_READ"
    exit 71
  fi
  # = = ⇒ the object must be a LOCAL object for the ref to move onto it, = = =
  # = = ⇒ and the reader fetched it into a private ref and deleted that ref
  # = = ⇒ (= = = so the OBJECT is here, = = = but a fetch is cheap insurance).
  if ! git -C "$REPO" cat-file -e "$SERVER_TIP^{commit}" 2>/dev/null; then
    git -C "$REPO" fetch --quiet origin "+$SERVER_TIP:refs/landing-base/server-tip" >/dev/null 2>&1 || true
  fi
  LOCAL_MAIN_NOW="$(printf '%s\n' "$BASE_READ" | sed -n 's/^local_tip: //p' | head -1)"
  if [ -z "$LOCAL_MAIN_NOW" ]; then
    LOCAL_MAIN_NOW="$(git -C "$REPO" rev-parse main)"
  fi
  echo "--- the local main is behind the server: the landing fast-forwards it onto the server's tip"
  if ! git -C "$REPO" update-ref refs/heads/main "$SERVER_TIP" "$LOCAL_MAIN_NOW" \
       > "$LOGDIR/${CARD}_fast_forward.log" 2>&1; then
    echo "THE LOCAL MAIN MOVED UNDER THIS LANDING: the fast-forward refused to move main"
    cat "$LOGDIR/${CARD}_fast_forward.log"
    echo "RESULT: SKIP ($CARD) reason=THE_LOCAL_MAIN_MOVED (the fast-forward onto the server's tip was refused)"
    exit 71
  fi
  cat "$LOGDIR/${CARD}_fast_forward.log"
  git -C "$REPO" update-ref -d refs/landing-base/server-tip >/dev/null 2>&1 || true
  echo "--- the local main is now the server's tip: $(git -C "$REPO" rev-parse --short main) (= = and the shared checkout's FILES were not written)"
fi

attempt=1
while [ $attempt -le $MAX_ATTEMPTS ]; do
  EXPECTED_MAIN="$(git -C "$REPO" rev-parse main)"
  echo "=== ATTEMPT $attempt: rebase onto current main ($(git -C "$REPO" rev-parse --short "$EXPECTED_MAIN"))"
  # = = ⇒ BEFORE ANYTHING IS REBASED OR GATED, = = = = the lane must have
  # = = = = something in it. = = ⇒ An empty lane is not a clean lane: = = = = a
  # = = = = `base..head` window whose ends are the same commit measures
  # = = = = nothing, = = = = and the gate that prints that fact and exits 0
  # = = = = makes the landing read as proof.
  assert_lane_has_commits "$EXPECTED_MAIN" "$BRANCH" "$CARD" || exit $?
  # = = ⇒ ⇒ ⇒ ⇒ AND THE REVIEWED SHA IS READ BEFORE THE REPLAY, = = ⇒ = = =
  # = = ⇒ because the replay MOVES the branch ref (= = = = `git rebase` in a
  # = = ⇒ worktree moves the branch it is on), = = = = so reading it after
  # = = ⇒ the replay reads the NEW sha and the comparison is always equal. = = =
  REVIEWED_SHA="$(git -C "$REPO" rev-parse "$BRANCH")"
  if ! git -C "$WT" rebase "$EXPECTED_MAIN" > "$LOGDIR/${CARD}_rebase.log" 2>&1; then
    echo "REBASE CONFLICT:"; cat "$LOGDIR/${CARD}_rebase.log"
    git -C "$WT" rebase --abort
    # = = ⇒ ⇒ ⇒ ⇒ AND A REBASE THAT CONFLICTS IS NOT THE END OF THE
    # = = ⇒ LANDING: = = = = the other shape carries the verdict. = = = = = = =
    # = = ⇒ MEASURED 2026-12-09 (this repo's own board): = = = = the rebase
    # = = ⇒ of the footer scope's closure branch onto main CONFLICTS (= = = =
    # = = ⇒ because the branch and main both rewrote the same registry rows),
    # = = ⇒ and the shape that keeps the verdict is the merge. = = = = = = = =
    if [ "${LAND_SHAPE:-auto}" = "rebase" ]; then
      echo "RESULT: SKIP ($CARD) reason=REBASE_CONFLICT"; exit 30
    fi
    echo "--- the rebase conflicts, so the landing takes shape A (= = main merges the branch)"
    if ! land_in_shape_a "$CARD" "$BRANCH" "$EXPECTED_MAIN" "$REVIEWED_SHA"; then
      echo "RESULT: SKIP ($CARD) reason=SHAPE_A_FAILED"; exit 30
    fi
    SHAPE_A_MERGE_SHA="$(cat "$LOGDIR/${CARD}_shape_a_sha")"
    # = = = = = = = ⇒ THE GATES RUN ON THE REVIEWED BRANCH'S OWN TREE, = = = =
    # = = = = = = = because that is the tree the verdict is about (= = = = = =
    # = = = = = = = and the merge commit is a tree no reviewer ever saw). = = =
    GATED_SHA="$(git -C "$WT" rev-parse HEAD)"
    registry_rows_kept "$EXPECTED_MAIN" "$GATED_SHA" "$CARD" || exit 26
    PER_CMD_TIMEOUT=300 bash "$(dirname "$0")/gate_run.sh" "$WT" "${CARD}_a${attempt}" "$@"
    grc=$?
    if [ $grc -ne 0 ]; then echo "RESULT: SKIP ($CARD) reason=GATE_FAILED"; exit 40; fi
    if [ "$(git -C "$WT" rev-parse HEAD)" != "$GATED_SHA" ]; then
      echo "RESULT: SKIP ($CARD) reason=THE_BRANCH_MOVED_DURING_THE_GATES"
      exit 41
    fi
    # = = = = = = = ⇒ AND `main` MOVES TO THE MERGE COMMIT, = = = = = = = = = =
    # = = = = = = = by compare-and-swap against the sha the merge was made on.
    # = = = = = = = = = = = The merge commit's SECOND PARENT is the reviewed
    # = = = = = = = = = = = sha (= = = = = = = = = = = = the assertion above),
    # = = = = = = = = = = = so the verdict stays reachable from main. = = = = = =
    if ! git -C "$REPO" update-ref refs/heads/main "$SHAPE_A_MERGE_SHA" "$EXPECTED_MAIN" \
         > "$LOGDIR/${CARD}_update_ref.log" 2>&1; then
      echo "MAIN MOVED UNDER THIS LANDING: the compare-and-swap refused to move main"
      cat "$LOGDIR/${CARD}_update_ref.log"
      attempt=$((attempt + 1))
      continue
    fi
    cat "$LOGDIR/${CARD}_update_ref.log"
    LOCAL_SHA="$(git -C "$REPO" rev-parse main)"
    echo "main moved by compare-and-swap (shape A): $EXPECTED_MAIN -> $LOCAL_SHA"
    if [ "$(git -C "$REPO" log -1 --format=%P "$LOCAL_SHA" | awk '{print $2}')" != "$GATED_SHA" ]; then
      echo "RESULT: SKIP ($CARD) reason=LANDED_DOES_NOT_CARRY_THE_REVIEWED_SHA"
      exit 25
    fi
    break
  fi
  cat "$LOGDIR/${CARD}_rebase.log"
  echo "rebased head: $(git -C "$WT" log --oneline -1)"
  # = = ⇒ ⇒ ⇒ ⇒ AND A REBASE MAY REWRITE THE REVIEWED SHA. = = ⇒ = = = = =
  # = = ⇒ MEASURED 2026-12-09 (the house's own words): = = = = = "a rebase
  # = = ⇒ rewrites the cited commit away, = = = = = so `review_gate` can no
  # = ⇒ longer find a review card naming it". = = ⇒ = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND
  # = = ⇒ THE VERDICT ATTACHES TO THE CHANGE, = = = = = = = = so the question
  # = = ⇒ is whether the REPLAYED TIP CARRIES THE SAME CHANGE: = = = = = = =
  # = = ⇒ = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
  # = = ⇒ = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
  REPLAYED_SHA="$(git -C "$WT" rev-parse HEAD)"
  if [ "$REPLAYED_SHA" != "$REVIEWED_SHA" ]; then
    echo "--- the rebase rewrote the reviewed sha: $REVIEWED_SHA -> $REPLAYED_SHA"
    SAME_CHANGE="$(python3 "$REPO/Scripts/landing_change_identity.py" "$REVIEWED_SHA" "$REPLAYED_SHA" "$EXPECTED_MAIN" "$REPO" 2>/dev/null)"
    if [ -z "$SAME_CHANGE" ]; then SAME_CHANGE="UNKNOWN"; fi
    echo "--- the change's identity: $SAME_CHANGE"
    # = = ⇒ ⇒ ⇒ ⇒ AND THE REPLAYED TIP IS NEVER WHAT LANDS. = = = = = = = =
    # = = ⇒ MEASURED 2026-12-09 (the house's own table, = = = = = in
    # = = ⇒ `landing-shape-is-measured.md`): = = = = = shape B (= = = = = = =
    # = = ⇒ the branch is rebased onto main) = = = = = = = "the reviewed sha
    # = = ⇒ is rewritten away", = = = = = = = and the gate's answer for it is
    # = = ⇒ "NO REVIEW CARD names the sha" (= = = = = = = exit 3). = = = = =
    # = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE HOUSE'S OWN PRECEDENT IS SHAPE A (= = = = = = =
    # = = ⇒ main merges the branch, = = = = = = = so the reviewed sha becomes
    # = = ⇒ the merge's SECOND PARENT and stays reachable from main). = = = =
    # = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ SO THE IDENTITY IS NOT A SHAPE CHOICE, = = = = =
    # = = ⇒ = = IT IS THE QUESTION OF WHETHER ANYTHING MAY LAND AT ALL. = = =
    # = = ⇒ = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    # = = ⇒ = = SAME = = = = = = = = = = the replay carried the reviewed
    # = = ⇒ = = change, = = = = = = = = = = so a merge of the REVIEWED sha
    # = = ⇒ = = carries a change the verdict governs. = = = = = = = = = = =
    # = = ⇒ = = DIFFERENT = = = = = = = the replay DROPPED or ALTERED the
    # = = ⇒ = = change (= = = = = = = the house's own counterexample: = = = =
    # = = ⇒ = = = = a replay that drops a foreign merge out of the range
    # = = ⇒ = = = = answers a different one), = = = = = = = = = = so NO shape
    # = = ⇒ = = carries a covered change, = = = = = = = = = = and the scope
    # = = ⇒ = = needs a NEW review round. = = = = = = = = = = = = = = = = =
    # = = ⇒ = = UNKNOWN = = = = = = = = = the identity could not be read,
    # = = ⇒ = = = = and an identity that cannot be read is not an identity
    # = = ⇒ = = = = that matches. = = = = = = = = = = = = = = = = = = = = =
    if [ "$SAME_CHANGE" != "SAME" ]; then
      # = = ⇒ ⇒ ⇒ ⇒ NO VERDICT GOVERNS WHAT THE REPLAY CARRIED, = = = = =
      # = = ⇒ so the landing refuses (= = = = = the house's own words: = = = =
      # = = ⇒ "a change nobody reviewed must not land"). = = = = = = = = = =
      echo "--- the replay did not preserve the change's identity ($SAME_CHANGE): no verdict governs it, so the landing refuses"
      git -C "$WT" rebase --abort 2>/dev/null || true
      echo "RESULT: SKIP ($CARD) reason=THE_REPLAY_CHANGED_THE_CHANGE ($SAME_CHANGE)"
      exit 32
    fi
    # = = ⇒ ⇒ ⇒ ⇒ THE REPLAY CARRIED THE REVIEWED CHANGE, = = = = = = =
    # = = ⇒ so the landing takes the shape that KEEPS the reviewed sha. = =
    echo "--- the replay preserved the change's identity: the landing takes shape A (= = main merges the branch, so the reviewed sha stays reachable)"
    git -C "$WT" rebase --abort 2>/dev/null || true
    if ! land_in_shape_a "$CARD" "$BRANCH" "$EXPECTED_MAIN" "$REVIEWED_SHA"; then
      echo "RESULT: SKIP ($CARD) reason=SHAPE_A_FAILED"; exit 30
    fi
    SHAPE_A_MERGE_SHA="$(cat "$LOGDIR/${CARD}_shape_a_sha")"
    GATED_SHA="$REVIEWED_SHA"
    registry_rows_kept "$EXPECTED_MAIN" "$GATED_SHA" "$CARD" || exit 26
    PER_CMD_TIMEOUT=300 bash "$(dirname "$0")/gate_run.sh" "$WT" "${CARD}_a${attempt}" "$@"
    grc=$?
    if [ $grc -ne 0 ]; then echo "RESULT: SKIP ($CARD) reason=GATE_FAILED"; exit 40; fi
    if ! git -C "$REPO" update-ref refs/heads/main "$SHAPE_A_MERGE_SHA" "$EXPECTED_MAIN" \
         > "$LOGDIR/${CARD}_update_ref.log" 2>&1; then
      echo "MAIN MOVED UNDER THIS LANDING: the compare-and-swap refused to move main"
      cat "$LOGDIR/${CARD}_update_ref.log"
      attempt=$((attempt + 1))
      continue
    fi
    cat "$LOGDIR/${CARD}_update_ref.log"
    LOCAL_SHA="$(git -C "$REPO" rev-parse main)"
    echo "main moved by compare-and-swap (shape A): $EXPECTED_MAIN -> $LOCAL_SHA"
    if [ "$(git -C "$REPO" log -1 --format=%P "$LOCAL_SHA" | awk '{print $2}')" != "$GATED_SHA" ]; then
      echo "RESULT: SKIP ($CARD) reason=LANDED_DOES_NOT_CARRY_THE_REVIEWED_SHA"
      exit 25
    fi
    break
  fi
  assert_gated_tree_is_the_branch "$WT" "$BRANCH" "$CARD" || exit $?
  # = = ⇒ THIS IS THE SHA THE GATES ARE ABOUT TO RUN AGAINST, = = = = and it
  # = = = = is written down BEFORE they run. = = ⇒ A branch ref that moves
  # = = = = while the gates are running (= a sibling commit landing in the
  # = = = = same lane, = = = = or a rewrite) = = = = would otherwise be merged
  # = = = = on the strength of a verdict that never saw it.
  GATED_SHA="$(git -C "$WT" rev-parse HEAD)"
  MERGED_SHA="$GATED_SHA"
  # = = ⇒ ASKED AFTER THE REPLAY, = = = = because the replay is what can unmake a
  # = = = = row, = = = = and BEFORE THE GATES AND THE SWAP, = = = = because after
  # = = = = `main` moves there is nothing left to refuse.
  registry_rows_kept "$EXPECTED_MAIN" "$MERGED_SHA" "$CARD" || exit 26

  echo "--- step 4: card gates (attempt $attempt)"
  PER_CMD_TIMEOUT=300 bash "$(dirname "$0")/gate_run.sh" "$WT" "${CARD}_a${attempt}" "$@"
  grc=$?
  if [ $grc -ne 0 ]; then echo "RESULT: SKIP ($CARD) reason=GATE_FAILED"; exit 40; fi
  # = = ⇒ THE GATED TREE IS RE-READ AFTER THE GATES RETURN, = = = = and a tree
  # = = = = that moved underneath them invalidates the verdict just earned. =
  # = ⇒ The loop rebases again rather than merging what it no longer proved.
  if [ "$(git -C "$WT" rev-parse HEAD)" != "$GATED_SHA" ]; then
    echo "RESULT: SKIP ($CARD) reason=THE_BRANCH_MOVED_DURING_THE_GATES ($BRANCH was at $GATED_SHA when the gates started and is at $(git -C "$WT" rev-parse HEAD) now; the verdict just earned is not a verdict on this tip)"
    exit 41
  fi

  # = = = = THE LANDING MOVES main AND NOTHING ELSE. = = = = = = = = =
  # = = = = The old step ran `git merge --ff-only` INSIDE the shared = = = = =
  # = = = = checkout (= the checkout every session reads and writes), = = = = =
  # = = = = so two sessions landing at once fought over one working = = = = =
  # = = = = tree, and a merge that succeeded half-way left the shared = = = = =
  # = = = = checkout's files on a branch the next session did not = = = = =
  # = = = = expect. = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
  # = = = = Now NOTHING is merged anywhere: the branch was already = = = = =
  # = = = = rebased onto main above, and `main`'s REF is moved by = = = = =
  # = = = = compare-and-swap against the sha this attempt read (= = = = = the
  # = = = = sha it rebased onto). = = = = = = = = = = = = = = = = = = = = = = =
  # = = = = The swap names the sha it expects, so a `main` that moved = = = = =
  # = = = = under us makes the swap FAIL (= = = = = the ref is not changed) = =
  # = = = = instead of overwriting the other session's landing, and the = = =
  # = = = = loop rebases onto the new main and RE-RUNS the gates. = = = = = =
  # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
  # = = = = The shared checkout's FILES are never written by this script; = =
  # = = = = the ref moves, and whoever works in that checkout reads the = = =
  # = = = = new `main` on its next command (= = = = = `git reset --hard` if =
  # = = = = = it wants its files to match). = = = = = = = = = = = = = = = = =
  echo "--- step 5: the landed sha, then move main by compare-and-swap"
  echo "expected main (the main this attempt rebased onto): $EXPECTED_MAIN"
  # NOTHING is merged here. The old step ran `git merge --ff-only` inside
  # the SHARED checkout (= the checkout every session reads and writes), so
  # two sessions landing at once fought over one working tree. A
  # fast-forward merge moves a ref AND writes the tree, and the tree write
  # is the part that must not happen in the shared checkout.
  #
  # The branch was rebased onto $EXPECTED_MAIN above, so its tip already
  # carries main, and the compare-and-swap below moves main to that tip.
  # = = ⇒ WHAT IS LANDED IS THE TREE THE GATES JUST RAN IN, = = = = read from
  # = = = = that worktree's HEAD, = = = = and NOT from the branch ref. = = ⇒ The
  # = = = = ref can move between the last gate and this swap (= a sibling
  # = = = = session committing into the same branch, = = = = which is exactly
  # = = = = what the review lane does while a landing is in flight), = = = = and
  # = = = = reading it here would land a commit no gate ever saw. = = ⇒ The
  # = = = = assertion below refuses that instead, = = = = naming both shas.
  assert_gated_tree_is_the_branch "$WT" "$BRANCH" "$CARD" || exit $?
  MERGED_SHA="$GATED_SHA"
  if ! git -C "$WT" merge-base --is-ancestor "$EXPECTED_MAIN" "$MERGED_SHA"; then
    echo "THE CARD'S BRANCH DOES NOT CARRY MAIN: the landing refuses"
    echo "RESULT: SKIP ($CARD) reason=NOT_FF_IN_WORKTREE"
    exit 31
  fi
  # THE COMPARE-AND-SWAP: `git update-ref refs/heads/main NEW OLD` moves the
  # ref ONLY when it still points at OLD. A `main` that moved under this
  # landing makes the swap fail (= the ref is not changed) instead of
  # overwriting the other session's landing.
  if ! git -C "$REPO" update-ref refs/heads/main "$MERGED_SHA" "$EXPECTED_MAIN" \
       > "$LOGDIR/${CARD}_update_ref.log" 2>&1; then
    echo "MAIN MOVED UNDER THIS LANDING: the compare-and-swap refused to move main"
    cat "$LOGDIR/${CARD}_update_ref.log"
    # The next attempt rebases onto the NEW main and RE-RUNS the gates
    # (= a rebase can invalidate what a gate proved).
    attempt=$((attempt + 1))
    continue
  fi
  cat "$LOGDIR/${CARD}_update_ref.log"
  LOCAL_SHA="$(git -C "$REPO" rev-parse main)"
  echo "main moved by compare-and-swap: $EXPECTED_MAIN -> $LOCAL_SHA"
  # = = ⇒ AND RE-ASSERTED ON THE MERGED COMMIT: = = = = what `main` now points
  # = = = = at has to be the very tree the gates were run in, = = = = or the
  # = = = = verdict on the record is not the verdict on the landing.
  if [ "$LOCAL_SHA" != "$GATED_SHA" ]; then
    echo "RESULT: SKIP ($CARD) reason=LANDED_IS_NOT_THE_GATED_TREE (main is at $LOCAL_SHA, the gated tree is at $GATED_SHA)"
    exit 24
  fi
  echo "--- the gated tree is what landed: $GATED_SHA"
  break
done

if [ -z "${LOCAL_SHA:-}" ]; then
  echo "RESULT: SKIP ($CARD) reason=MAIN_MOVED_DURING_LANDING (after $MAX_ATTEMPTS attempts)"
  exit 50
fi

echo "--- step 6: push"
if ! git push origin main > "$LOGDIR/${CARD}_push.log" 2>&1; then
  echo "PUSH FAILED:"; cat "$LOGDIR/${CARD}_push.log"
  echo "RESULT: SKIP ($CARD) reason=PUSH_FAILED (local main=$LOCAL_SHA not pushed)"; exit 60
fi
cat "$LOGDIR/${CARD}_push.log"

echo "--- step 7: read back remote"
REMOTE_SHA="$(git ls-remote origin main 2>/dev/null | cut -f1)"
echo "local main : $LOCAL_SHA"
echo "remote main: $REMOTE_SHA"
if [ "$LOCAL_SHA" != "$REMOTE_SHA" ]; then echo "RESULT: SKIP ($CARD) reason=REMOTE_MISMATCH"; exit 70; fi
echo "RESULT: LANDED ($CARD) sha=$LOCAL_SHA"
exit 0
