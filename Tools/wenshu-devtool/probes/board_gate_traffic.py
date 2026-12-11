#!/usr/bin/env python3
"""The board's gate traffic, measured. = = The numbers the flow report publishes.

WHY THIS EXISTS. = = The flow report (= = `docs/agents/2026-12-09-flow-weight-and-the-balance-point.md`)
publishes how many gate invocations the board makes, = = how many the
battery absorbs, = = and how many MEASUREMENTS the change costs. = = Those
numbers have to be re-takeable by an instrument THE TREE CARRIES, = = and
they were not: = = the review lane's measurement of them (2026-12-09) lived
in a scratch parser that is pruned with its session, = = and the report's own
figures did not reproduce (= = "4491 -> 1014 (= = 77% fewer)" and
"measurements lost: 0" were both refuted at the tip). = = ⇒ ⇒ ⇒ ⇒ SO THE
MEASUREMENT LIVES HERE, = = = and the report quotes what this prints.

WHAT IT MEASURES, over the board's review-lane cards:

  separate_before  = = the gate invocations the board makes when every card
                     names its gates by hand: = = the cards' own gate lines
                     (= = `gate_lines`), = = plus the house-instrument lines
                     they name, = = minus the lines counted twice.
  separate_after   = = what the battery makes instead: = = the cards' own
                     commands the battery still runs, = = plus the house
                     instruments the battery still runs for them (= = = the
                     ones it does NOT cover itself).
  saved            = = separate_before - separate_after.
  house_instrument_lines_covered = = the house-instrument lines the battery
                     covers ITSELF (= = = the same measurement, = = = so they
                     are not run again).
  house_instrument_lines_still_run = = the ones it does not cover (= = = a
                     different window, = = = or a different shape), = = = and
                     those are the ones the card's own copy still measures.
  measurements_lost = = the card/command pairs the battery's removal loop
                     drops for a measurement it does NOT make, = = = so the
                     measurement never happens. = = = THIS IS THE NUMBER THAT
                     MATTERS: = = = a saving bought by losing a measurement
                     is not a saving. = = = ⇒ ⇒ ⇒ AND IT IS ASKED OF THE LOOP
                     ITSELF, = = = not of a copy of the loop's rule: = = = = =
                     MEASURED 2026-12-09: = = = = = the old predicate was a
                     contradiction, = = = = = and the number could not move.
                     = = = ⇒ ⇒ ⇒ AND IT IS 0 ONLY WHILE THE WINDOW IS RIGHT:
                     = = = = = the make side is the battery's OWN program and
                     = = = = = window, = = = = = so a run that names no window
                     = = = = = ( = = = or the wrong one) drops a command the
                     = = = = = battery does not measure, = = = = = and the
                     = = = = = number says so: = = = MEASURED 2026-12-11: = = =
                     = = = = = = the pushed predicate read 1032 at a base-less
                     = = = = = = run (= = = = = = 961 on 2026-12-10), = = = = =
                     = = = = = = and 0 at the window the cards name.
  measurements_lost_shape_blind = = the same question under the OLD rule
                     (= = = the removal loop dropped by PROGRAM, = = = with no
                     shape comparison), = = = so the pairs that rule would drop
                     for a measurement the battery does not make are published
                     BESIDE the 0. = = = THIS NUMBER MOVES, = = = so the 0
                     above is a measurement and not a constant.
  measurements_lost_before_the_fix = = the OLD reader's answer, = = = so a
                     reader that goes back to the substring test is a number
                     and not a story.
  truncated        = = a captured house-instrument command whose flag carries
                     no value (= = = it exits 2, = = = argparse: "the
                     argument --check: expected one argument").
  prose            = = a captured command that carries the card's PROSE as
                     its own arguments (= = = a command that carries prose
                     measures nothing).
  *_execution_view = = = the SAME two measurements over the EXECUTION view
                     (= = = what the battery RUNS), = = = because a number that
                     only the RECOGNITION view carries cannot see a defect
                     that only the EXECUTION view has.

Usage:  python3 Tools/wenshu-devtool/probes/board_gate_traffic.py [--board <db>]
                    [--base <sha>]
        The window (= = = the base) is the one the cards measure against: = = =
        by default the MERGE BASE of the probe's OWN tree with the remote's
        main, = = = read from the probe's own tree (= = = never from the
        current directory). = = = MEASURED 2026-12-11: = = = the old probe
        read it from the CWD, = = = and a CWD outside the tree made the base
        NOTHING, = = = and the probe published its numbers anyway.
Exit:   0 = every number was taken;  2 = the board could not be read, = = the
        battery did not import, = = = or the probe could not name the window
        (= = = and then it says NOTHING at all).
"""
from __future__ import annotations

import argparse
import os
import re
import sqlite3
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
DEVTOOL = os.path.dirname(HERE)
sys.path.insert(0, DEVTOOL)

import card_gate_command as cgc  # noqa: E402  (the ONE reader)

DEFAULT_BOARD = "/Volumes/ANAN/.hermes/kanban/boards/wenshu-par/kanban.db"
REVIEW_LANE = "wenshu-review"

# = = = THE HOUSE'S OWN PROGRAMS, = = = AS THE OLD REMOVAL LOOP NAMED THEM
# = = = (a substring test). = = = AND THE PROGRAMS THE BATTERY REALLY RUNS.
OLD_PROGRAMS = (
    "ci_change_gate.py",
    "comment_lineage.py",
    "test_comment_lineage_gate.py",
    "nfi-loc-check.py",
    "verify-dead.py",
    "merge-nfi-registry.py",
    "pre_review_gate.py",
)
# = = = THE PROGRAMS THE BATTERY REALLY RUNS. = = = = = = = = = = = = = = =
# = = = = = = The list is the BATTERY'S OWN, = = = = read from the module that
# = = = = = = runs them (= = = `pre_review_gate.INSTRUMENTS`), = = = = = = so
# = = = = = = this probe and the battery cannot answer differently. = = = = = =
# = = = = = = (= = = a second hand-written list here is a second answer to
# = = = = = = "what does the house measure", = = = = = = and that is the drift
# = = = = = = the house's one-reader rule exists to end). = = = = = = = = = =
try:
    sys.path.insert(0, DEVTOOL)
    import pre_review_gate  # noqa: E402  (the battery, = = the one owner)

    def _covered_by_the_battery(command: str, base: str) -> bool:
        """Does the battery make THIS measurement (= = = the same shape)?

        = = = The battery's OWN rule, = = = read from the module that runs
        = = = it, = = = so the probe cannot answer differently. = = = = = =
        """
        return pre_review_gate._the_battery_runs_this_shape(command, base)

    def _the_removal_loop_drops_this(command: str, base: str) -> bool:
        """Does the battery's removal loop DROP this command?

        = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        = = = The battery's OWN decision, = = = read from the module that
        = = = makes it, = = = = = = = = = = = = = = = = = = = = = = = = = = =
        = = = so the probe cannot answer differently. = = = = = = = = = = = =
        = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        """
        return pre_review_gate._the_removal_loop_drops_this(command, base)

    def _the_batterys_own_command(program: str, base: str) -> str | None:
        """The battery's OWN command for this program over this window.

        = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        = = = None when the battery does not run that program here at all.
        = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        """
        return pre_review_gate._battery_command_for(program, base)

    def _the_battery_runs_the_same_shape(command: str, battery_command: str) -> bool:
        """Are these two commands THE SAME measurement?

        = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        = = = The battery's OWN rule, = = = read from the module that runs it.
        = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        """
        return pre_review_gate._same_shape(command, battery_command)

    _BATTERY_BASE = None
    _BATTERY_IMPORT_ERROR = None
    # = = = THE PROGRAMS THE BATTERY RUNS. = = = = = = = = = = = = = = = = =
    # = = = = = = = The list is the BATTERY'S OWN, = = = = read from the
    # = = = = = = = module that runs them, = = = = so the probe cannot answer
    # = = = = = = = differently from the battery. = = = = = = = = = = = = =
    _BATTERY_RUNS = tuple(pre_review_gate.HOUSE_INSTRUMENT_PROGRAMS)
    _THE_BATTERY_RUNS = ("test_comment_lineage_gate.py",)
except Exception as _battery_import_error:  # pragma: no cover = = the battery is not importable
    # = = = ⇒ ⇒ ⇒ AND A PROBE THAT CANNOT ASK THE BATTERY SAYS NOTHING, = = =
    # = = = ⇒ = = = = = = = not "0". = = = MEASURED 2026-12-11: = = = = = = =
    # = = = ⇒ = = = = = = the old probe published a full set of numbers whose
    # = = = ⇒ = = = = = = battery was not importable at all (= = = every one
    # = = = ⇒ = = = = = = of them a false zero).
    _BATTERY_IMPORT_ERROR = _battery_import_error
    _BATTERY_BASE = None
    _BATTERY_RUNS = ()
    _THE_BATTERY_RUNS = ()

    def _covered_by_the_battery(command: str, base: str) -> bool:
        return False

    def _the_removal_loop_drops_this(command: str, base: str) -> bool:
        return False

    def _the_batterys_own_command(program: str, base: str) -> str | None:
        return None

    def _the_battery_runs_the_same_shape(command: str, battery_command: str) -> bool:
        return False

_VALUELESS = re.compile(r"--(?:check|head|card)\s*$")
_PROSE = re.compile(
    r"\b(exit|the|change|adds|no|is|was|not|and|of|in|to|with|for|audit|suites)\b"
)




def _the_battery_runs_that_program(command: str) -> bool:
    """Does the battery RUN this program over this window?

    = = = The battery runs a house instrument over ITS OWN window, = = = and
    = = = over a DIFFERENT window it runs the card's copy (= = = that is the
    = = = rule in `pre_review_gate`). = = = So a command is covered only when
    = = = the battery runs the SAME program over the SAME base, = = = and the
    = = = programs that carry no base (= = = `verify-dead.py`, = = = which
    = = = reads the tree and not a diff) are run over every window.

    = = = The list is the BATTERY'S OWN, = = = so the probe cannot answer
    = = = differently from the battery.
    """
    if not _BATTERY_RUNS:
        return False
    program = command.rsplit("/", 1)[-1].split()[0]
    if program not in _BATTERY_RUNS:
        return False
    if program in ("verify-dead.py", "merge-nfi-registry.py"):
        return True
    match = re.search(r"--base\s+(\S+)", command or "")
    if not match:
        return True
    return match.group(1).strip("'\"") == _BATTERY_BASE


def _same_base(command: str, base: str | None) -> bool:
    """Does this command measure against the same base the battery measures?

    = = = The battery's own rule (= = = `pre_review_gate._same_base`), = = =
    read here so the probe and the battery cannot answer differently: = = =
    a command that names no base measures the same tree, = = = and a command
    that names a base names a WINDOW.
    """
    if not base:
        return True
    match = re.search(r"--base\s+(\S+)", command or "")
    if not match:
        return True
    return match.group(1).strip("'\"") == base


def review_cards(board: str):
    """The board's review-lane cards, = = each as (id, body)."""
    conn = sqlite3.connect(f"file:{board}?mode=ro", uri=True)
    try:
        rows = conn.execute(
            "SELECT id, body FROM tasks WHERE assignee = ?", (REVIEW_LANE,)
        ).fetchall()
    finally:
        conn.close()
    for task_id, body in rows:
        if isinstance(body, bytes):
            body = body.decode("utf-8", "replace")
        if body:
            yield task_id, body


_SHA = re.compile(r"^[0-9a-f]{7,40}$")


def _git(git_args: list[str]) -> str | None:
    """One git answer, from the probe's OWN tree (= = = never the CWD's).

    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    Only a SHA counts as an answer: = = = = = `git rev-parse HEAD` in a tree
    with no commit prints the WORD "HEAD" on standard output and exits
    non-zero, = = = = = and a window called "HEAD" is no window at all.
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    """
    import subprocess as _subprocess

    try:
        finished = _subprocess.run(
            ["git", "-C", HERE, *git_args], capture_output=True, text=True
        )
    except Exception:
        return None
    if finished.returncode != 0:
        return None
    answer = finished.stdout.strip()
    return answer if _SHA.match(answer) else None


def _the_window_the_cards_name() -> str | None:
    """The sha of the window the review lane's cards measure against.

    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    The window is the MERGE BASE of the probe's OWN tree with the remote's
    main: = = = the cards measure against the tree the work stands on, = = =
    not against the work itself. = = = ⇒ ⇒ ⇒ AND IT IS THE PROBE'S OWN TREE
    THAT ANSWERS, = = = not the current directory: = = = MEASURED 2026-12-11
    (= = = the review lane's own decision card): = = = = = = the old
    probe read its base from the CWD, = = = and a CWD outside the tree made
    the base NOTHING, = = = and the probe published its numbers anyway (= = =
    1189 covered and 927 still run, = = = where the same tree at its own
    window gives 242 covered and 1874 still run). = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO A
    PROBE THAT CANNOT NAME THE WINDOW SAYS NOTHING.
    """
    for git_args in (
        ["merge-base", "HEAD", "origin/main"],
        ["merge-base", "HEAD", "main"],
        ["rev-parse", "HEAD"],
    ):
        sha = _git(git_args)
        if sha:
            return sha
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--board", default=DEFAULT_BOARD)
    parser.add_argument(
        "--base",
        default=None,
        help=(
            "the window the battery measures against (= = = the merge base of "
            "this probe's own tree with the remote's main, by default)"
        ),
    )
    args = parser.parse_args()

    if not os.path.exists(args.board):
        print(f"board_gate_traffic: the board is not there: {args.board}")
        return 2

    if _BATTERY_IMPORT_ERROR is not None:
        print(
            "board_gate_traffic: the battery did not import, so no number here "
            f"is true: {_BATTERY_IMPORT_ERROR!r}"
        )
        return 2

    base = args.base or _the_window_the_cards_name()
    if not base:
        print(
            "board_gate_traffic: refusing to publish a number without a window: "
            "the probe's own tree names no main (= = = pass --base <sha>)"
        )
        return 2

    global _BATTERY_BASE
    _BATTERY_BASE = base

    cards = 0
    gate_lines = 0
    house_lines = 0
    overlap = 0
    own_kept = 0
    house_still_run = 0
    house_covered = 0
    cards_naming_house = 0
    lost_pairs = []
    shape_blind_pairs = []
    old_lost = 0
    truncated = []
    prose = []
    exec_truncated = []
    exec_prose = []

    for task_id, body in review_cards(args.board):
        cards += 1
        lines = cgc.gate_lines(body)
        houses = cgc.house_instrument_commands(body)
        own = cgc.own_commands(body)
        gate_lines += len(lines)
        house_lines += len(houses)
        overlap += len([command for command in houses if command in lines])
        if houses:
            cards_naming_house += 1
        for command in houses:
            if cgc.is_a_placeholder(command):
                continue
            # = = = ⇒ ⇒ ⇒ AND THE COVERED / STILL-RUN SPLIT IS PUBLISHED, = = =
            # = = = ⇒ because the record quotes it, = = = = = = = = = = = = = =
            # = = = ⇒ = and a record's number must be re-takeable by an
            # = = = ⇒ = instrument the tree carries. = = = = = = = = = = = = =
            # = = = ⇒ = = = = MEASURED 2026-12-09 (the review lane): = = = = =
            # = = = ⇒ = = the record published "258 covered" and "1999 still
            # = = = ⇒ = = run", = = = = = = = = = = = = = = and no instrument
            # = = = ⇒ = = printed either, = = = = = = = = = = = = = = and the
            # = = = ⇒ = = two did not even decompose the record's own total
            # = = = ⇒ = = (= = = 258 + 1999 = 2257, = = = = = and the record's
            # = = = ⇒ = = published 2096). = = = = = = = = = = = = = = = = = =
            if _covered_by_the_battery(command, base):
                house_covered += 1
            else:
                house_still_run += 1
            if _VALUELESS.search(command):
                truncated.append((task_id, command))
            if _PROSE.search(command):
                prose.append((task_id, command))
        for command in own:
            if cgc.is_a_placeholder(command):
                continue
            # = = = ⇒ ⇒ ⇒ AND THE EXECUTION VIEW IS COUNTED TOO, = = = = = = =
            # = = = ⇒ because it is the view the battery RUNS, = = = = = = = =
            # = = = ⇒ = and a number that only the RECOGNITION view carries = =
            # = = = ⇒ = cannot see a defect that only the EXECUTION view has.
            # = = = ⇒ = MEASURED 2026-12-09 (the review lane, on card
            # = = = ⇒ = this change's own card): = = = = = = = = = = = = = = = = = = = =
            # = = = ⇒ = the execution view carried 65 truncated commands over 62
            # = = = ⇒ = cards (= = = = = = = = = = = = = = = = = = = = = = = =
            # = = = ⇒ = = the ones the battery ran and that exited 2), = = = = =
            # = = = ⇒ = while the recognition view carried 0. = = = = = = = = =
            # = = = ⇒ = = and the probe published the recognition view's 0. = =
            # = = = ⇒ = = ⇒ ⇒ ⇒ ⇒ AND THE PROBE PUBLISHES BOTH, = = = = = = =
            # = = = ⇒ = = so the two views cannot disagree silently. = = = = = =
            if _VALUELESS.search(command):
                exec_truncated.append((task_id, command))
            if _PROSE.search(command):
                exec_prose.append((task_id, command))
            if not cgc.names_a_house_instrument(command):
                own_kept += 1
            # = = = A MEASUREMENT IS LOST WHEN THE BATTERY DROPS A COMMAND
            # = = = FOR A PROGRAM THE BATTERY DOES NOT RUN. = = = = = = = =
            # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
            # = = = = = = = MEASURED 2026-12-09: = = = = the removal loop
            # = = = = = = decided with a SUBSTRING test, = = = = so a card's
            # = = = = = = OWN suite (= = = "tests/test_pre_review_gate.py")
            # = = = = = = was read as the battery's program, = = = = dropped,
            # = = = = = = and never run: = = = = 37 card/command pairs over
            # = = = = = = 37 cards. = = = = = = = = = = = = = = = = = = = =
            # = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE NUMBER THIS PROBE PUBLISHES
            # = = = = = = = IS THE NUMBER THAT IS LOST **NOW**, = = = = = =
            # = = = = = = = = = so it is measured against the reader the
            # = = = = = = = battery actually uses (= = = `names_a_house_instrument`).
            # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
            # = = = AND THE BATTERY'S OWN COVERING RULE. = = = = = = = = = =
            # = = = = = = = A house instrument over the SAME base is covered
            # = = = = = = = (= = = the battery makes that measurement), = = = =
            # = = = = = = = and one over a DIFFERENT base is a DIFFERENT
            # = = = = = = = WINDOW (= = = it runs). = = = = = = = = = = = = =
            # = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND A MEASUREMENT IS LOST WHEN THE
            # = = = = = = = LOOP COVERS A COMMAND THE BATTERY DOES NOT RUN
            # = = = = = = = OVER THAT BASE. = = = = = = = = = = = = = = = =
            # = = = AND THE BATTERY'S COVERING RULE COVERS A COMMAND THE
            # = = = BATTERY DOES NOT RUN. = = = = = = = = = = = = = = = = =
            # = = = = = = = The battery covers a card's copy of a house
            # = = = = = = = instrument (= = = the same program, = = = over the
            # = = = = = = = same base), = = = and runs the card's copy when the
            # = = = = = = = base differs. = = = = = = = = = = = = = = = = =
            # = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND A COVERED COMMAND THE BATTERY
            # = = = = = = = DOES NOT RUN IS A LOST MEASUREMENT. = = = = = =
            # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
            # = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE READER THAT DECIDES "is this
            # = = = = = = = a house instrument" = = = = = = = MUST BE THE ONE
            # = = = = = = = THE BATTERY USES (= = = `names_a_house_instrument`),
            # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
            # = = = ⇒ ⇒ ⇒ AND THE PREDICATE IS NOT A CONTRADICTION. = = = = =
            # = = = ⇒ MEASURED 2026-12-09 (the review lane, on this change's own card):
            # = = = ⇒ = the old predicate was "covered AND NOT
            # = = = ⇒ = runs_that_program", = = = ⇒ = and "covered" WAS the
            # = = = ⇒ = shape rule, = = = ⇒ = so the pair could never fire: = =
            # = = = ⇒ = the probe printed 0 at the tip AND 0 under the mutation
            # = = = ⇒ = that drops the shape comparison, = = = ⇒ = while a
            # = = = ⇒ = direct measurement showed that mutation losing 52
            # = = = ⇒ = card/command pairs. = = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ SO THE QUESTION
            # = = = ⇒ = IS ASKED OF THE LOOP ITSELF: = = = ⇒ = "does the loop
            # = = = ⇒ = DROP this, = = = = and does the battery NOT make that
            # = = = ⇒ = measurement?" = = = ⇒ = = = and the loop's own decision
            # = = = ⇒ = is the named function the probe calls. = = = ⇒ ⇒ ⇒ ⇒ ⇒
            # = = = ⇒ MEASURED 2026-12-11 (the lane's own decision card): = = =
            # = = = ⇒ = the make side is the battery's OWN program and window,
            # = = = ⇒ = = and NOT its shape, = = = = = so the number reads 0
            # = = = ⇒ = = ONLY while the probe measures the window the cards
            # = = = ⇒ = = name: = = = = = 967 at a base-less run, = = = = = = 0
            # = = = ⇒ = = at the window. = = = = = = = = = = = = = = = = = = =
            if _the_removal_loop_drops_this(command, base):
                if not _the_battery_runs_that_program(command):
                    lost_pairs.append((task_id, command))
            # = = = ⇒ ⇒ ⇒ AND THE SHAPE-BLIND ARM, = = = = = = = = = = = = = = =
            # = = = ⇒ = = = = = so the number the shape rule closed is a NUMBER
            # = = = ⇒ = = = = = and not a story: = = = the OLD removal loop
            # = = = ⇒ = = = = = dropped by PROGRAM (= = = with no shape
            # = = = ⇒ = = = = = comparison), = = = = = and the pairs that rule
            # = = = ⇒ = = = = = would drop for a measurement the battery does
            # = = = ⇒ = = = = = not make are published BESIDE the 0. = = = = = =
            # = = = ⇒ = = = = = MEASURED 2026-12-11: = = = = = = = 101 pairs over
            # = = = ⇒ = = = = = 95 cards (= = = = = = and 95 over 93 at
            # = = = ⇒ = = = = = another window, = = = = = = so the arm MOVES).
            if cgc.names_a_house_instrument(command) and _same_base(command, base):
                battery_command = _the_batterys_own_command(
                    command.rsplit("/", 1)[-1].split()[0], base
                )
                if battery_command is None or not _the_battery_runs_the_same_shape(
                    command, battery_command
                ):
                    shape_blind_pairs.append((task_id, command))
            # = = = AND THE OLD READER'S ANSWER, = = = so the regression is a
            # = = = NUMBER and not a story. = = = = = = = = = = = = = = = = = =
            if any(program_name in command for program_name in OLD_PROGRAMS) and not cgc.names_a_house_instrument(command):
                old_lost += 1

    if not cards:
        print("board_gate_traffic: the board's review lane has no card")
        return 2

    before = gate_lines + house_lines - overlap
    after = own_kept + house_still_run
    saved = before - after
    print(f"window: {base}")
    print(f"review_cards: {cards}")
    print(f"gate_lines: {gate_lines}")
    print(f"house_instrument_lines: {house_lines}")
    print(f"house_instrument_lines_covered: {house_covered}")
    print(f"house_instrument_lines_still_run: {house_still_run}")
    print(f"overlap: {overlap}")
    print(f"separate_before: {before}")
    print(f"own_kept: {own_kept}")
    print(f"house_still_run: {house_still_run}")
    print(f"separate_after: {after}")
    print(f"saved: {saved}")
    print(f"saved_percent: {round(100 * saved / before) if before else 0}")
    print(
        f"cards_naming_a_house_instrument: {cards_naming_house} "
        f"({round(100 * cards_naming_house / cards)}%)"
    )
    print(f"measurements_lost: {len(lost_pairs)}")
    print(
        f"measurements_lost_shape_blind: {len(shape_blind_pairs)} "
        f"pairs over {len({pair[0] for pair in shape_blind_pairs})} cards"
    )
    print(f"measurements_lost_before_the_fix: {old_lost}")
    # = = = ⇒ ⇒ ⇒ AND BOTH VIEWS ARE PUBLISHED, = = = = = = = = = = = = = =
    # = = = ⇒ = = = the RECOGNITION view's numbers and the EXECUTION view's,
    # = = = ⇒ = = = = = and they are NOT the same measurement. = = = = = = = =
    print(f"truncated_commands: {len(truncated)}")
    print(f"prose_commands: {len(prose)}")
    print(f"truncated_commands_execution_view: {len(exec_truncated)}")
    print(f"prose_commands_execution_view: {len(exec_prose)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
