# The registry guard refused a landing at random, and the fix's own test carried a false cause

## The symptom

Every landing of a lane that touched the registry was refused at random, with a
message that named rows the tip was carrying. A landing that changed nothing
about the registry was refused too, on a different run of the same tree.

The refusal read:

```
--- registry window <sha>: N row(s) gone (excused 0, unexplained M)
RESULT: SKIP (<card>) reason=REGISTRY_ROWS_LOST (the tip drops M registry row(s) this change never touched)
```

The rows it named were PRESENT at the tip. Reading the tip's own key list
against the window's key list found every named row in it.

## The root cause

`Scripts/land_card.sh`'s `registry_rows_kept` decides whether a landing
dropped a registry row by testing each window key against the tip's key list:

```bash
if printf '%s\n' "$keys_tip" | grep -qxF -- "$key"; then
  continue                      # the row is still there (= read, or rewritten)
fi
```

`grep -qxF` exits at its first match, so it closes the pipe early. The writer
on the other end (= the shell's own `printf`) then dies of SIGPIPE (= 141), and
under the script's `set -uo pipefail` the PIPELINE's status is that 141. The
`if` therefore takes the ELSE branch for a key that IS present, and the row is
counted as gone.

⇒ ⇒ ⇒ The status the guard reads is the WRITER'S, not grep's answer. A
herestring (`grep -qxF -- "$key" <<< "$keys_tip"`) makes grep read a temp
file: there is no writer, no SIGPIPE, and the status is grep's own.

⇒ ⇒ ⇒ And the race's condition is NOT a size threshold. `grep` exiting at its
match is what closes the pipe, so what decides it is the MATCH'S POSITION
relative to how much the writer still has to hand over:

- with the match FIRST, the pipeline's status reads 141 at every list size
  from 8 KB to 112 KB;
- with the match LAST, `grep` drains the pipe before it exits, and the status
  reads 0 at every size;
- the pipe's capacity on this host is 65,536 bytes (= an 86,016-byte write
  truncates to 65,536), and the race fires at 39,515 bytes, which is UNDER it.

⇒ ⇒ ⇒ So a registry SMALLER than the pipe buffer still reproduces this, and
the size of the list never was the condition. The fixture's own comment said
otherwise, and the comment was corrected by the same scope (see below).

## The fix

Two call sites in `Scripts/land_card.sh`, each changed from a pipe to a
herestring:

```bash
if grep -qxF -- "$key" <<< "$keys_tip"; then
```

The guard's verdict is unchanged: a row the tip does not carry is still
refused, and a row the tip carries (= read, or rewritten) is still allowed. The
change is to HOW the membership is tested, not to what it decides.

## The measured before and after

Both readings are taken over this repo's OWN pair of shas (= the window
`7daf5a98a48f09606cd246b1e89d3fc0310aeafe`, 610 registry keys over 39,454
bytes of key list; = the tip
`d9d8414e0f96f3e673b9089d2543615fa0ef60c5`, 611 keys over 39,515 bytes), by
the probe this scope deposited in the tree
(`Tools/wenshu-devtool/probes/pipe_race_probe.py`), run in the guard's OWN
shape (= one shell, one pipeline per key, inside the loop):

```
PIPE form:      refused 13/20, clean 7/20
  per-key pipeline statuses: {'0': 12152, '141': 48}
HERESTRING form: refused 0/20, clean 20/20
```

⇒ ⇒ ⇒ The per-key STATUS SET is the reading: the pipe form produces 141 on
some keys and the herestring form produces 0 on every key.

⇒ ⇒ ⇒ The refusal COUNT is NOT the reading, and it moves with the machine's
load: across the arms measured on this host the pipe form refused 40 of 40,
28 of 40, 25 of 40, 19 of 40, 20 of 20 and 13 of 20 (= six arms of the same
tree and the same pair, = = and the trial count differs per arm too, = = so
the arms are comparable only as COUNT-OF-REFUSALS, never as one rate),
while the herestring form refused 0 of N in every arm. ⇒ ⇒ ⇒ That variance
IS the defect: a gate that refuses at random refuses at random.

⇒ ⇒ ⇒ The pipe's capacity on this host is 65,536 bytes (measured: a
non-blocking write's worth). The race fires at 39,515 bytes of key list,
which is UNDER it.

⇒ ⇒ ⇒ The condition is the MATCH'S POSITION, not a size threshold. The
probe's own sweep moves the match and holds the list's size:

```
  8192 bytes  match FIRST -> pipeline status ['141']   match LAST -> pipeline status ['0']
 32768 bytes  match FIRST -> pipeline status ['141']   match LAST -> pipeline status ['0']
 65536 bytes  match FIRST -> pipeline status ['141']   match LAST -> pipeline status ['0']
114688 bytes  match FIRST -> pipeline status ['141']   match LAST -> pipeline status ['0']
```

⇒ ⇒ ⇒ And the mechanism is named by holding the list AND the size constant
and changing only how the writer hands it over:

```
writer pattern isolation (one size = 32768 bytes, match FIRST):
  one big write      -> pipeline status ['0']
  many small writes  -> pipeline status ['141']
  herestring         -> pipeline status ['0']
```

⇒ ⇒ ⇒ So: the status depends on whether the writer is STILL WRITING when
`grep` exits at its match, and on nothing else. The size is not the
condition; the position of the match is not the condition either (= both
positions read 141 at some sizes and 0 at others, depending on the write
pattern); the TIMING is the condition.

⇒ ⇒ ⇒ The tree carries the instrument, so a reader re-takes the pair without
a scratch directory: the fix's own test case reads the SHIPPED
`registry_rows_kept` out of `Scripts/land_card.sh` and drives it, so the same
question is answered by the tree.

⇒ ⇒ ⇒ The RED arm is the BASE tree with the test file copied in (= the
pre-fix script's pipe form answering 20 false misses), and the GREEN arm is
the tree's own test. Measured on this scope's tree, both arms re-taken:

```
RED  (base 4c83f536ebece373d903b0d6f29c1e8c9fba3253 + the test file copied in)
  FAIL  case 7b: and the answer is that no row is lost  answers=[(1, '--- registry window <the fixture's own temp-repo commit>: 20 row(s) gone (excused 0, unexplained 20)'), ...]
  FAILURES: 1
GREEN (the tree's own tree, no copy)
  PASS  case 7b: and the answer is that no row is lost
  all cases passed
```

⇒ ⇒ ⇒ And the sha inside that paste is ELIDED on purpose: it is the
fixture's own synthetic temp-repo commit, and it MOVES on every run (= four
runs of the same tree read four different shas). ⇒ ⇒ ⇒ The paste's claim is
the 20 false misses and the FAILURES count, and both reproduce; a sha that
moves is exactly the kind of number this record refuses to publish.


## What landed, and whose work each commit is

The scope closed five landings. Two of them carried work this session did
not write: a landing pushes a BRANCH's tip, and a branch carries its lane's
whole ancestry. The table names which commits are whose, so a reader of the
history can tell this scope's four commits from the twenty-two it carried.

| Landing | Landed sha | Commits in the window | Whose | Verdict |
| --- | --- | --- | --- | --- |
| the scope's own fix | `7daf5a98a48f09606cd246b1e89d3fc0310aeafe` | 1 | **this scope's** | `t_974edb32` |
| the reload-guard lane | `d9d8414e0f96f3e673b9089d2543615fa0ef60c5` | 4 | **another lane's** | `t_01c9a7c4` |
| the vendor-parity lane | `24c1e35d7811b44768369b7fa509ccbe6b3faf96` | 18 | **another lane's** | `t_79663653` |
| the scope's own M1 | `de37236ee099f6e271ad0f31d7f2860c4d0771ec` | 1 | **this scope's** | `t_762a896d` |
| this record and its probe | `ace09c8ca34277045045c43566bc29ff7dbd217a` | 2 | **this scope's** | `t_a74ee9eb` then `t_614c10b5` |

⇒ ⇒ ⇒ So of the 26 commits `main` gained over this scope's window
(`4c83f536ebece373d903b0d6f29c1e8c9fba3253..main`, counted at the tip this record
landed as), this scope wrote **4** and the other **22** belong to two other
lanes.

⇒ ⇒ ⇒ THE PUSH IS STATED IN ANCESTRY FORM, NOT AS A PIN. An earlier paragraph
of this section read "both remotes read back the final sha
`de37236ee0…`", which was true for one minute and false from the next landing
on: it froze a LIVE ref, and `main` has moved since. What stays true after every
later push, and is what a reader should run:

```
git merge-base --is-ancestor ace09c8ca34277045045c43566bc29ff7dbd217a refs/remotes/origin/main;      echo rc=$?
git merge-base --is-ancestor ace09c8ca34277045045c43566bc29ff7dbd217a refs/remotes/old-origin/main;  echo rc=$?
```

Both answered `rc=0` (measured 2026-12-01, after the push), and a push that
reported success on ONE remote says nothing about the other, so both were asked.

⇒ ⇒ ⇒ This scope's four commits:

- `7daf5a98a48f09606cd246b1e89d3fc0310aeafe` = the fix (= two call sites in
  `Scripts/land_card.sh`, from a pipe to a herestring);
- `de37236ee099f6e271ad0f31d7f2860c4d0771ec` = the M1 (= the fixture's own
  comment no longer claims a size threshold where the condition is timing);
- `e270de07505d4b8cc622ffb818bca83b8b144943` = this record, the probe it names,
  and the index rows for it;
- `ace09c8ca34277045045c43566bc29ff7dbd217a` = the rework that closed that
  record's two review notes (= the transient fixture sha elided from a pasted
  transcript, and the record and the probe reconciled onto ONE arm list).

The commit that carries the paragraph you are reading is deliberately NOT named
by sha: it is the commit that writes this sentence, so no sha a reader can
resolve points at it from inside it. Name it by its branch instead —
`docs/closeout-self-landing-20261201`, reviewed against its own card.

## The gates on the tree the closeout ran against

The scope's window is `4c83f536ebece373d903b0d6f29c1e8c9fba3253` (= the
parent of the scope's first commit) to `main`. The §7 gates were re-run ON
the tree `main` was then, not on a remembered result, and each row below is the gate's
own printed line. `main` has moved since this run (this record's own landing is
one of the moves), so the tree is named as the tree the run happened on and not
as "main":

| Gate | Its own reading |
| --- | --- |
| the tree these ran on | `de37236ee099f6e271ad0f31d7f2860c4d0771ec` (= main's tip then; an ancestor of main now) |
| comment-lineage | `added comment lines: 90` |
| nfi-loc-check | `7 row(s) checked` |
| formatting | `7 changed Swift file(s) checked` |
| loc-cap | `7 file(s) checked` |
| markdown-newline | `3 changed .md file(s) checked` |
| pollution | the change adds no forbidden vocabulary |
| nfi registry | `PASS=33 FAIL=0` |
| the registry guard's own suite | `all cases passed` |
| the landing's own suite | `all cases passed` |
| the comment-lineage gate's arms | `50 arms` |
| the probe index's own suite | `the live index and the live directory agree` |
| the land-card gate's own suite | `all cases passed` |

⇒ ⇒ ⇒ The window's denominators are the ones a reader checks, and they
cover the whole 24-commit window that ENDED at that tree (= this scope's 2
commits AND the 22 it carried), so a row here is not a claim about this scope's
own diff alone.

⇒ ⇒ ⇒ The registry guard's own reading on that same tree: `0 row(s) gone
(excused 0, unexplained 0)`.

### The gates the landing itself ran, at the landed tip

`Scripts/land_card.sh` re-ran the gate set on the branch it was about to land,
and it is that run — not the one above — that authorized the push. Its window is
`de37236ee0..ace09c8ca3` (this scope's two commits alone), so ITS DENOMINATORS ARE
SMALLER THAN THE TABLE ABOVE BY DESIGN: the closeout window carried twenty-two
other lanes' commits and charged for all of them, the landing window charges only
for what this scope pushed. Each row below is the gate's own line, copied from the
nine logs that run wrote (named at the end of this section, with what kind of
artifact they are):

| Gate | Its own reading |
| --- | --- |
| the tree it landed | `ace09c8ca34277045045c43566bc29ff7dbd217a` (= `main`, moved by compare-and-swap from `de37236ee0…`) |
| comment-lineage | window `de37236ee0..ace09c8ca3`; `added comment lines: 4`, `offending: 0 rows / 0 files (P0=0, P1=0)` |
| nfi-loc-check | `2 row(s) checked: = 2 the change added, = 0 whose named file the change rewrote` |
| formatting | `0 changed Swift file(s) checked` |
| loc-cap | `0 file(s) checked` |
| markdown-newline | `4 changed .md file(s) checked` |
| pollution | the change adds no forbidden vocabulary |
| the probe index's own suite | `7 passed, 0 failed, 7 total` |
| nfi registry | `PASS=*** FAIL=0`; `driver_ran: c18=1 c19=1 (must be >= 1), c20=0 (must be 0)`; `invocations logged this run: 33` |
| the landing's own suite | `all cases passed` |

⇒ ⇒ ⇒ The `driver-invocations.log` path that gate printed sits under a
`tmp.*` directory and is gone by the time a reader asks, so it is quoted without
its path: the count it carried (`33`) is what the gate asserted.

⇒ ⇒ ⇒ The two tables are not two renderings of one measurement, so they do not
carry one list: the first is the closeout's 13-gate run over the wide window, the
second is the landing script's 9-command run over the narrow one. A reader who
wants to know what authorized the push reads the second.

## What happened after this record landed

A closure record describes a tree, and `main` moved on top of it within the hour
(= its own landing was one of the moves). Two corrections followed, each on its
own branch and each judged on its own card, because a landed record cannot be
amended in place without its verdict describing bytes nobody read:

1. **A third copy of the arm list, deleted** — commit
   `634cc2ff3a4ce37312b7226839ca0e57523cd9fb`, on
   `docs/session-close-registry-guard-race-20261201`, judged by `t_e516227d`.
   The registry row for this probe had restated the arm set and restated it
   wrongly: it listed five arms where the measurement took six, and it wrote
   `13/40` for the reading that was 13 refusals out of **20** trials. The fix
   deletes the list rather than correcting it, for the reason the skills already
   carry: a summary copy of a measurement has no gate on it, so it drifts from
   the file it summarises, and here it had already drifted twice.
2. **This section, and the landing table's own defects** — on
   `docs/closeout-self-landing-20261201`, judged by its own card. Three defects
   in what this record published about its own landing: the landing table stopped
   at four entries and so omitted the landing of the table; a sentence froze
   `main`'s tip as "the final sha both remotes read back", which the next push
   made false; and the gate table's denominators were transcribed from an earlier
   run, so the landing's own row counts (which differ, because its window is
   narrower) went unpublished.

⇒ ⇒ ⇒ THE DEFECT CLASSES ARE THE ONES ALREADY NAMED IN THE SKILLS, RECURRING IN
THE RECORD THAT WAS WRITTEN TO CLOSE THEM OUT. A record of a drift rule is not an
instance of following it. What follows is a change to how a gate reading gets into
a document: the landing's nine readings above were copied out of the nine logs
that run wrote, `Wenshu/.gate-logs/t_614c10b5_a1_1.log` through `_a1_9.log`, and
those names are published so a reader on THIS machine can find the same bytes — but
`.gate-logs/` is gitignored (`.gitignore:126`), so those logs are a local operator
artifact, NOT part of what the repository carries. A future reader re-takes the
readings with the commands in the commands section
below; nothing here asks them to trust a file they cannot fetch.

## What this scope did NOT do

- It did not fix the OTHER comment in the same file (= the fixture's own
  `# THE LANE carries the 6000 LATER keys …` note, at
  `Tools/wenshu-devtool/tests/test_land_card_registry_kept.py:428-429`). That
  note's size comparison (= 84 KB against the 64 KB pipe) is TRUE, and the
  review card said so and excluded it from scope.
- It did not re-derive the guard suite's internals, the fixture's own
  6,022-key byte count, or the earlier round's exact `40/40` and
  `1,298 of 24,400` figures. The review took them as given, and this doc
  publishes the readings the tree re-takes instead.
- It did not touch any lane's worktree, branch, or scratch directory. The
  two lanes' commits moved because a landing pushes a branch's tip; nothing of
  theirs was rewritten.

## The lessons, and where they were put

⇒ ⇒ ⇒ **A pipe's status under `pipefail` is the WRITER'S status, not the
reader's answer.** `grep -qxF` exits at its first match, so the writer on the
other end gets SIGPIPE, and the pipeline reports 141 even though grep found
the row. ⇒ ⇒ ⇒ A membership test that reads a list through a pipe must read
it through a HERESTRING (= a temp file), where there is no writer to kill.
⇒ ⇒ ⇒ This is now in the shared skill tree
(`wenshu-parallel-dev/references/`), because that is the tree both lanes read.

⇒ ⇒ ⇒ **A gate's verdict is not a fact about the list; it is a fact about
the TIMING.** The refusal count moved across every arm on the same tree and
the same pair (= the six arms are listed once, in "The measured before and
after" above, and this paragraph deliberately does not restate them). ⇒ ⇒ ⇒ So
a record publishes the SET (the per-key statuses) and the mechanism, never the
rate, and a number that moves between readings is not a number worth publishing
twice.

⇒ ⇒ ⇒ **A measurement a record rests on must be an instrument the tree
carries.** ⇒ ⇒ ⇒ The probe that produced this scope's readings is
`Tools/wenshu-devtool/probes/pipe_race_probe.py`, registered in
`Tools/wenshu-devtool/probe-index.md` with the commit it was measured
against, so the next reader runs the probe instead of trusting a sentence.

⇒ ⇒ ⇒ **A false claim about a measurement is a defect, not a wording
problem.** The fixture's comment claimed the race needed a list bigger than
the pipe buffer; the measurement says it fires at 39,515 bytes, UNDER the
65,536-byte pipe. ⇒ ⇒ ⇒ A named row gets either a fix commit or a written
decision not to fix it (= `de37236ee0`).

## The commands, so a reader re-takes the readings

```bash
# the guard's row test over this repo's own pair (= the readings above)
python3 Tools/wenshu-devtool/probes/pipe_race_probe.py \
  7daf5a98a48f09606cd246b1e89d3fc0310aeafe \
  d9d8414e0f96f3e673b9089d2543615fa0ef60c5 20

# the guard's own verdict (= the tree's own case, reading the SHIPPED function)
python3 Tools/wenshu-devtool/tests/test_land_card_registry_kept.py

# the registry's own row count
grep -c '^| `' docs/agents/nfi.md
```

⇒ ⇒ ⇒ And the RED arm (= the pre-fix script's pipe form, answering 20 false
misses) is the base tree with this test file copied into it:

```bash
git worktree add --detach /tmp/base 4c83f536ebece373d903b0d6f29c1e8c9fba3253
cp Tools/wenshu-devtool/tests/test_land_card_registry_kept.py /tmp/base/Tools/wenshu-devtool/tests/
(cd /tmp/base && python3 Tools/wenshu-devtool/tests/test_land_card_registry_kept.py)
```
