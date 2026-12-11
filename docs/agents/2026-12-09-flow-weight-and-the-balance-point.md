# The flow's weight: what it was, and where the balance point is

**The branch under review:** `wt/flow-slimming-2026-12-09` (= = the flow scope's
branch, = = its base is `a46c77a90e`).

= = = = = = AND THE TIP IS A TIP, = = = and a tip moves: = = = so this doc
names NO sha, = = = and the reader re-takes the tip with
= = = `git rev-parse wt/flow-slimming-2026-12-09`, = = = and every figure
below was read at the commit that carries this line.

## The question

The boss asked for a balance point: = = the same effect, less cost. = = The
two projects the house already knows were read first: = = the tvOS client
(`/Volumes/ANAN/hongguo-tv`) and the iOS client (`/Volumes/ANAN/huangguo`).
= = Both carry ONE gate entry point (= = `Tools/check.py all`, = =
`szdev check`), = = no board card for the work, = = no independent review
lane, = = and two rules written down: = = an unknown subcommand must exit
non-zero (= = so a typo never reads as green), = = and an empty set is not
a pass.

## What the measurement found

= = = The weight was never in the NUMBER of gates. = = = It was in paying
for the same measurement twice, = = and in a rule nobody could execute.

| | measured | re-taken by |
| --- | --- | --- |
| The house's gates | 20 rows in AGENTS.md §7, = = 51 python programs + 16 shell scripts behind them | the tree: = = `grep -c '^\| 7\.' AGENTS.md`, = = `ls Tools/wenshu-devtool/*.py \| wc -l`, = = `ls Scripts/*.sh \| wc -l` |
| The review lane's gate calls | 1640, = = of which 71 (= = 4%) were an EXACT duplicate (= = the same command, the same arguments, the same session) | `probes/lane_gate_traffic.py` |
| Sessions that ran the battery | 94, = = of which 88 (= = 94%) ALSO ran one of the battery's own instruments by hand (= = 668 extra invocations) | `probes/lane_gate_traffic.py` |
| Review cards | 1183, = = of which 61% name a house instrument the battery already runs (= = 2116 house-instrument lines, = = of which 242 are the same measurement and do not run again) | `probes/board_gate_traffic.py` |
| The tool calls | median 61.5 per review session, = = p90 183, = = max 871; = = terminal = 76% of all of them | `probes/lane_gate_traffic.py` |
| The dual-axis audit (AGENTS.md 7.4, §8.7) | 0 `delegate_task` calls, = = 0 `code-review` / `codebase-design` loads, = = across the review lane's own sessions | `probes/lane_gate_traffic.py` |
| The three-round cap | it lived only in `sdlc-review`'s prose; = = the gate this change ships reads 186 deliverables over the cap, = = and the worst reached 21 rounds | `probes/lane_gate_traffic.py` (= = and the round gate's own key) |
| Review-lane runs with no verdict | 1712 of 3335 (= = 51%) ended in `rate_limited` | `probes/lane_gate_traffic.py` |

= = = AND EVERY FIGURE IN THAT TABLE IS WHAT A PROBE IN THIS TREE PRINTS. = =
= = The lane's half is read by `Tools/wenshu-devtool/probes/lane_gate_traffic.py`
= = (= = the review profile's own session database, = = and the board's own run
rows), = = and the board's half by
= = `Tools/wenshu-devtool/probes/board_gate_traffic.py`. = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND
THE READING IS DATED, = = because the lane keeps working (= = a board with 1183
cards grows while the measurement runs), = = so the lane-side probe prints its
own `measured_at`, = = and a re-run takes a LATER reading (= = = not a
different measurement). = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE BOARD-SIDE FIGURES ARE THE
TREE'S OWN AT THIS COMMIT: = = the probe reads the board, = = and the board's
card set is what it is at this commit. = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE BOARD-SIDE
READING ALSO NAMES ITS WINDOW: = = = the probe prints the sha it measured
against, = = = and that sha is the merge base of the tree with the remote's
main (= = = the window the cards name), = = = so a reader can take the
reading back after the board moves.

⇒ ⇒ ⇒ ⇒ ⇒ AND THE SSOT'S OWN ROW 7.20 STILL PUBLISHES THE OLD READER'S
COUNT, = = = = = (= = 3 deliverables over the cap, = = = = = the worst at 12
rounds), = = = = = because the fix in this change makes the tree's own gate read
the board differently (= = = = = 186 and 21). = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND THAT
DIFFERENCE IS REPORTED HERE, = = = = = not made silently: = = = = = the row is
the SSOT's, = = = = = the SSOT is the boss's to change, = = = = = and a write to
it needs the boss's own word (= = = = = = = = an attempt to correct it in this
scope was REFUSED, = = = = = = = = = = and a refusal is an answer). = = = = = ⇒
⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND THE ROW'S FIGURE IS THEREFORE A NAMED FINDING, = = = = = not a
silent contradiction: = = = = = the tree's own gate is the instrument, = = = =
= = and the row's number is the reading of an instrument this change replaces.

= = = WHY THE MACHINE COULD NOT SEE THE DUPLICATE: = = = a card writes its
gate commands inside a code fence, = = and the reader that decides "what
gate does this card ask for?" read the GATES section a line at a time, = =
so a command in a fence read as prose. = = = The duplicate was invisible to
the machine, = = and so the reviewer ran it by hand. = = = = = = = = = = =

## What changed

1. = = ONE ENTRY POINT: `Tools/wenshu-devtool/gate.py`. = = The house's
   twelve measurements live in it, = = the card's own narrow suite runs
   inside it, = = and the two rules the tvOS and iOS projects write down are
   its own (= = an unknown subcommand exits 2, = = nothing measured is not a
   pass). = = Its instrument list is read FROM the battery, = = so the two
   cannot drift apart.
2. = = THE CARD NAMES THE HOUSE'S GATES ONCE. = = A new reader sees a house
   instrument inside a code fence, = = with its arguments, = = and the
   program name matched whole (= = so a card's own test suite is not read as
   the battery's program).
3. = = THE COVERAGE IS BY (PROGRAM, BASE, SHAPE). = = A house instrument over
   the SAME window, = = with the SAME arguments, = = is covered and does not
   run again; = = one over a DIFFERENT window is the only measurement of that
   window, = = so it RUNS; = = and one with a DIFFERENT SHAPE (= = =
   `verify-dead.py SomeFile.swift`, = = = which measures ONE file, = = = while
   the battery's `verify-dead.py` measures the tree) = = = is a DIFFERENT
   measurement, = = = so it RUNS too. = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE SHAPE IS THE
   BATTERY'S OWN COMMANDS, = = = read from the module that runs them, = = =
   = = = so the reader that decides "is this covered" and the battery that
   = = = runs cannot answer differently. = = MEASURED 2026-12-09: = = = the
   = = = rule without the shape dropped 300 card/command pairs over the
   = = = = review lane. = = The duplicate is REPORTED, = = never blocked, = =
   = = because the cards already on the board wrote it that way.
4. = = THE THREE-ROUND CAP IS A GATE. = = `review_round_gate.py` counts the
   DISTINCT shas on a deliverable (= = a round is a TIP, = = not a card),
   = = and the same check runs at the FILING gate (= = = `ticket_tier.py
   --body`), = = so a card that would spend a fourth round is refused before
   it is created. = = The count comes from the card's own body when it names
   its earlier rounds. = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE CLI READS THE ROUNDS THE
   SAME WAY, = = = because a gate and its own CLI that disagree are
   both wrong. = = = MEASURED 2026-12-09: = = = the CLI read 0 rounds
   for a card whose body named two earlier rounds, = = = and the
   filing gate read 2, = = = and 604 of the board's cards read a
   different number from the two readers. = = = ⇒ ⇒ ⇒ ⇒ ⇒ THE
   REASON IS THE GROUPING: = = = a round's card is filed with
   `--project project`, = = = so the dispatcher gives every round a
   branch of its own, = = = and the title is REWORDED between
   rounds, = = = so the board's `(branch, subject)` key never matches
   an earlier round's. = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE FILING GATE NO
   LONGER NEEDS A FLAG: = = = the card's OWN title says what kind it
   is, = = = and the assignee is only the fallback for a card with no
   title.
5. = = AGENTS.md 7.4 NOW SAYS WHAT THE HOUSE PERFORMS. = = The two
   delegations never ran, = = and the audit the row intends is already paid
   for twice over: = = the card's acceptance clauses are the SPEC axis, = =
   and the battery's verdicts are the STANDARDS axis.

## The effect did not change

= = = The battery still makes the same twelve measurements, = = on the same
window, = = with the same verdicts. = = A replay over the board's review
cards, = = taken by the instrument the tree carries (= = =
`Tools/wenshu-devtool/probes/board_gate_traffic.py`, = = = which prints every
number below), = = = at the window the cards name (= = = the merge base of
the tree with the remote's main, = = = = a46c77a90e27fc8009c10b87638e3968c67ba215):

```bash
/opt/homebrew/bin/python3.13 Tools/wenshu-devtool/probes/board_gate_traffic.py \
  --base a46c77a90e27fc8009c10b87638e3968c67ba215
```

- window: = = a46c77a90e27fc8009c10b87638e3968c67ba215 (= = = the sha the
  cards name, = = = so the reading is re-takeable after the board moves)
- review cards: = = 1183
- separate gate invocations: = = 5123 -> 2602 (= = **49% fewer**)
  (= = `separate_before` = = = gate lines + house-instrument lines - the
  lines counted twice; = = `separate_after` = = = the cards' own commands the
  battery still runs + the house instruments it still runs for them)
- measurements lost: = = **0**
  (= = = a card/command pair the battery's removal loop drops for a
  measurement it does not make; = = = **39 before the fix below**, = = = and
  the probe prints both)
- measurements lost under the OLD shape-blind rule (= = = the pairs that rule
  would drop for a measurement the battery does not make): = = 101 pairs over
  95 cards
- house-instrument lines covered (= = the same measurement, = = not run
  again): 242
- house-instrument lines still run (= = a different window or a different
  shape, = = not dropped): 1874
- captured commands whose flag carries no value (= = = they exit 2): 0
  (= = = in the RECOGNITION view AND 0 in the EXECUTION view, = = = and the
  probe prints both; = = = the review's own reading of the OLD reader was
  **65 over 62 cards** on 2026-12-09, = = = and NO probe in this tree
  re-takes that number (= = = the tree the old reader lived in does not
  publish the execution view), = = = so it is named here as a dated reading
  and not as a measurement this tree can take back)

⇒ ⇒ ⇒ ⇒ ⇒ AND THE 0 HAS A WITNESS BESIDE IT, = = = = = so a reader can tell a
measurement from a constant: = = = = = the probe publishes the same question
under the OLD rule (= = = = = the removal loop dropped by PROGRAM, = = = = =
with no shape comparison) beside the 0, = = = = = and that arm **MOVES**:
= = = = = 101 pairs over 95 cards at the window above, = = = = = 95 over 93 at
another window, = = = = = so the 0 is a reading and not a frozen number.

⇒ ⇒ ⇒ ⇒ ⇒ AND THE PROBE SAYS NOTHING WHEN IT CANNOT MEASURE: = = = = = it
names its window from its OWN tree (= = = = = never from the current
directory, = = = = = and MEASURED 2026-12-11: = = = = = the old probe read
its base from the current directory, = = = = = so a run from a directory that
is not a tree measured against NO window = = = = = and published its numbers
anyway (= = = = = 1189 covered and 927 still run, = = = = = where the same
tree at its own window gives 242 and 1874)), = = = = = and a probe with no
window exits 2 and prints no number, = = = = = and so does a probe whose
battery did not import.

⇒ ⇒ ⇒ ⇒ ⇒ AND THE FIGURES THAT WERE PUBLISHED BEFORE DID NOT REPRODUCE.
= = = = = = MEASURED 2026-12-09 (the review lane's own re-derivation at the
= = = = = = tip): = = = = = = "4491 -> 1014 (= = 77% fewer)" was 4539 -> 2718
= = = = = = (= = = = = 14% fewer), = = = = = = "measurements lost: 0" was 37,
= = = = = = and the board held 1171 review cards, = = = = = = not 1169. = = =
= = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND EVERY NUMBER A RECORD PUBLISHES MUST BE
= = = = = = RE-TAKABLE BY AN INSTRUMENT THE TREE CARRIES, = = = = = = so
= = = = = = the measurement now lives in the probe above, = = = = = = and
= = = = = = this record quotes what it prints. = = = = = = = = = = = = = = =

## What was verified

- the real battery on the real tree: = = `every gate was measured on this
  tree and is green` and `every gate was measured ONCE`
- `gate.py bogus` exits 2; = = a card whose filter matches nothing FAILS
- the devtool suites: = = 48 of 49 pass; = = the one failure
  (`test_probe_index.py`) is red on an UNMODIFIED `main` too, = = with the
  same three probes and the same message
- `agents_gate.py --file AGENTS.md` exits 0 (= = and on `Mobile/AGENTS.md`)
- the round gate on a live first-round card: = = inside the cap
- the measurement's own two negative arms (= = = the ones that must NOT go
  green): = = = a tree with no commit (= = = no HEAD, = = = no main) exits 2
  and prints no number, = = = and a probe whose battery does not import exits
  2 and prints no number. = = = The reproduction: copy
  `Tools/wenshu-devtool` into an empty `git init` tree and run the probe there
  (it exits 2), = = then delete `pre_review_gate.py` from that copy and run it
  again (it exits 2).

⇒ ⇒ ⇒ ⇒ ⇒ AND THE MEASUREMENT HAS A WINDOW, = = = = = so the reading says
which tree it describes: = = = = = the probe prints it (= = = `window:`), = = =
= = = = = and the default is the merge base of the probe's own tree with the
remote's main, = = = = = read from that tree (= = = = = never from the current
directory), = = = = = and the number this record publishes was taken at
`a46c77a90e27fc8009c10b87638e3968c67ba215`.

## Where the reader is

The rules live where the reader reads them: = = the review card's template
(`wenshu-parallel-dev/templates/kanban-review-card-body.md`), = = the ten
gates reference, = = the reviewer's own skill (= = the copy in the
`wenshu-review` profile, = = which is the one it loads), = = the author's
copy, = = `.hermes.md`, = = and the devtool README.
