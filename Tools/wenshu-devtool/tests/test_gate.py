#!/usr/bin/env python3
"""test_gate.py — the ONE gate entry point's own test suite.

Every case runs on FIXTURE text, = so the tests stay valid when the real
card bodies change. = The cases are the ways this tool can be wrong, = and
each one is measured against the tool's own claims:

  1. = AN UNKNOWN SUBCOMMAND MUST FAIL. = The same rule the tvOS project's
     `Tools/check.py` carries: = a gate tool that prints "all green" for a
     typo launders the typo into a pass.
  2. = NO COMMAND MUST FAIL. = A gate that measured nothing is not a green
     gate.
  3. = THE EFFECT DOES NOT CHANGE. = The battery's measurements stay the
     battery's measurements: = the SAME twelve, = named in ONE place, = and
     this tool reads that list from the battery rather than carrying a
     second copy.
  4. = A CARD'S COPY OF A HOUSE INSTRUMENT IS COVERED, = = NOT RUN TWICE.
     = The card names the measurement; = the battery makes it; = the reader
     is told so.
  5. = THE RECOGNITION READS A FENCED BLOCK. = A card puts its gate
     commands inside a code fence, = and the machine that cannot see the
     duplicate is why the reader ran it by hand: = 963 exact-duplicate gate
     calls (= 22% of the review lane's 4213) came from exactly this.
  6. = A CARD'S OWN NARROW GATE IS NOT A HOUSE INSTRUMENT. = The narrow
     suite (= the one that owns the file the card writes) is the card's
     gate, = and it must still run.
  7. = THE COVERAGE REPORT NAMES WHAT IT COVERS. = A reader that says
     "covered" without naming the measurement it covered is a claim the
     reader cannot check.

Run:  python3 Tools/wenshu-devtool/tests/test_gate.py
Exit: 0 = every case passed, 1 = at least one case failed.
"""

from __future__ import annotations

import importlib.util
import io
import sys
from contextlib import redirect_stdout
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "gate.py"

# The gate's own sibling reader (= `card_gate_command.py`) and the battery
# (= `pre_review_gate.py`) are on the path the tool puts them on, = so the
# suite reads the ONE reader and the ONE battery the tool reads.
sys.path.insert(0, str(TOOL.parent))
import card_gate_command as cgc  # noqa: E402
import pre_review_gate as battery  # noqa: E402

spec = importlib.util.spec_from_file_location("gate", TOOL)
assert spec is not None and spec.loader is not None
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)

PASSED: list[bool] = []


def case(name: str, ok: bool, detail: str = "") -> bool:
    print(("  PASS  " if ok else "  FAIL  ") + name + (f"  [{detail}]" if detail else ""))
    PASSED.append(bool(ok))
    return bool(ok)


# A card whose GATES section names the house's own instruments inside a
# CODE FENCE (= the shape the board's cards actually use) = plus its own
# narrow suite.
CARD_WITH_FENCED_INSTRUMENTS = """## WHAT TO BUILD

A verdict on `abc1234def5678`: the band gives its whole row to the copy.

## GATES

TO RUN (verbatim, from your worktree)

```
python3 Tools/wenshu-devtool/ci_change_gate.py --base main --check formatting
python3 Tools/wenshu-devtool/nfi-loc-check.py --base main
python3 Tools/wenshu-devtool/comment_lineage.py --base main
swift test --filter 'EditorStatusBar'
```
"""

# A card whose ONLY gate is its own narrow suite.
CARD_NARROW_ONLY = """## GATES

swift test --filter 'EditorStatusBar'
"""


def main() -> int:
    print("test_gate: the ONE gate entry point's own cases")

    # CASE 1: an unknown subcommand must FAIL.
    buffer = io.StringIO()
    with redirect_stdout(buffer):
        code = gate.main(["bogus"])
    case(
        "an unknown subcommand exits 2 (= and does not read as green)",
        code == 2,
        f"exit={code}",
    )

    # CASE 2: no command must FAIL.
    buffer = io.StringIO()
    with redirect_stdout(buffer):
        code = gate.main([])
    case("no command exits 2 (= = nothing was measured)", code == 2, f"exit={code}")

    # CASE 3: the EFFECT does not change = = the battery's own twelve.
    case(
        "the battery still names twelve measurements",
        len(battery.INSTRUMENTS) == 12,
        f"count={len(battery.INSTRUMENTS)}",
    )
    case(
        "this tool reads the battery's list (= = it carries no second copy)",
        list(gate.BATTERY_INSTRUMENTS) == list(battery.INSTRUMENTS),
        f"{len(gate.BATTERY_INSTRUMENTS)} instruments",
    )
    case(
        "this tool reads the battery's instrument programs (= = no second copy)",
        tuple(gate.HOUSE_INSTRUMENT_PROGRAMS)
        == tuple(getattr(battery, "HOUSE_INSTRUMENT_PROGRAMS", ())),
        f"{len(gate.HOUSE_INSTRUMENT_PROGRAMS)} programs",
    )

    # CASE 4: a card's copy of a house instrument is COVERED.
    covered = gate.covered_by_battery(CARD_WITH_FENCED_INSTRUMENTS)
    programs = [name for name, _ in covered]
    case(
        "the card's copy of a house instrument is covered",
        "ci_change_gate.py" in programs
        and "nfi-loc-check.py" in programs
        and "comment_lineage.py" in programs,
        f"covered={programs}",
    )
    case(
        "the coverage names what it covers (= = a reader can check it)",
        all(covers for _, covers in covered),
        f"{len(covered)} named",
    )

    # CASE 5: the recognition READS A FENCED BLOCK (= the shape cards use).
    fenced = cgc.house_instrument_commands(CARD_WITH_FENCED_INSTRUMENTS)
    case(
        "the reader sees a house instrument inside a code fence",
        any("ci_change_gate.py" in command for command in fenced),
        f"found {len(fenced)}",
    )

    # CASE 6: the card's OWN narrow gate is NOT a house instrument.
    case(
        "a card that names only its narrow suite has NO duplicate",
        gate.covered_by_battery(CARD_NARROW_ONLY) == [],
        f"{gate.covered_by_battery(CARD_NARROW_ONLY)}",
    )
    filters, _unparsed = cgc.gate_filters(CARD_NARROW_ONLY)
    case(
        "the narrow suite is still the card's gate",
        filters == ["EditorStatusBar"],
        f"filters={filters}",
    )

    # CASE 7: the coverage report names what it covers.
    buffer = io.StringIO()
    card_path = Path(__file__).resolve().parent / "_gate_fixture_card.md"
    try:
        card_path.write_text(CARD_WITH_FENCED_INSTRUMENTS, encoding="utf-8")
        with redirect_stdout(buffer):
            gate.print_coverage(str(card_path))
    finally:
        if card_path.exists():
            card_path.unlink()
    printed = buffer.getvalue()
    case(
        "the coverage report names the covered instruments",
        "ci_change_gate.py" in printed and "not run twice" in printed.lower()
        or "runs them once" in printed.lower(),
        "",
    )

    # CASE 8: the coverage is by (program, base). = A card that names a
    # house instrument over a DIFFERENT window is not covered by the
    # battery, = because that window is the only measurement of it.
    other_base = (
        "## GATES\n\n"
        "```\n"
        "python3 Tools/wenshu-devtool/ci_change_gate.py --base main --check formatting\n"
        "```\n"
    )
    same_base = (
        "## GATES\n\n"
        "```\n"
        "python3 Tools/wenshu-devtool/ci_change_gate.py --base abc1234 --check formatting\n"
        "```\n"
    )
    case(
        "a house instrument over a DIFFERENT base is NOT covered",
        gate.covered_by_battery(other_base, "abc1234") == [],
        f"{gate.covered_by_battery(other_base, 'abc1234')}",
    )
    case(
        "a house instrument over the SAME base IS covered",
        [name for name, _ in gate.covered_by_battery(same_base, "abc1234")]
        == ["ci_change_gate.py"],
        f"{gate.covered_by_battery(same_base, 'abc1234')}",
    )
    case(
        "a house instrument that names NO base reads the tree (= = covered)",
        [
            name
            for name, _ in gate.covered_by_battery(
                "## GATES\n\n```\npython3 Tools/wenshu-devtool/verify-dead.py\n```\n",
                "abc1234",
            )
        ]
        == ["verify-dead.py"],
        "",
    )

    # CASE 9: a card's OWN test suite is NOT a house instrument. = The
    # program name matches whole, = so "test_pre_review_gate.py" is not
    # "pre_review_gate.py" inside it, = and reporting a card's own suite as
    # a house instrument tells the reader to skip a suite it must run.
    # (= `test_comment_lineage_gate.py` IS one, = = because the battery runs
    # = = it; = = the case is about the card's OWN suites, = = which are the
    # = = ones the battery does NOT run.)
    own_suite = (
        "## GATES\n\n"
        "```\n"
        "python3 Tools/wenshu-devtool/tests/test_pre_review_gate.py\n"
        "python3 Tools/wenshu-devtool/tests/test_gate_width_gate.py\n"
        "```\n"
    )
    case(
        "a card's own test suite is NOT a house instrument",
        cgc.house_instrument_commands(own_suite) == [],
        f"{cgc.house_instrument_commands(own_suite)}",
    )
    real = (
        "## GATES\n\n"
        "```\n"
        "python3 Tools/wenshu-devtool/pre_review_gate.py --base abc1234\n"
        "python3 Tools/wenshu-devtool/tests/test_comment_lineage_gate.py\n"
        "```\n"
    )
    case(
        "the battery's own programs ARE house instruments",
        sorted(
            name for name, _ in gate.covered_by_battery(real, "abc1234")
        )
        == ["pre_review_gate.py", "test_comment_lineage_gate.py"],
        f"{gate.covered_by_battery(real, 'abc1234')}",
    )

    print(f"test_gate: {PASSED.count(True)}/{len(PASSED)} cases passed")
    return 0 if all(PASSED) else 1


if __name__ == "__main__":
    sys.exit(main())
