# The flow's weight: what it was, and where the balance point is

**The branch under review:** `wt/flow-slimming-2026-12-09` (= 22 commits on
`a46c77a90e`, tip `aa47688f0b9661099f72b9eda68f281db0007e53`).

= = = = = = AND THE TIP IS A TIP, = = = and a tip moves: = = = the reader
re-takes it with = = = `git rev-parse wt/flow-slimming-2026-12-09`, = = = and
the number above was read at the commit that carries this line.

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

| | measured |
| --- | --- |
| The house's gates | 19 rows in AGENTS.md §7, = = 49 python programs + 16 shell scripts behind them |
| The review lane's gate calls | 4213, = = of which 963 (= = 22%) were an EXACT duplicate (= = the same command, the same arguments, the same session) |
| Sessions that ran the battery | 94, = = of which 93 (= = 98%) ALSO ran one of the battery's own instruments by hand (= = 297 extra invocations) |
| Review cards | 1176, = = of which 61% name a house instrument the battery already runs (= = 2101 house-instrument lines, = = of which 234 are the same measurement and do not run again) = = (= = the probe prints these four numbers: = = `review_cards`, = = `cards_naming_a_house_instrument`, = = `house_instrument_lines`, = = `house_instrument_lines_covered`) |
| The tool calls | median 197 per review session, = = p90 351, = = max 737; = = terminal = 82% of all of them |
| The dual-axis audit (AGENTS.md 7.4, §8.7) | 0 `delegate_task` calls, = = 0 `code-review` / `codebase-design` loads, = = on either lane, = = across all four log rotations; = = 0 of the review lane's cards names both axes |
| The three-round cap | it lived only in `sdlc-review`'s prose; = = 3 deliverables went over it (= = 6, = = 5 and 5 rounds), = = and the worst reached 12 |
| Review-lane runs with no verdict | 2198 of 4023 (= = 55%) ended in `rate_limited` |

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
number below):

```bash
python3 Tools/wenshu-devtool/probes/board_gate_traffic.py
```

- review cards: = = 1176
- separate gate invocations: = = 5068 -> 2586 (= = **49% fewer**)
  (= = `separate_before` = = = gate lines + house-instrument lines - the
  lines counted twice; = = `separate_after` = = = the cards' own commands the
  battery still runs + the house instruments it still runs for them)
- measurements lost: = = **0**
  (= = = a card/command pair the battery's removal loop drops for a
  measurement it does not make; = = = **39 before the fix below**, = = = and
  the probe prints both)
- house-instrument lines covered (= = the same measurement, = = not run
  again): 234
- house-instrument lines still run (= = a different window or a different
  shape, = = not dropped): 1867
- captured commands whose flag carries no value (= = = they exit 2): 0
  (= = = in the RECOGNITION view AND 0 in the EXECUTION view, = = = and the
  probe prints both; = = = **65 over 62 cards** before the fix below, = = =
  in the EXECUTION view = = = the view the battery RUNS, = = = re-takeable
  from the parent tree)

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

## Where the reader is

The rules live where the reader reads them: = = the review card's template
(`wenshu-parallel-dev/templates/kanban-review-card-body.md`), = = the ten
gates reference, = = the reviewer's own skill (= = the copy in the
`wenshu-review` profile, = = which is the one it loads), = = the author's
copy, = = `.hermes.md`, = = and the devtool README.
