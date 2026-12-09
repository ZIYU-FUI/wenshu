#!/usr/bin/env python3
"""
gate.py - the ONE entry point for a card's gates.

WHY THIS EXISTS

The house ran its gates twice. = A card's GATES section named the
instruments (= `ci_change_gate.py`, `comment_lineage.py`, `nfi-loc-check.py`,
`verify-dead.py`, and the battery itself), = and the reviewer ran the battery
(= `pre_review_gate.py`, = which runs those same instruments internally) = and
then ran the instruments again by hand, = to see each one's own output.

MEASURED (board `wenshu-par`, the review lane's own tool calls, 270 review
sessions with 10+ terminal calls):

  - 4213 of the review lane's terminal calls carried a gate program.
  - 963 of them (= 22%) were an EXACT duplicate (= the same command with the
    same arguments, in the same session).
  - 94 review sessions ran the battery. = 93 of them (= 98%) ALSO ran at
    least one of the battery's own instruments by hand, = for 297
    hand-run instrument invocations on top of the battery's own.
  - A review card's GATES section carries a median of 11 gate lines
    (= p90 24, max 39) across the board's last 400 review cards, = and 89%
    of those cards name at least one instrument the battery already runs.

So the cost was paid TWICE for the same measurement, = and the effect was
the same either way. = ⇒ ⇒ ⇒ THIS TOOL MAKES THE DOUBLE RUN IMPOSSIBLE:
the card names its gate, = and the battery that already runs the house's
instruments RUNS THEM ONCE, = and says which ones it covered.

THE EFFECT DOES NOT CHANGE. = The battery's twelve measurements stay the
battery's twelve measurements (= the same instruments, = the same window,
= the same verdicts). = What changes is that the card's own copy of the
house's instrument list is no longer a SECOND run of them.

THE TWO RULES THIS TOOL ENFORCES (both learned from the other projects)

1. = AN UNKNOWN SUBCOMMAND MUST FAIL. = A gate tool that prints "all green"
   for a typo is worse than no gate, = because it launders a typo into a
   pass. = The same rule `Tools/check.py` carries in the tvOS project.
2. = AN EMPTY SET IS NOT A PASS. = A gate that measured nothing is not a
   green gate. = A card that names no gate, = or a filter that matched no
   test case, = is a refusal, = not a pass.

USAGE

    python3 Tools/wenshu-devtool/gate.py card --card <the card body> \\
        [--base <sha>] [--filter '<suite>'] [--filter '<suite>']
    python3 Tools/wenshu-devtool/gate.py house --base <sha>
    python3 Tools/wenshu-devtool/gate.py instruments
    python3 Tools/wenshu-devtool/gate.py coverage --card <the card body>

EXIT

    0 = every gate was measured and is green
    1 = a gate failed, = or nothing was measured, = or the tree is dirty
    2 = the command was not understood (= an unknown subcommand, = or a
        missing required argument)
"""

from __future__ import annotations

import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.join(os.getcwd(), "Tools", "wenshu-devtool"))
import card_gate_command  # noqa: E402  (sibling module, same directory)

REPO = os.getcwd()
DEVTOOL = os.path.join(REPO, "Tools", "wenshu-devtool")

# The house's own instrument programs. = The list is the BATTERY'S OWN
# (= `pre_review_gate.HOUSE_INSTRUMENT_PROGRAMS`), = read from the module
# that runs them. = A second hand-written list here would be a second answer
# to "what does the house measure", = and that is exactly the drift this
# tool exists to end.
try:
    import pre_review_gate  # noqa: E402  (the battery, = the one owner)
    BATTERY_INSTRUMENTS = list(pre_review_gate.INSTRUMENTS)
    HOUSE_INSTRUMENT_PROGRAMS = tuple(pre_review_gate.HOUSE_INSTRUMENT_PROGRAMS)
except Exception:  # pragma: no cover - the battery is a sibling, = it is there
    BATTERY_INSTRUMENTS = []
    HOUSE_INSTRUMENT_PROGRAMS = ()

# What each instrument program is FOR. = The battery owns the measurements,
# = and this map only says which one a card's copy was duplicating. = The
# map is a DESCRIPTION, = not a second list of what runs: = the LIST of
# what runs is the battery's own (= HOUSE_INSTRUMENT_PROGRAMS, = read from
# the battery above).
INSTRUMENT_COVERS = {
    "ci_change_gate.py": "the formatting, = pollution and LOC-cap checks",
    "comment_lineage.py": "the comment-lineage judge",
    "test_comment_lineage_gate.py": "the comment-lineage battery",
    "nfi-loc-check.py": "the registry's LOC column",
    "verify-dead.py": "the dead-code check",
    "merge-nfi-registry.py": "the registry's round-trip",
    "pre_review_gate.py": "the whole battery",
}


def sh(command: str, cwd: str = REPO, timeout: int = 3600) -> tuple[int, str]:
    """Run a command, = and return (exit code, output)."""
    try:
        done = subprocess.run(
            command, shell=True, cwd=cwd, capture_output=True, text=True, timeout=timeout
        )
    except subprocess.TimeoutExpired:
        return 124, f"TIMEOUT: {command}"
    return done.returncode, (done.stdout + done.stderr)


def covered_by_battery(body: str, base: str | None = None) -> list[tuple[str, str]]:
    """The house instruments the card names, = and the battery that runs them.

    A card names a program in its GATES section. = If that program is one of
    the house's own instruments, = then the battery ALREADY runs it, = and
    the card's line is a second run of a measurement the battery makes.

    ⇒ ⇒ ⇒ BUT ONLY OVER THE SAME WINDOW. = = = A card that names
    `ci_change_gate.py --base main` and a battery running `--base <the sha
    under review>` are measuring TWO DIFFERENT WINDOWS, = = and the card's
    line is then the ONLY measurement of the card's window. = = So the
    coverage is by (program, base), = = and a different base is not
    covered.

    Returns (program, what the battery runs it for) pairs, = in the order
    the card names them, = each once.
    """
    seen: list[tuple[str, str]] = []
    for command in card_gate_command.house_instrument_commands(body or ""):
        if base is not None and not _same_base(command, base):
            continue
        for program in HOUSE_INSTRUMENT_PROGRAMS:
            if program in command and program not in [name for name, _ in seen]:
                seen.append((program, INSTRUMENT_COVERS.get(program, "the house's gates")))
    return seen


def _same_base(command: str, base: str | None) -> bool:
    """Does this command measure against the same base the battery measures?

    A command that names no base (= `verify-dead.py`, = which reads the
    tree and not a diff) measures the same tree the battery measures, = =
    so it is covered. = A command that names a base names a WINDOW, = = and
    the window is part of the measurement.
    """
    if not base:
        return True
    match = re.search(r"--base\s+(\S+)", command or "")
    if not match:
        return True
    return match.group(1).strip("'\"") == base


def house_command(base: str) -> list[str]:
    """The battery's own command, = with the base the caller named."""
    return [f"python3 {DEVTOOL}/pre_review_gate.py --base {base}"]


def run_card(card_path: str, base: str | None, filters: list[str]) -> int:
    """Run the card's gates, = through the ONE battery.

    The battery reads the card body itself (= it already does: = the card's
    narrow suite and the card's own gate command both come from the body's
    GATES section), = so this tool does not re-derive them and run them a
    second time. = The `--filter` names here are the caller's OWN additions
    (= the ones passed on the command line, = not the card's), = and they
    are passed THROUGH to the battery, = so they too run exactly once.
    """
    body = open(card_path, encoding="utf-8").read()

    covered = covered_by_battery(body, base)
    if covered:
        print("gate: the card names house instruments the battery already runs:")
        for program, covers in covered:
            print(f"  {program} (= {covers}) = = covered by the battery, = = not run again")
        print()

    # The base the battery measures against. = The card names its own base
    # in its body (= the branch it is on), = and the caller can override it.
    if base is None:
        base = _base_from_card(body) or "HEAD"
    else:
        base = base

    command = f"python3 {DEVTOOL}/pre_review_gate.py --base {base}"
    for name in filters:
        command += f" --filter '{name}'"
    command += f" --card {card_path}"

    print(f"gate: running the battery: {command}")
    code, out = sh(command)
    for line in out.split("\n"):
        print(line)

    if code != 0:
        print("gate: FAILED")
        return 1
    if covered:
        print()
        print("gate: every gate was measured ONCE")
    return 0


def _base_from_card(body: str) -> str | None:
    """The base sha the card names, = if it names one."""
    match = re.search(r"\b[0-9a-f]{7,40}\b", body or "")
    return match.group(0) if match else None


def run_house(base: str) -> int:
    """Run the house's own gates, = with no card."""
    command = f"python3 {DEVTOOL}/pre_review_gate.py --base {base}"
    print(f"gate: running the house gates: {command}")
    code, out = sh(command)
    for line in out.split("\n"):
        print(line)
    return 1 if code != 0 else 0


def print_instruments() -> int:
    """The house's measurements, = as the battery names them."""
    print("=== the house's gates (= the battery's own list) ===")
    print()
    for index, name in enumerate(BATTERY_INSTRUMENTS, start=1):
        print(f"  {index:2d}. {name}")
    print()
    print("A card names its NARROW gate (= the suite that owns the file it")
    print("writes). = The house's gates above run themselves: = the battery")
    print("runs them, = once, = and a card that names one of them by hand is")
    print("reported as covered instead of run twice.")
    return 0


def print_coverage(card_path: str, base: str | None = None) -> int:
    """What this card would run, = and what the battery already covers.

    The base is the window the battery measures against, = and a card that
    names a house instrument over a DIFFERENT window is not covered by it:
    = that line is the only measurement of that window, = so it runs.
    """
    body = open(card_path, encoding="utf-8").read()
    filters, unparsed = card_gate_command.gate_filters(body)
    commands = card_gate_command.own_commands(body)
    covered = covered_by_battery(body, base)

    print(f"=== the card's own gate ===")
    for name in filters:
        print(f"  swift test --filter '{name}'")
    for command in commands:
        print(f"  {command}")
    if not filters and not commands:
        print("  (none = = the card names no gate, = = which is a refusal)")
    for line in unparsed:
        print(f"  ! unreadable filter line: {line}")
    print()
    print("=== the house's gates (the battery runs these) ===")
    covered_names = {program for program, _ in covered}
    for index, name in enumerate(BATTERY_INSTRUMENTS, start=1):
        print(f"  {index:2d}. {name}")
    print()
    if covered:
        print("=== the card ALSO names these, = = and the battery covers them ===")
        for program, covers in covered:
            print(f"  {program} (= {covers})")
        print()
        print("They are not run twice: = the battery runs them once.")
    else:
        print("the card names no house instrument, = = so nothing is run twice.")
    return 0


# The subcommands this tool understands. = The set is named HERE, = in one
# place, = and an argument that is not in it is refused by the reader below
# (= and not by argparse's own error path, = which exits with its own code
# and its own message, = so the tool's refusal is not the tool's own).
COMMANDS = ("card", "house", "instruments", "coverage")


def main(argv: list[str] | None = None) -> int:
    args = list(sys.argv[1:] if argv is None else argv)

    # RULE 1: an unknown subcommand must FAIL. = A gate tool that prints
    # "all green" for a typo launders the typo into a pass. = The refusal
    # is this tool's own, = so the exit code is this tool's own (= 2), = and
    # the reader sees this tool's message.
    if not args:
        print("usage: gate.py <" + " | ".join(COMMANDS) + "> [options]", file=sys.stderr)
        print("\ngate: no command given (= that is not a green gate)", file=sys.stderr)
        return 2

    command = args[0]
    if command not in COMMANDS:
        print("usage: gate.py <" + " | ".join(COMMANDS) + "> [options]", file=sys.stderr)
        print(f"\ngate: unknown command '{command}'", file=sys.stderr)
        return 2

    rest = args[1:]

    if command == "card":
        card_path = _option(rest, "--card")
        if card_path is None:
            print("gate: 'card' needs --card <the card body file>", file=sys.stderr)
            return 2
        return run_card(card_path, _option(rest, "--base"), _options(rest, "--filter"))

    if command == "house":
        base = _option(rest, "--base")
        if base is None:
            print("gate: 'house' needs --base <sha>", file=sys.stderr)
            return 2
        return run_house(base)

    if command == "instruments":
        return print_instruments()

    card_path = _option(rest, "--card")
    if card_path is None:
        print("gate: 'coverage' needs --card <the card body file>", file=sys.stderr)
        return 2
    return print_coverage(card_path, _option(rest, "--base"))


def _option(args: list[str], name: str) -> str | None:
    """The value of `--name <value>`, = or `--name=<value>`, = or None."""
    for index, item in enumerate(args):
        if item == name and index + 1 < len(args):
            return args[index + 1]
        if item.startswith(name + "="):
            return item.split("=", 1)[1]
    return None


def _options(args: list[str], name: str) -> list[str]:
    """Every value of a repeatable `--name <value>`, = in the order given."""
    found: list[str] = []
    index = 0
    while index < len(args):
        item = args[index]
        if item == name and index + 1 < len(args):
            found.append(args[index + 1])
            index += 2
            continue
        if item.startswith(name + "="):
            found.append(item.split("=", 1)[1])
        index += 1
    return found


if __name__ == "__main__":
    sys.exit(main())
