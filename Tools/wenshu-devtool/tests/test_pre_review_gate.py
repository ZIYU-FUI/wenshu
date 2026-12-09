#!/usr/bin/env python3
"""test_pre_review_gate.py — the pre-review gate's own test suite.

Every case runs on FIXTURE text, = so the tests stay valid when the real
test output changes. = The cases are the ways this gate can be wrong, =
and each one is measured against the gate's own claims:

  1. a run that reported a test is a run that MEASURED something.
  2. a run that matched NO test case measured nothing (= the hole this
     gate exists to close: = `swift test --filter` on a renamed suite
     exits 0, = prints no summary, = and prints a warning, = and a
     reader that reads only the exit code calls that a PASS).
  3. a run that reported no test at all measured nothing.
  4. a card's filter line is read in BOTH quote styles (= a card
     written with double quotes names the same suite as one written with
     single quotes).
  5. a card's filter line the reader CANNOT parse is named (= the card
     asked for a gate that did not run, = and the reader must say so).
  6. THE COMMENT RULES HAVE ONE IMPLEMENTATION. = The reader that decides
     what a comment is, = the CJK pattern, = and the audit of the comment
     rules live in the judge (= `comment_lineage.py`), = and this gate
     carries none of them: = a rule with two arms is a rule with two
     answers, = and the author who satisfies one is bounced by the other
     (= measured 2026-11-24 on every live branch).
  7. the gate CALLS that one implementation (= the judge is on the path
     a branch takes to the review lane).

The numbered cases continue in `main()` past this list, = and the list stops
at eleven on purpose: = the run prints `N/M cases passed`, = so the count is
read from the gate's own output and never from prose that a later case makes
stale.

Run:  python3 Tools/wenshu-devtool/tests/test_pre_review_gate.py
Exit: 0 = every case passed, 1 = at least one case failed.
"""
from __future__ import annotations

import contextlib
import importlib.util
import io
import os
import sys
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "pre_review_gate.py"

# The gate's own sibling reader (= `card_gate_command.py`) is on the path
# the tool puts it on, so the suite reads the ONE reader the tool reads.
sys.path.insert(0, str(TOOL.parent))
import card_gate_command as cgc  # noqa: E402

spec = importlib.util.spec_from_file_location("pre_review_gate", TOOL)
assert spec is not None and spec.loader is not None
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)


def _removal_loop_keeps(command: str) -> bool:
    """Does the removal loop keep this command in the list it RUNS?

    The loop is the battery's own code, = so the arm runs it against a card
    whose GATES section names this command, = and reads whether the command
    is still in the list the battery will run. = = The loop is reached
    through `main()`, = so the arm runs `main()` and reads what it prints.
    """
    card = "## GATES\n\n- `" + command + "`\n"
    import tempfile

    with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False) as handle:
        handle.write(card)
        path = handle.name
    real_sh, real_argv = vars(gate)["sh"], sys.argv
    buf = io.StringIO()

    def _stub(inner_command, cwd=None):
        if inner_command == "git status --porcelain":
            return 0, ""
        return 0, "Build complete!"

    try:
        vars(gate)["sh"] = _stub
        sys.argv = ["pre_review_gate.py", "--card", path, "--base", "HEAD~1"]
        with contextlib.redirect_stdout(buf):
            gate.main()
    finally:
        vars(gate)["sh"], sys.argv = real_sh, real_argv
        os.unlink(path)
    printed = buf.getvalue()
    if "the card names house instruments this gate runs itself" in printed:
        # = = = the loop called it covered (= = = dropped it), = = = and that
        # = = = is the defect this arm holds open.
        return False
    return command in printed or "the card's own gate" in printed



def _battery_skips_the_placeholder() -> bool:
    """Does the battery skip a placeholder command (= = and print that it did)?

    The arm reads the battery's OWN output, = = because the rule is that a
    skip is REPORTED: = = a silent skip is a hole. = = So the arm needs both
    halves: = = the placeholder command was not run, = = and the battery
    named it.
    """
    card = (
        "## GATES\n\n"
        "- `python3 Tools/wenshu-devtool/pre_review_gate.py --base HEAD~1 "
        "--card <a card naming a filter>`\n"
    )
    import tempfile

    with tempfile.NamedTemporaryFile("w", suffix=".md", delete=False) as handle:
        handle.write(card)
        path = handle.name
    real_sh, real_argv = vars(gate)["sh"], sys.argv
    buf = io.StringIO()

    def _stub(inner_command, cwd=None):
        if inner_command == "git status --porcelain":
            return 0, ""
        return 0, "Build complete!"

    try:
        vars(gate)["sh"] = _stub
        sys.argv = ["pre_review_gate.py", "--card", path, "--base", "HEAD~1"]
        with contextlib.redirect_stdout(buf):
            gate.main()
    finally:
        vars(gate)["sh"], sys.argv = real_sh, real_argv
        os.unlink(path)
    printed = buf.getvalue()
    # = = = the placeholder must be NAMED as skipped, = = = and it must not
    # = = = appear among the commands the battery RAN.
    named = "PLACEHOLDER" in printed
    ran_it = any(
        line.startswith("  the card's own gate (") and "<a card naming a filter>" in line
        for line in printed.splitlines()
    )
    covered = any(
        "<a card naming a filter>" in line and "covered above" in printed
        for line in printed.splitlines()
    )
    return named and not ran_it and not covered


PASSED: list[bool] = []


def case(name: str, ok: bool, detail: str = "") -> bool:
    print(("  PASS  " if ok else "  FAIL  ") + name + (f"  [{detail}]" if detail else ""))
    PASSED.append(bool(ok))
    return bool(ok)


SWIFT_TESTING_SUMMARY = "Test run with 23 tests in 1 suite passed after 0.004 seconds."
XCTEST_SUMMARY = "Executed 24 tests, with 0 failures (0 unexpected) in 0.026 (0.027) seconds"
NO_MATCH_OUTPUT = "warning: No matching test cases were run"

CARD_SINGLE = """## GATES

- `swift test --filter 'BookStyleSheetTests|EngineStyleSheetBridgeTests'`
"""

CARD_DOUBLE = """## GATES

- `swift test --filter "BookStyleSheetTests|EngineStyleSheetBridgeTests"`
"""

# = = = A filter line with NO SUITE NAME. = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = The old reader's fixture was an UNQUOTED name, = = =
# = = = = = = = = = = = = and the reader now reads that spelling (= = = = = = =
# = = = = = = = = = = = = the quoted-only reader is the one that could not
# = = = = = = = = = = = = parse it), = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = so the line that is still unreadable is the one
# = = = = = = = = = = = = that names no suite at all.
CARD_UNPARSED = """## GATES

- swift test --filter
"""

# = = = THE SAME GATE, WITH THE SUITE NAME BARE. = = = = = = = = = = = = = =
CARD_BARE_NAME = """## GATES

- swift test --filter BookStyleSheetTests
"""

# A card whose WHY merely MENTIONS the phrase, = and whose GATES
# section is clean. = The old reader lifted the prose mention as a
# filter and ran it, = and named the prose line as unreadable, = so the
# card failed for its own explanation.
CARD_PROSE_ONLY = """## WHY

= = `pre_review_gate.py` read only the EXIT CODE of each
`swift test --filter`.

## GATES

- `swift build --build-tests`
- `swift test --filter 'BookStyleSheetTests'`
"""

# A card that quotes a filter in its prose (= as the shape of a broken
# card), = and names its real suite in GATES. = The old reader lifted
# BOTH, = so it ran a suite the card never asked for.
CARD_PROSE_QUOTES = """## WHY

= = the broken card named `swift test --filter 'RenamedSuitesV2'`.

## GATES

- `swift test --filter 'BookStyleSheetTests'`
"""

# The same shape, = on a card with NO GATES heading (= so the reader
# falls back to the whole body). = = This is the case that pins the
# command-line check on its own: = the scope cannot help here, = so the
# prose line must be recognised as prose (= = not as a command to run).
CARD_NO_GATES = """## GOAL

= = the broken card named the suite as `swift test --filter 'RenamedSuitesV2'`, = and the working one as `swift test --filter 'BookStyleSheetTests'`.

## THE COMMANDS

- `swift build --build-tests`
- `swift test --filter 'BookStyleSheetTests'`
"""

# A card that names its suite in a MARKDOWN TABLE ROW. = A table row is
# a DECLARATION (= not prose), = so the reader must lift the filter out
# of it. = The shape is the one that reopened the vacuous green: = the
# suite in the table matches nothing, = and a reader that drops the row
# measures the other suite and declares every gate green.
CARD_TABLE_ROW = """## GOAL

A verdict on a card whose suite is named in a table.

## GATES

| the gate | what it proves |
|---|---|
| `swift test --filter 'RenamedSuitesV2'` | the suite that matches nothing |
| `swift test --filter 'StyleSheetWiringTests'` | the suite that passes |
"""

def main() -> int:
    print("test_pre_review_gate: the pre-review gate's own cases")

    # 1. a run that reported a test measured something.
    measured, matched_nothing = gate.measure_tests(SWIFT_TESTING_SUMMARY + "\n" + XCTEST_SUMMARY)
    case(
        "a run that reported a test is a run that MEASURED something",
        measured > 0 and not matched_nothing,
        f"measured={measured} matched_nothing={matched_nothing}",
    )

    # 2. the hole: a filter that matched nothing exits 0 and measures nothing.
    measured, matched_nothing = gate.measure_tests(NO_MATCH_OUTPUT)
    case(
        "a run that matched NO test case measured NOTHING (= and said so)",
        measured == 0 and matched_nothing,
        f"measured={measured} matched_nothing={matched_nothing}",
    )

    # 3. a run that reported no test at all measured nothing.
    measured, matched_nothing = gate.measure_tests("Build complete!\n")
    case(
        "a run that reported no test at all measured NOTHING",
        measured == 0 and not matched_nothing,
        f"measured={measured} matched_nothing={matched_nothing}",
    )

    # 4. both quote styles are read.
    single, unparsed = cgc.gate_filters(CARD_SINGLE)
    double, unparsed_double = cgc.gate_filters(CARD_DOUBLE)
    case(
        "a card's filter line is read in BOTH quote styles",
        single == ["BookStyleSheetTests|EngineStyleSheetBridgeTests"]
        and double == ["BookStyleSheetTests|EngineStyleSheetBridgeTests"]
        and not unparsed
        and not unparsed_double,
        f"single={single} double={double}",
    )

    # 5. an unreadable filter line is named.
    _, unparsed = cgc.gate_filters(CARD_UNPARSED)
    case(
        "a card's filter line the reader CANNOT parse is named",
        len(unparsed) == 1 and "swift test --filter" in unparsed[0],
        f"unparsed={unparsed}",
    )

    bare, bare_unparsed = cgc.gate_filters(CARD_BARE_NAME)
    case(
        "a filter with a BARE suite name is read (= not named unreadable)",
        bare == ["BookStyleSheetTests"] and not bare_unparsed,
        f"bare={bare} unparsed={bare_unparsed}",
    )

    # 12. a PROSE mention is not a gate line (= and is not named).
    filters, unparsed = cgc.gate_filters(CARD_PROSE_ONLY)
    case(
        "a PROSE mention of the phrase is not a gate line (= and is not named)",
        filters == ["BookStyleSheetTests"] and not unparsed,
        f"filters={filters} unparsed={unparsed}",
    )

    # 13. a filter QUOTED in prose is not lifted (= the card never asked for it).
    filters, unparsed = cgc.gate_filters(CARD_PROSE_QUOTES)
    case(
        "a filter QUOTED in prose is NOT lifted (= the card never asked for that suite)",
        filters == ["BookStyleSheetTests"] and not unparsed,
        f"filters={filters} unparsed={unparsed}",
    )

    # 13b. a prose mention on a card with NO GATES heading (= the scope
    #      cannot help, = so the command-line check is what stops it).
    filters, unparsed = cgc.gate_filters(CARD_NO_GATES)
    case(
        "a PROSE mention is not a gate line (= even with no GATES section)",
        filters == ["BookStyleSheetTests"] and not unparsed,
        f"filters={filters} unparsed={unparsed}",
    )

    # 19. THE COMMENT RULES HAVE ONE IMPLEMENTATION, = and this file is the
    #     proof: = the gate that runs BEFORE the review lane must not carry a
    #     second reader of comments, = a second CJK pattern, = or a second
    #     audit of the same rule. = = A rule with two arms is a rule with two
    #     answers, = and the author who satisfies one is bounced by the other
    #     (= measured 2026-11-24: = the two arms disagreed on EVERY live
    #     branch, = and one arm charged a row the repo's own arms table
    #     declares CLEAN).
    own_source = TOOL.read_text(encoding="utf-8")
    judge_source = (TOOL.parent / "comment_lineage.py").read_text(encoding="utf-8")
    case(
        "the pre-review gate carries NO second comment-rule implementation",
        "cjk_audit" not in own_source
        and "CJK = re.compile" not in own_source
        and "def comment_parts" not in own_source
        and "def comment_lines" not in own_source,
        "the gate still carries its own reader or pattern",
    )
    case(
        "and the ONE implementation is the judge (= the gate calls it)",
        "comment_lineage.py" in own_source
        and "CJK = re.compile" in judge_source
        and "def comment_text" in judge_source,
        "the judge does not carry the pattern or the reader",
    )

    # 20. a suite named in a MARKDOWN TABLE ROW is lifted (= a table row
    #     is a declaration, = and dropping it would measure nothing).
    filters, unparsed = cgc.gate_filters(CARD_TABLE_ROW)
    case(
        "a suite named in a TABLE ROW is lifted (= the row is a declaration)",
        "RenamedSuitesV2" in filters and "StyleSheetWiringTests" in filters and not unparsed,
        f"filters={filters} unparsed={unparsed}",
    )

    # 20. the gate's OWN loop keeps each instrument's exit code beside its own
    #     label (= `run_instruments` returns one tuple per instrument, and the
    #     printed line and the failure name are read from that same tuple, = so
    #     a red battery cannot be reported as the LOC checker's verdict. The
    #     laundering this pins was once live: two assignments to one `code, out`
    #     pair made the battery's line quote the LOC checker's exit code).
    def _stub(command, cwd=None):
        if command == "git status --porcelain":
            return 0, ""
        if "test_comment_lineage_gate.py" in command:
            return 1, "the battery's own output"
        if "nfi-loc-check.py" in command:
            return 0, "5 row(s) checked"
        if command == "swift build --build-tests":
            return 0, "Build complete!"
        return 0, ""

    real_sh, real_argv = vars(gate)["sh"], sys.argv
    buf = io.StringIO()
    try:
        vars(gate)["sh"] = _stub
        sys.argv = ["pre_review_gate.py", "--base", "HEAD~1"]
        with contextlib.redirect_stdout(buf):
            gate.main()
    finally:
        vars(gate)["sh"], sys.argv = real_sh, real_argv
    printed = buf.getvalue()
    shown = {line.split(":")[0].strip(): line.strip() for line in printed.split("\n") if ": exit" in line}
    case(
        "the gate's loop prints each instrument's OWN exit code (= and names the red one by its own label)",
        shown.get("the comment-lineage battery", "").endswith("exit 1")
        and shown.get("nfi-loc-check", "").endswith("exit 0")
        and "--- the comment-lineage battery" in printed,
        f"battery={shown.get('the comment-lineage battery')!r} loc={shown.get('nfi-loc-check')!r}",
    )

    # = = = THE REMOVAL LOOP MUST NOT DROP A CARD'S OWN NARROW SUITE. = = =
    # = = = MEASURED 2026-12-09: = = = the loop's old test was a SUBSTRING
    # = = = test (= = = "pre_review_gate.py" in "tests/test_pre_review_gate.py"),
    # = = = so the card's OWN suite was dropped and never run, = = = and the
    # = = = battery said "covered above" for a program it does not run. = = =
    case(
        "the removal loop keeps a card's OWN narrow suite (= = and does not call it a house instrument)",
        not cgc.names_a_house_instrument(
            "python3 Tools/wenshu-devtool/tests/test_pre_review_gate.py"
        )
        and not cgc.names_a_house_instrument(
            "python3 Tools/wenshu-devtool/tests/test_ci_change_gate.py"
        ),
        "the reader must not read a card's own suite as the battery's program",
    )
    # = = = THE LOOP ITSELF, = = = NOT ONLY THE READER IT CALLS. = = = = = =
    # = = = MEASURED 2026-12-09: = = = the loop dropped the card's own
    # = = = suite and the battery said "covered above" for a program it does
    # = = = not run, = = = so the suite was never measured. = = = = = = = = =
    # = = = ⇒ ⇒ ⇒ AND THE ARM READS THE LOOP'S OWN EFFECT: = = = = = = = =
    case(
        "the removal loop does NOT drop a card's own suite from the commands it RUNS",
        _removal_loop_keeps(
            "python3 Tools/wenshu-devtool/tests/test_pre_review_gate.py"
        ),
        "the suite the card names must still be in the list the battery runs",
    )
    case(
        "the reader still calls the battery's OWN programs house instruments",
        all(
            cgc.names_a_house_instrument(command)
            for command in (
                "python3 Tools/wenshu-devtool/ci_change_gate.py --base main --check formatting",
                "python3 Tools/wenshu-devtool/comment_lineage.py --base main",
                "python3 Tools/wenshu-devtool/nfi-loc-check.py --base main",
                "python3 Tools/wenshu-devtool/verify-dead.py",
                "python3 Tools/wenshu-devtool/merge-nfi-registry.py",
                "python3 Tools/wenshu-devtool/pre_review_gate.py --base main",
                "python3 Tools/wenshu-devtool/tests/test_comment_lineage_gate.py",
            )
        ),
        "the battery's own programs must still be recognised",
    )

    # = = = A WRAPPED COMMAND IS CAPTURED WHOLE. = = = = = = = = = = = = = =
    # = = = MEASURED 2026-12-09 (the review lane's board-wide measurement): =
    # = = = 50 board cards write the command and put the flag's VALUE on the
    # = = = next line, = = = and the reader stopped at the line break, = = = so
    # = = = the captured text was "… --check" (= = = no value) and running it
    # = = = exited 2. = = = = = = = = = = = = = = = = = = = = = = = = = = =
    case(
        "a command WRAPPED across lines is captured with its flag's value",
        cgc.house_instrument_commands(
            "1. `python3 Tools/wenshu-devtool/ci_change_gate.py --base main --check\n"
            "   formatting` -> exit 0"
        )
        == ["python3 Tools/wenshu-devtool/ci_change_gate.py --base main --check formatting"],
        "the captured text must be the whole command",
    )
    case(
        "a command's RESULT is not part of the command",
        cgc.house_instrument_commands(
            "- `python3 Tools/wenshu-devtool/ci_change_gate.py --base main --check formatting` "
            "-> formatting: the change adds no unformatted line exit 0"
        )
        == ["python3 Tools/wenshu-devtool/ci_change_gate.py --base main --check formatting"],
        "the result must be cut off",
    )
    case(
        "a command's PROSE RESULT is not part of the command (= = and the prose has no comment and no full stop)",
        cgc.house_instrument_commands(
            "- `python3 Tools/wenshu-devtool/verify-dead.py --ui-components` "
            "-> ui-components: 3 declarations checked, all alive exit 0"
        )
        == ["python3 Tools/wenshu-devtool/verify-dead.py --ui-components"],
        "the prose after the arrow must not become the command's arguments",
    )
    case(
        "a WRAPPED command's RESULT is not part of the command",
        cgc.house_instrument_commands(
            "- `python3 Tools/wenshu-devtool/nfi-loc-check.py --base main\n"
            "   -> nfi-loc-check: 1 row checked, exit 0`"
        )
        == ["python3 Tools/wenshu-devtool/nfi-loc-check.py --base main"],
        "the arrow alone must end the command",
    )
    case(
        "a command's TRAILING COMMENT is not part of the command",
        cgc.house_instrument_commands(
            "- `python3 Tools/wenshu-devtool/verify-dead.py --ui-components "
            "# must scan a non-zero file count, exit 0`"
        )
        == ["python3 Tools/wenshu-devtool/verify-dead.py --ui-components"],
        "a comment is prose, not an argument",
    )
    case(
        "the NEXT command on a wrapped line is not part of this command",
        cgc.house_instrument_commands(
            "- `python3 Tools/wenshu-devtool/verify-dead.py --ui-components\n"
            "   bash Tools/wenshu-devtool/tests/test_nfi_registry.sh`"
        )
        == ["python3 Tools/wenshu-devtool/verify-dead.py --ui-components"],
        "a second command must not be read as this one's arguments",
    )

    # = = = A PLACEHOLDER IS NOT A COMMAND. = = = = = = = = = = = = = = = =
    # = = = MEASURED 2026-12-09: = = = a card writes its gate with a
    # = = = placeholder where a value goes, = = = and the battery ran it,
    # = = = and the shell's syntax error became a failed gate. = = = = = = =
    case(
        "a command with a PLACEHOLDER is recognised as a placeholder",
        cgc.is_a_placeholder(
            "python3 Tools/wenshu-devtool/pre_review_gate.py --base a46c77a90e --card <a card naming a filter>"
        )
        and cgc.is_a_placeholder(
            "python3 Tools/wenshu-devtool/pre_review_gate.py --base a46c77a90e --card <card>"
        ),
        "a placeholder must be recognised",
    )
    case(
        "a command WITHOUT a placeholder is not one",
        not cgc.is_a_placeholder(
            "python3 Tools/wenshu-devtool/pre_review_gate.py --base a46c77a90e --card card.md"
        )
        and not cgc.is_a_placeholder(
            "python3 Tools/wenshu-devtool/tests/test_gate.py"
        ),
        "a real command must not be read as a placeholder",
    )
    case(
        "the battery SKIPS a placeholder command (= = and says so)",
        _battery_skips_the_placeholder(),
        "a placeholder must not be run as a gate",
    )

    case(
        "a WRAPPED command's RESULT is not part of the command",
        cgc.house_instrument_commands(
            "- `python3 Tools/wenshu-devtool/nfi-loc-check.py --base main\n"
            "   -> nfi-loc-check: 1 row checked, exit 0`"
        )
        == ["python3 Tools/wenshu-devtool/nfi-loc-check.py --base main"],
        "the arrow alone must end the command",
    )
    case(
        "a WRAPPED command's PROSE on the next line is not part of the command",
        cgc.house_instrument_commands(
            "- `python3 Tools/wenshu-devtool/nfi-loc-check.py --base main\n"
            "   = = the new file's registry row and its LOC cell`"
        )
        == ["python3 Tools/wenshu-devtool/nfi-loc-check.py --base main"],
        "the house's own parenthesis is the result's separator",
    )
    case(
        "a PROSE line that mentions an instrument is not a gate line",
        cgc.house_instrument_commands(
            "the row now names the house's own audit: = = `pre_review_gate.py "
            "--base 41b82a8fa` exits 1 on the CJK audit"
        )
        == [],
        "a sentence about the instrument is not the instrument",
    )
    case(
        "the NEXT command on a wrapped line is not part of this command",
        cgc.house_instrument_commands(
            "- `python3 Tools/wenshu-devtool/verify-dead.py --ui-components\n"
            "   bash Tools/wenshu-devtool/tests/test_nfi_registry.sh`"
        )
        == ["python3 Tools/wenshu-devtool/verify-dead.py --ui-components"],
        "a second command must not be read as this one's arguments",
    )
    case(
        "a command with a PLACEHOLDER is not a house instrument",
        not cgc.names_a_house_instrument(
            "python3 Tools/wenshu-devtool/pre_review_gate.py --base a46c77a90e --card <a card>"
        ),
        "a placeholder is not a value, = = so the line names no run",
    )

    # = = = THE BATTERY COVERS ONLY THE MEASUREMENT IT MAKES. = = = = = = =
    # = = = MEASURED 2026-12-09: = = = the removal loop covered a card's
    # = = = copy of a house instrument whatever its ARGUMENTS were, = = = and
    # = = = the battery runs ONE shape of each program (= = = `verify-dead.py`
    # = = = with no arguments, = = = `ci_change_gate.py --base B --check X`),
    # = = = = = so `verify-dead.py SomeFile.swift` (= = = = which measures ONE
    # = = = = file) was covered by `verify-dead.py` (= = = = which measures the
    # = = = = tree), = = = = and the measurement was dropped: = = = = 300
    # = = = = card/command pairs over the review lane. = = = = = = = = = = =
    case(
        "the battery covers a card's copy of the measurement it MAKES",
        gate._the_battery_runs_this_shape(
            "python3 Tools/wenshu-devtool/verify-dead.py", "HEAD~1"
        ),
        "the battery runs verify-dead.py with no arguments",
    )
    case(
        "the battery does NOT cover a DIFFERENT shape of the same program",
        not gate._the_battery_runs_this_shape(
            "python3 Tools/wenshu-devtool/verify-dead.py Sources/WenshuApp/Shared/UI/PaneTabStripWidth.swift",
            "HEAD~1",
        ),
        "a measurement over ONE file is not the measurement over the tree",
    )
    case(
        "the battery does NOT cover a house instrument over a DIFFERENT window",
        not gate._the_battery_runs_this_shape(
            "python3 Tools/wenshu-devtool/ci_change_gate.py --base main --check formatting",
            "HEAD~1",
        ),
        "a different base is a different window",
    )
    case(
        "the battery covers the card's copy of the ci_change_gate measurement it makes",
        gate._the_battery_runs_this_shape(
            "python3 Tools/wenshu-devtool/ci_change_gate.py --base HEAD~1 --check formatting",
            "HEAD~1",
        ),
        "the same program over the same window with the same arguments is covered",
    )

    failed = PASSED.count(False)
    print(f"test_pre_review_gate: {PASSED.count(True)}/{len(PASSED)} cases passed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
