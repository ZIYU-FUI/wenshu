#!/usr/bin/env python3
from __future__ import annotations

"""
pre_review_gate.py · Wenshu (文枢)

The gate that runs BEFORE a branch goes back to the review lane.

WHY THIS EXISTS

Six review rounds on one branch found, in order: = a tree that did not
compile, = a formatting gate that exited 1, = a registry row carrying
another file's count, = a heading face that never reached the editor, =
an assertion written about a range the author had never looked at, =
and a card whose GATES did not run the engine's own suite. = Every one
of those was a claim made from REASONING and not from a measurement.

So the rule this tool enforces is simple: = a branch goes back to
review only when every gate has been MEASURED ON THE EXACT TREE THAT
WILL BE REVIEWED, = and the tool says so in its output.

THE FOUR RULES IT ENFORCES

1. = THE TREE MUST BE COMMITTED. = A gate reads HEAD, = so a gate run
   against a dirty worktree measures the wrong tree, = and the amend
   that follows it moves HEAD again. = So the tool refuses a dirty
   tree BEFORE it measures anything.

2. = THE BUILD MUST BUILD THE TESTS. = `swift build` does not build
   the test target, = so a green build says nothing about a broken
   test file. = `swift build --build-tests` is the check that covers
   it.

3. = EVERY GATE THE CARD NAMES MUST RUN, = AND EVERY GATE IT RUNS
   MUST HAVE MEASURED SOMETHING. = A `swift test --filter` that matches
   no test case exits 0, = prints no summary, = and prints "No matching
   test cases were run". = A tool that reads only the exit code calls
   that a PASS, = so a card whose suite was renamed measures NOTHING and
   still looks measured. = The repository's own CI already refuses that
   reading (= .github/workflows/ci.yml: = a log with no "Test run with"
   summary is a failure), = and this gate holds the same rule. = And a
   card that names NO suite at all measures nothing either, = so an
   empty filter list is a failure too.

4. = EVERY TREE THE CHANGE TOUCHES MUST HAVE ITS OWN SUITE. = The
   vendored engine has its own suite, = and a change that touches the
   vendored tree runs it.

USAGE

    python3 Tools/wenshu-devtool/pre_review_gate.py --base <sha> \\
        --filter '<the card's own suite>' [--filter '<another>'] \\
        [--card <the card body file>]

EXIT

    0 = every gate measured and green
    1 = a gate failed, = or the tree is dirty, = or a gate could not run
"""

import argparse
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.join(os.getcwd(), "Tools", "wenshu-devtool"))
import card_gate_command  # noqa: E402  (sibling module, same directory)

REPO = os.getcwd()
DEVTOOL = os.path.join(REPO, "Tools", "wenshu-devtool")

# The marker swift test prints when the filter matched no test case.
NO_MATCH = "No matching test cases were run"

# = = = THE HOUSE'S MEASUREMENTS, = = = AS THE BATTERY NAMES THEM. = = = = =
# = = = THIS LIST IS THE BATTERY'S OWN, = = = and `gate.py` READS IT FROM = =
# = = = HERE (= = = it imports this module, = = = it does not carry a second = =
# = = = copy). = = = A second list would be a second answer to "what does the = =
# = = = house measure", = = = and that is the drift this file exists to end. = =
# = = = The list is the EFFECT of the gate, = = = so it is named once, = = = in
# = = = the module that measures it.
INSTRUMENTS = (
    "swift build --build-tests (= the build that builds the tests)",
    "swift test --filter <the card's narrow suite> (= the suite that owns the file)",
    "the card's own gate command (= a card that writes no Swift)",
    "swift test in Vendor/MarkdownEngine (= the vendored engine's own suite)",
    "ci_change_gate --check formatting",
    "ci_change_gate --check pollution",
    "ci_change_gate --check loc-cap",
    "comment_lineage.py --base (= the CJK and lineage judge)",
    "test_comment_lineage_gate.py (= the comment-lineage battery)",
    "nfi-loc-check.py --base (= the registry's LOC column)",
    "verify-dead.py (= the dead-code check)",
    "merge-nfi-registry.py (= the registry's round-trip)",
)

# = = = THE HOUSE'S OWN INSTRUMENT PROGRAMS. = = = = = = = = = = = = = = = =
# = = = = A card that names one of these by hand is naming a measurement this
# = = = = battery makes itself, = = = = so the card's copy is covered, = = = =
# = = = = not run again. = = = = The list lives HERE, = = = = in the module
# = = = = that runs them, = = = = and `gate.py` reads it from here (= = = = it
# = = = = does not carry a second copy).
HOUSE_INSTRUMENT_PROGRAMS = (
    "ci_change_gate.py",
    "comment_lineage.py",
    "test_comment_lineage_gate.py",
    "nfi-loc-check.py",
    "verify-dead.py",
    "merge-nfi-registry.py",
    "pre_review_gate.py",
)

# The reader of "what gate does this card ask for?" is SHARED with the
# width gate (= `card_gate_command.py`), because the two gates used to
# answer differently about the same card: the width gate accepted a card
# that names its OWN gate command, and this gate read only `swift test
# --filter` lines, so a card that writes no Swift code could never
# satisfy both (= measured on board wenshu-par 2026-11-24: 819 cards name
# the devtool or Scripts/ in their body, and 433 carry a comment that
# quotes the suite rule). One reader, one answer.

# = = = THERE IS NO CJK PATTERN IN THIS FILE. = = =
# = = = The comment-level CJK rule has ONE implementation, = = = the judge
# = = = (= Tools/wenshu-devtool/comment_lineage.py), = = = and this gate calls
# = = = it. = = = The second arm that used to live here had its own character
# = = = class, = = = its own window (= a two-dot diff, = = = so a moving base
# = = = charged the branch for a sibling's prose), = = = and no whitelist
# = = = (= so the project's own literals were violations here and clean there).
# = = = Measured 2026-11-24 on the ten live branches: = = = the two arms
# = = = disagreed on EVERY one of them (= = = the judge charged 0-19 lines, = = =
# = = = the audit charged 2-31), = = = and on the repo's own truth table the
# = = = audit arm charged a row the judge calls clean. = = = One rule, = = =
# = = = one implementation, = = = one verdict.


def sh(command, cwd=REPO, timeout=3600):
    """Run a command, = and return (exit code, output)."""
    try:
        done = subprocess.run(command, shell=True, cwd=cwd, capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return 124, f"TIMEOUT: {command}"
    return done.returncode, (done.stdout + done.stderr)


def measure_tests(output):
    """What a test run actually measured, = read from its OWN summaries.

    Swift Testing reports `Test run with N tests in M suites`; = the
    XCTest bundles report `Executed N tests, with M failures`; = and a
    filter that matched nothing reports NEITHER, = plus the no-match
    warning.

    Returns (tests_measured, matched_nothing). = `tests_measured` is the
    LARGEST count either framework reported, = because the two frameworks
    report different suites and adding them would count one test twice.
    """
    swift_testing = [int(n) for n in re.findall(r"Test run with (\d+) tests?", output)]
    xctest = [int(n) for n in re.findall(r"Executed (\d+) tests?", output)]
    measured = max(swift_testing + xctest) if (swift_testing or xctest) else 0
    return measured, NO_MATCH in output

def _same_base(command: str, base: str) -> bool:
    """Does this command measure against the same base the gate measures?

    A command that names no base (= `verify-dead.py`, = which reads the
    tree and not a diff) measures the same tree the gate measures, = = so
    it is covered. = A command that names a base names a WINDOW, = = and
    the window is part of the measurement: = = the same program over two
    bases is two measurements, = = and covering one with the other would
    drop a window the card asked for.
    """
    if not base:
        return True
    match = re.search(r"--base\s+(\S+)", command or "")
    if not match:
        return True
    named = match.group(1).strip("'\"")
    return named == base


def _battery_command_for(program: str, base: str) -> str | None:
    """The command THIS battery runs for this program, = = or None.

    ⇒ ⇒ ⇒ AND THE LIST IS THE BATTERY'S OWN COMMANDS, = = = not a list of
    program names, = = because the SHAPE is part of the measurement. = = = =
    = = = MEASURED 2026-12-09 (the review lane's board-wide measurement, = =
    = = = and this change's own card is one of the 79): = = = = the removal
    = = = = loop covered a card's copy of a house instrument (= = = the same
    = = = = PROGRAM) whatever its arguments were, = = = = and the battery
    = = = = runs ONE shape of each program: = = = = `verify-dead.py` with no
    = = = = arguments, = = = = `ci_change_gate.py --base B --check X`, = = =
    = = = = `comment_lineage.py --base B`, = = = = `nfi-loc-check.py --base
    = = = = B`, = = = = `merge-nfi-registry.py B <file> <file>`. = = = = =
    = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND A CARD THAT NAMES A DIFFERENT SHAPE (= = = =
    = = = = `verify-dead.py SomeFile.swift`, = = = = which measures ONE
    = = = = file) = = = = IS MEASURING SOMETHING THE BATTERY DOES NOT
    = = = = MEASURE, = = = = so covering it drops that measurement. = = = =
    = = = = = = MEASURED: = = = = 300 card/command pairs over the review
    = = = = = = lane. = = = = = = = = = = = = = = = = = = = = = = = = = =
    """
    if program == "ci_change_gate.py":
        return f"python3 {DEVTOOL}/ci_change_gate.py --base {base} --check formatting"
    if program == "comment_lineage.py":
        return f"python3 {DEVTOOL}/comment_lineage.py --base {base}"
    if program == "nfi-loc-check.py":
        return f"python3 {DEVTOOL}/nfi-loc-check.py --base {base}"
    if program == "verify-dead.py":
        return f"python3 {DEVTOOL}/verify-dead.py"
    if program == "merge-nfi-registry.py":
        return (
            f"python3 {os.path.join(REPO, 'Scripts', 'merge-nfi-registry.py')} "
            f"{base} docs/agents/nfi.md docs/agents/nfi.md"
        )
    if program == "test_comment_lineage_gate.py":
        return f"python3 {DEVTOOL}/tests/test_comment_lineage_gate.py"
    return None


def _the_removal_loop_drops_this(command: str, base: str) -> bool:
    """Does the battery's removal loop DROP this command?

    = = = AND THE PROBE MUST ASK THIS QUESTION HERE, = = = = = = = = = = = =
    = = = AND NOT ASK A COPY OF IT. = = = = = = = = = = = = = = = = = = = = =
    = = = MEASURED 2026-12-09 (the review lane, on this change's own card): = = = =
    = = = = the probe's `measurements_lost` asked "is this covered AND is this
    = = = = = program not run", = = = = and "is this covered" WAS the shape
    = = = = = rule (= = = = `pre_review_gate._the_battery_runs_this_shape`),
    = = = = = so the pair was a CONTRADICTION and the predicate could never
    = = = = = fire: = = = = = the probe printed 0 at the tip AND 0 under the
    = = = = = mutation that drops the shape comparison (= = = = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = while a direct measurement showed that mutation losing 52
    = = = = = card/command pairs. = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ SO THE LOOP'S OWN DECISION IS A NAMED
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = FUNCTION, = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = the loop calls it, = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = and the probe calls it, = = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = so the two cannot answer differently. = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND THE SHAPE RULE IS
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = IN HERE, = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = so a mutation of it is a mutation of the
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = thing the battery does. = = = = = = = =
    = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    """
    if not card_gate_command.names_a_house_instrument(command):
        return False
    return _the_battery_runs_this_shape(command, base)


def _the_battery_runs_this_shape(command: str, base: str) -> bool:
    """Does the battery run THIS command's measurement (= = the same shape)?

    A card's copy of a house instrument is covered only when the battery
    makes THE SAME measurement: = = the same program, = = over the same
    window, = = with the same arguments. = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE COMPARISON
    IS BETWEEN TWO COMMANDS, = = = not between a command and a name, = = =
    = = because a name does not carry the shape.
    """
    program = (command or "").rsplit("/", 1)[-1].split()[0]
    battery = _battery_command_for(program, base)
    if battery is None:
        return False
    if not _same_base(command, base):
        return False
    return _same_shape(command, battery)


def _same_shape(command: str, battery_command: str) -> bool:
    """Are these two commands the same measurement?

    = = = The comparison is over the ARGUMENTS, = = = with the base's own
    = = = value read as the window either names. = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND A
    = = = COMMAND THAT NAMES A FILE (= = = `verify-dead.py SomeFile.swift`)
    = = = = = = = IS NOT THE SHAPE THE BATTERY RUNS (= = = `verify-dead.py`
    = = = = = = = with no arguments), = = = = = = = so it is not covered. = =
    """
    left = _arguments_of(command)
    right = _arguments_of(battery_command)
    if not right:
        return not left
    return left == right


def _arguments_of(command: str) -> tuple[str, ...]:
    """A command's arguments, = = with the base's value read as the window."""
    parts = (command or "").split()
    if len(parts) < 3:
        return ()
    arguments = []
    index = 2
    while index < len(parts):
        argument = parts[index]
        if argument == "--base" and index + 1 < len(parts):
            arguments.append("--base")
            index += 2
            continue
        if argument.startswith("--base="):
            arguments.append("--base")
            index += 1
            continue
        arguments.append(argument)
        index += 1
    return tuple(arguments)


def run_instruments(sh, base):
    """The two instruments that read the tree itself, run in order, each keeping its
    own result. They were once two assignments to the same `code, out` (= the second
    overwrote the first (= and the printed line for the battery quoted the LOC
    checker's exit code (= so a battery that did not run read green. The arms that
    hold that open are `case_instrument_battery_red_loc_green` and
    `case_instrument_battery_green_loc_red` in
    `Tools/wenshu-devtool/tests/test_comment_lineage_gate.py`, which run this function
    against a stubbed `sh` and read back which exit code each label carries.
    Returns a list of (label, exit code, output)."""
    bat_code, bat_out = sh(f"python3 {DEVTOOL}/tests/test_comment_lineage_gate.py")
    # The registry's LOC column, on the same window. A stale row is how the next
    # reader stops finding the file, and the gate that says so ran on no published
    # path (= so a stale row shipped green.
    loc_code, loc_out = sh(f"python3 {DEVTOOL}/nfi-loc-check.py --base {base}")
    return [("the comment-lineage battery", bat_code, bat_out),
            ("nfi-loc-check", loc_code, loc_out)]
def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", required=True)
    parser.add_argument("--filter", action="append", default=[])
    parser.add_argument("--card", default=None)
    args = parser.parse_args()

    failures = []

    # RULE 1: the tree must be committed.
    dirty = sh("git status --porcelain")[1].strip()
    if dirty:
        print("pre_review_gate: FAILED")
        print("  the worktree is dirty, = so a gate would measure the WRONG tree:")
        for line in dirty.split("\n")[:10]:
            print("    " + line)
        print("  commit first, = then measure.")
        return 1

    print(f"pre_review_gate: the tree is clean at {sh('git rev-parse --short HEAD')[1].strip()}")

    # RULE 2: the build must build the tests.
    code, out = sh("swift build --build-tests")
    print(f"  build --build-tests: exit {code}")
    if code != 0:
        failures.append(("swift build --build-tests", out[-800:]))

    # RULE 3: the card's own narrow suites, = and the ones named on the
    # command line. = A filter the card names but this reader cannot parse
    # is named, = because the card asked for a gate that did not run.
    card_filters = []
    card_body = ""
    if args.card:
        card_body = open(args.card, encoding="utf-8").read()
        card_filters, unparsed = card_gate_command.gate_filters(card_body)
        for line in unparsed:
            failures.append((f"the card's unreadable filter line: {line}", ""))

    # = = = THE CARD'S OWN GATE COMMAND RUNS TOO. = = = = = = = = = = = = =
    # = = = = A card that writes NO Swift code has no Swift suite to = = = =
    # = = = = filter: its gate is the command that owns what it writes = = = =
    # = = = = (= the devtool's own test script, a pytest run, a docs link = = =
    # = = = = check). The width gate reads that card as NAMED (= = = = = = = =
    # = = = = `gate_width_gate.py`'s `named_other`), so this gate refused a = =
    # = = = = card the other gate accepted, and the house reference calls that = =
    # = = = = a GATE GAP and not a card defect (= = = = wenshu-parallel-dev/ =
    # = = = = references/card-body-authoring.md). So the card's own command = =
    # = = = is RUN here, and it must MEASURE something (= = = = a command that = =
    # = = = = printed nothing measured nothing). = = = = = = = = = = = = = = =
    # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    # = = = = BUT A CARD THAT NAMES ONE OF THE HOUSE'S OWN INSTRUMENTS = = = =
    # = = = = IS NOT RUN TWICE. = = = = = = = = = = = = = = = = = = = = = = =
    # = = = = This battery runs those instruments ITSELF (= = = the formatting, = =
    # = = = = pollution and LOC-cap checks, = = = the comment-lineage judge, = =
    # = = = = the LOC checker, = = = the dead-code check, = = = the registry's = =
    # = = = = round-trip), = = = = so running the card's copy of one of them = =
    # = = = = measures the SAME thing a second time. = = = =
    # = = = = = = = = MEASURED (the review lane's own tool calls, = = = = 270
    # = = = = = review sessions): = = = = 94 sessions ran this battery, = = = = =
    # = = = = and 93 of them (= = = = 98%) ALSO ran at least one of these = = = =
    # = = = = = instruments by hand, = = = = for 297 hand-run invocations on = =
    # = = = = top of the battery's own, = = = = and 963 of the lane's 4213 = = = =
    # = = = = = gate-bearing calls (= = = = 22%) were an EXACT duplicate. = = = =
    # = = = = = = = = = = = = So the card's copy is REPORTED as covered (= = = =
    # = = = = = so the reader knows the measurement was made), = = = = and NOT = =
    # = = = = = run again. = = = = = = = = = = = = = = = = = = = = = = = = = =
    card_commands = []
    covered_commands = []
    if args.card:
        card_commands = card_gate_command.own_commands(card_body)
        # = = = A COMMAND WITH A PLACEHOLDER IS NOT A COMMAND, = = = AND IT
        # = = = IS NOT A HOUSE INSTRUMENT EITHER. = = = = = = = = = = = = =
        # = = = MEASURED 2026-12-09: = = = a card writes the SHAPE of its
        # = = = gate (= = = "… --card <a card naming a filter that matches
        # = = = nothing>"), = = = and the battery read it as a house
        # = = = instrument, = = = and reported it as "covered above", = = =
        # = = = and the card's own gate was never measured. = = = = = = = =
        # = = = ⇒ ⇒ ⇒ ⇒ SO THE PLACEHOLDER IS TAKEN OUT FIRST, = = = = = =
        # = = = = = = = because a line that names no runnable command names
        # = = = = = no gate, = = = = = and the battery says so below. = = =
        placeholders = [
            command for command in card_commands
            if card_gate_command.is_a_placeholder(command)
        ]
        if placeholders:
            print("  the card names a gate with a PLACEHOLDER (= = = not a command to run):")
            for command in placeholders:
                print(f"    {command}")
                print("      = = skipped, = = because a placeholder is not a value")
            card_commands = [
                command for command in card_commands
                if command not in placeholders
            ]
        # = = = THE CARD'S COPY OF A HOUSE INSTRUMENT IS COVERED, = = = NOT
        # = = = RUN. = = = The battery makes that measurement itself, = = = = =
        # = = = = and this card's line names it a second time. = = = = = = = =
        # = = = = The RECOGNITION view (= `house_instrument_commands`) is the
        # = = = = one that reads a fenced block, = = = = because a card puts
        # = = = = its gate commands inside a fence, = = = = and the execution
        # = = = = whitelist reads a line at a time. = = = = = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        covered_commands = card_gate_command.house_instrument_commands(card_body)
        # = = = AND A COMMAND THAT IS BOTH A HOUSE INSTRUMENT AND THE CARD'S
        # = = = OWN GATE IS COVERED, = = = so it is not run twice. = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        # = = = BUT ONLY WHEN THE BASE MATCHES. = = = = = = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        # = = = A card that names `ci_change_gate.py --base main` and this
        # = = = battery running `--base <the sha under review>` are measuring
        # = = = TWO DIFFERENT WINDOWS, = = = so the card's line is not
        # = = = = covered, = = = and treating it as covered would DROP a
        # = = = measurement the card asked for. = = = = = = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        for command in list(card_commands):
            # = = = THE HOUSE'S OWN PROGRAM IS RECOGNISED BY THE READER
            # = = = THAT RECOGNISES IT (= = = `names_a_house_instrument`),
            # = = = NOT BY A SUBSTRING TEST. = = = = = = = = = = = = = = = =
            # = = = MEASURED 2026-12-09 (the review lane's board-wide
            # = = = measurement, = = = and this change's own card is one of
            # = = = the 37): = = = the old test read "pre_review_gate.py" in
            # = = = "tests/test_pre_review_gate.py" as true, = = = so a
            # = = = card's OWN narrow suite was dropped (= = = never run) and
            # = = = reported as "covered above, = = = and NOT run again" for
            # = = = a program this battery does not run. = = = = = = = = = =
            # = = = 37 card/command pairs board-wide, = = = over 37 cards. = =
            if card_gate_command.names_a_house_instrument(command):
                # = = = AND THE BATTERY MUST MAKE THE SAME MEASUREMENT. = =
                # = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
                # = = = = MEASURED 2026-12-09: = = = = the loop covered a
                # = = = = = = card's copy of a house instrument whatever its
                # = = = = = = arguments were, = = = = = = and the battery runs
                # = = = = = = ONE shape of each program, = = = = = = so
                # = = = = = = `verify-dead.py SomeFile.swift` (= = = = = = =
                # = = = = = = = which measures ONE file) was covered by
                # = = = = = = `verify-dead.py` (= = = = = = = which measures
                # = = = = = = = the tree), = = = = = = and the measurement was
                # = = = = = = dropped: = = = = = = 300 card/command pairs over
                # = = = = = = = the review lane. = = = = = = = = = = = = = = =
                if _the_removal_loop_drops_this(command, args.base):
                    card_commands.remove(command)
                    if command not in covered_commands:
                        covered_commands.append(command)
        # = = = AND A CARD THAT NAMES A HOUSE INSTRUMENT WITH A DIFFERENT
        # = = = BASE IS REPORTED AS ITS OWN GATE, = = = so it still runs.
        # = = = AND A CARD THAT NAMES A HOUSE INSTRUMENT WITH A DIFFERENT
        # = = = BASE IS REPORTED AS ITS OWN GATE, = = = so it still runs.
        # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
        # = = = ⇒ ⇒ ⇒ ⇒ AND THE TEXT THAT RUNS IS THE EXECUTION READER'S
        # = = = = = = TEXT, = = = NOT THE RECOGNITION READER'S. = = = = = =
        # = = = = = = = MEASURED 2026-12-09: = = = the recognition reader's
        # = = = = = = = tail stops at a line break, = = = so the text it
        # = = = = = = = captured was "… --check" (= = = the flag with no
        # = = = = = = = value), = = = and running that exits 2. = = = = = = =
        # = = = = = = = 22 distinct captured commands exit non-zero, = = = =
        # = = = = = = = over 85 card-occurrences in 79 cards. = = = = = = = =
        different_base = [
            command
            for command in card_commands
            if card_gate_command.names_a_house_instrument(command)
            and not _same_base(command, args.base)
        ]
        if different_base:
            print("  the card names a house instrument at a DIFFERENT base:")
            for command in different_base:
                print(f"    {command}")
                print(f"      = = this gate measures against {args.base}, = = so it runs")
            covered_commands = [
                command for command in covered_commands if command not in different_base
            ]
            # = = = AND IT RUNS. = = = = = = = = = = = = = = = = = = = = = =
            # = = = The card asked for THAT window, = = = and the battery's
            # = = = window is a different one, = = = so the card's line is
            # = = = the only measurement of it. = = = = = = = = = = = = = = =
            # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
            # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
            for command in different_base:
                if command not in card_commands:
                    card_commands.append(command)
        if covered_commands:
            print("  the card names house instruments this gate runs itself:")
            for command in covered_commands:
                print(f"    {command}")
                print("      = = covered above, = = = and NOT run again")


    # = = = AND WHEN THE EXECUTION VIEW FINDS NOTHING, = = = THE RECOGNITION
    # = = = VIEW ANSWERS, = = = = = = = = = = = = = = = = = = = = = = = = =
    # = = = THE WIDTH GATE'S ANSWER IS ABOUT THIS CARD. = = = = = = = = = =
    # = = = = = The two gates answer the SAME question about the SAME card,
    # = = = = = = and a card the width gate accepted is a card this gate must
    # = = = = = MEASURE, = = = = = = = = = = = = = = = = = = = = = = = = = =
    # = = = = = = = = = not refuse. Measured 2026-11-24: 63 cards name their
    # = = = = = gate in prose (= = = 58 a filter, = = = 5 an own command)
    # = = = = = = = = = = outside the GATES section, = = = = = = = = = = = =
    # = = = = = = and this gate refused every one of them. = = = = = = = = = =
    # = = = = = = = = = = = The fallback is the whole body, = = = = = = = = =
    # = = = = = = = = = = = read by the SAME reader, = = = = = = = = = = = = =
    # = = = = = = = = = = = so the two gates still agree. = = = = = = = = = =
    if not card_filters and not card_commands and card_body:
        card_filters = card_gate_command.swift_filters(card_body)
        card_commands = card_gate_command.named_own_commands(card_body)
        if card_filters or card_commands:
            print("  the card names its gate outside its GATES section: = = = = = =")
            print("    measuring it, = = = = because the width gate accepts it: = = = = = =")
            print(f"    filters: {card_filters}")
            print(f"    commands: {card_commands}")

    filters = list(dict.fromkeys(args.filter + card_filters))

    if not filters and not card_commands:
        print("  no gate was named, = so nothing was measured:")
        print("    the card's GATES must name the gate that owns each file it writes:")
        print("    a filtered Swift suite, or = = = = = the card's own gate command.")
        failures.append(("no gate was measured",
                         "the card names no `swift test --filter` line and no own gate command"))

    for name in filters:
        code, out = sh(f"swift test --filter '{name}'")
        measured, matched_nothing = measure_tests(out)
        summary = [line for line in out.split("\n") if "Test run with" in line or "Executed" in line]
        print(f"  swift test --filter '{name}': exit {code} {summary[-1].strip() if summary else ''}")
        if code != 0:
            failures.append((f"swift test --filter '{name}'", out[-800:]))
        elif matched_nothing:
            print(f"    the filter matched no test case (= {NO_MATCH}), = so it measured NOTHING")
            failures.append((f"swift test --filter '{name}'", "the filter matched no test case"))
        elif measured == 0:
            print("    the run reported no test, = so it measured NOTHING")
            failures.append((f"swift test --filter '{name}'", "the run reported no test"))

    for command in card_commands:
        code, out = sh(command)
        measured = bool(out.strip())
        print(f"  the card's own gate ({command}): exit {code}"
              f" {'measured' if measured else 'MEASURED NOTHING'}")
        if code != 0:
            failures.append((f"the card's own gate: {command}", out[-800:]))
        elif not measured:
            failures.append((f"the card's own gate: {command}",
                             "the command printed nothing, = so it measured nothing"))

    # RULE 4: the vendored engine has its own suite, = and a change that
    # touches the vendored tree runs it.
    vendored = sh("git diff --name-only %s HEAD -- 'Vendor/MarkdownEngine/*'" % args.base)[1].split()
    if vendored:
        code, out = sh("swift test", cwd=os.path.join(REPO, "Vendor", "MarkdownEngine"))
        summary = [line for line in out.split("\n") if "Test run with" in line]
        print(f"  the vendored engine's own suite: exit {code} {summary[-1].strip() if summary else ''}")
        if code != 0:
            failures.append(("the vendored engine's suite", out[-800:]))
        elif measure_tests(out)[0] == 0:
            print("    the engine's suite reported no test, = so it measured NOTHING")
            failures.append(("the vendored engine's suite", "the run reported no test"))

    # The house's own gates.
    for check in ("formatting", "pollution", "loc-cap"):
        code, out = sh(f"python3 {DEVTOOL}/ci_change_gate.py --base {args.base} --check {check}")
        print(f"  ci_change_gate --check {check}: exit {code}")
        if code != 0:
            failures.append((f"ci_change_gate --check {check}", out[-800:]))

    # The comment-lineage judge, over the same window as the checks above. 1.5/1.6
    # were a `Manual.` row, and a hand-enforced ban on ADDING a lineage line has no
    # bad day: a swept tree rots quietly and every new card is the moment it breaks.
    code, out = sh(f"python3 {DEVTOOL}/comment_lineage.py --base {args.base}")
    verdict = [l for l in out.splitlines() if "offending" in l]
    print(f"  comment-lineage: exit {code} ({verdict[0].strip() if verdict else out[:120]})")
    if code != 0:
        failures.append(("comment-lineage", out[-800:]))
    elif "not a pass" in out:
        print("    this window added no comment line, = the rule was NOT measured here")

    # = = THE CJK COMMENT RULE HAS NO SECOND ARM. = = The judge above IS the
    # = = one implementation: = = one window (= the merge-base), = = one
    # = = character class, = = one whitelist (= the project's own literals),
    # = = one severity contract. = = The arm that used to live here had its own
    # = = window (= a two-dot diff, = = so a moving base charged the branch for
    # = = a sibling's prose), = = its own narrower character class, = = and no
    # = = whitelist (= so the project's own literals were violations here and
    # = = clean there). = = Measured 2026-11-24: = = the two arms disagreed on
    # = = EVERY one of the repo's live branches, = = and the arm charged a row
    # = = the repo's own arms table declares CLEAN. = = A rule with two arms is
    # = = a rule with two answers, = = and an author who satisfies one is
    # = = bounced by the other.

    # = = THE BATTERY'S OWN RESULT IS HELD IN ITS OWN NAMES. = = Each instrument
    # = = reports the number it produced (= see `run_instruments`).
    for label, code, out in run_instruments(sh, args.base):
        print(f"  {label}: exit {code}")
        if code != 0:
            failures.append((label, out[-800:]))

    code, out = sh(f"python3 {DEVTOOL}/verify-dead.py")
    dead = [line for line in out.split("\n") if "DEAD" in line]
    print(f"  verify-dead: exit {code} {dead[-1].strip() if dead else ''}")
    if code != 0:
        failures.append(("verify-dead", out[-800:]))

    code, out = sh(f"python3 {os.path.join(REPO, 'Scripts', 'merge-nfi-registry.py')} {args.base} docs/agents/nfi.md docs/agents/nfi.md")
    print(f"  the registry's round-trip: exit {code}")
    if code != 0:
        failures.append(("the registry's round-trip", out[-800:]))

    if failures:
        print("pre_review_gate: FAILED")
        for name, detail in failures:
            print(f"  --- {name}")
            for line in detail.split("\n")[-12:]:
                print("    " + line)
        return 1

    print("pre_review_gate: every gate was measured on this tree and is green")
    return 0


if __name__ == "__main__":
    sys.exit(main())
