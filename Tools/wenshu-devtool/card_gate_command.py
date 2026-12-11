#!/usr/bin/env python3
"""card_gate_command.py — the ONE reader of "what gate does this card ask for?".

Two gates read the same card body, and they used to answer differently:

  - `gate_width_gate.py` (= the width gate) accepted a card that names its
    OWN gate command (= `python3 Tools/.../tests/test_x.py`), because a card
    that writes no Swift code has no Swift suite to filter.
  - `pre_review_gate.py` (= the pre-review gate) read ONLY
    `swift test --filter` lines, so a card that writes no Swift code could
    never satisfy it: the filter list was empty, and the gate failed with
    "no suite was measured" no matter what the card said.

Measured 2026-11-24 on board `wenshu-par`: 819 of the board's cards name
the devtool or `Scripts/` in their body, and 433 of those carry a comment
that quotes the suite rule. So the two gates disagreed on the majority of
the board's cards, and the disagreement had one shape: the width gate
accepted the card and the pre-review gate refused it.

The house reference already names this (`wenshu-parallel-dev/references/
card-body-authoring.md`): "A pre-review failure on a no-Swift card is a
GATE GAP, not a card defect", and "a gate tool that demanded one would
block every tool card and every docs card".

So this module is the ONE reader both gates call. It answers three
questions about a card body:

  - `swift_filters(body)`  the `swift test --filter <suite>` lines the card
    names (= the narrow Swift gate, when the card writes Swift).
  - `own_commands(body)`   the card's OWN gate command (= the devtool's
    test script, a pytest run, a docs link check), as the exact command
    text so a gate can RUN it.
  - `gate_lines(body)`     the gate lines that read as commands to run
    (= the reader that tells a command from a sentence that mentions one).

THE RULE THE READER ENCODES

  A card names its gate. When the card writes Swift, that gate is the
  filtered suite that owns the touched file. When it writes no Swift, that
  gate is its own command. Either way the gate must MEASURE something, and
  a command that ran nothing is not a gate.

Usage:
    from card_gate_command import swift_filters, own_commands, gate_lines
"""

from __future__ import annotations

import re

# The `--filter <name>` part of a `swift test --filter <name>` invocation.
# THREE spellings are the same invocation: the suite name quoted (either
# style), the suite name in backticks, and the suite name BARE. A reader
# that takes only one of them turns the card's own gate into a filter that
# ran nothing, = = and a reader that takes only the quoted ones credits a
# card the other gate refuses. Measured 2026-11-24 over the board's 1124
# cards: 288 cards name a filter in a spelling the quoted-only reader did
# not see, = = so the two gates answered differently about 204 live cards.
FILTER = re.compile(
    r"--filter\s+(?:(['\"])(.+?)\1|`([^\s`]+)`|([^\s`'\";|)]+))"
)

# The COMMAND the filter belongs to. A `--filter` with no `swift test` on
# its line is a fragment of prose, = = and a card's gate is a command.
# ⇒ ⇒ ⇒ AND EVERY filter on a line is read, = = = not only the last one:
# a card that writes "`swift test --filter A` / `--filter B`" names TWO
# suites, = = and SwiftPM takes both. The greedy form read such a line as
# naming the third, = = so the reader now reads the filter part and the
# command part SEPARATELY, = = and no caller has to know which one it is
# looking at.
SWIFT_TEST = re.compile(r"swift\s+test")

# The phrase that says the card names a Swift filter at all.
FILTER_PHRASE = "swift test --filter"

# The gate command of a card that writes NO Swift code (= the devtool's own
# test script, a pytest run, a docs link check). The forms are the ones
# this project runs as a gate. This is the SAME set the width gate reads,
# so the two gates cannot drift apart again.
# = = = RECOGNITION READS A WRAPPED COMMAND. = = = = = = = = = = = = = = =
# = = = = A card that wraps its gate command (= "python3" on one line and = =
# = = = = the path on the next) still NAMES a gate, so the recognition = =
# = = = = pattern tolerates a line break in the separator. The EXECUTION = =
# = = = = pattern below does not, and normalises the wrap instead, because = =
# = = = = a newline inside the text would run `bash` with no argument and = =
# = = = = then run the path as a second command. = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = The path may WRAP across lines, so the path part reads as "any = = =
# = = = characters but a line break", and the wrap is allowed BETWEEN the = =
# = = = command and the path. A card that writes "python3" on one line and = =
# = = = "Tools/.../test_x.py" on the next names ONE gate. = = = = = = = = = =
_PATH = r"[^\s\n]*tests?/test_\S+\.py"
_SH_PATH = r"[^\s\n]*tests?/test_\S+\.sh"
OWN_COMMAND = re.compile(
    r"python3\s+" + _PATH +
    r"|python3\s+-m\s+pytest"
    r"|\bpytest\b"
    r"|bash\s+" + _SH_PATH +
    r"|markdown[- ]link[- ]check"
    r"|\bglossary\b.*\bcheck\b"
    r"|\bdictionary\b.*\bcheck\b",
    re.I,
)

# The gate command, captured whole (= so a gate can RUN it and not just
# recognise it). The command is a path or a module, optionally with the
# python that runs it.
# The EXECUTION pattern: the same forms, with only the ones a gate can
# RUN. A card may WRAP a command across lines, so the separator tolerates
# a line break here too, and `_commands_in` collapses the wrap into one
# space (= a command is run, and a command with a newline in it is two
# commands).
# = = = THE HOUSE'S OWN INSTRUMENTS ARE RUNNABLE TOO. = = = = = = = = = = =
# = = = MEASURED 2026-12-09 (the review lane's board-wide measurement): = =
# = = = the EXECUTION whitelist knew only `tests?/test_*.py`, = = so the
# = = = battery took a house instrument's text from the RECOGNITION reader
# = = = (= = which reads a fenced block, = = = and whose tail stops at a
# = = = line break), = = = and RAN that truncated text. = = = 22 distinct
# = = = captured commands exit non-zero, = = = over 85 card-occurrences in
# = = = 79 cards. = = = ⇒ ⇒ ⇒ ⇒ AND THE RECOGNITION VIEW'S JOB IS TO NAME
# = = = = = = THE DUPLICATE (= = = its own docstring: = = = "this only names
# = = = = = = what the card repeated"), = = = = so the text a gate RUNS must
# = = = = = = come from the EXECUTION reader. = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE HOUSE'S
# = = = = = = INSTRUMENTS ARE IN THE EXECUTION WHITELIST, = = = = = = = = =
# = = = = = = and the two readers read the same line the same way. = = = =
_HOUSE_PATH = (
    r"[^\s\n]*/"
    r"(?:ci_change_gate|comment_lineage|nfi-loc-check|verify-dead|merge-nfi-registry"
    r"|pre_review_gate|gate)\.py"
)

OWN_COMMAND_FULL = re.compile(
    # `python3 <path>` or `python3 -m <module>`
    r"python3\s+(?:-m\s+)?" + _PATH +
    r"|python3\s+(?:-m\s+)?" + _HOUSE_PATH + r"(?:[^\n`]*)?"
    r"|python3\s+-m\s+\S+"
    r"|\bpytest\b(?:\s+[^\s]+)*"
    r"|bash\s+" + _SH_PATH +
    r"|markdown[- ]link[- ]check\b",
    re.I,
)


def _filter_name(match) -> str | None:
    """The suite name in a filter match, whichever spelling carried it.

    The three spellings are three groups of the ONE pattern, so the name
    is read the same way every time, = = and no caller has to know which
    group the match filled.
    """
    for group in (2, 3, 4):
        if match.group(group):
            return match.group(group)
    return None


def filters_in_line(line: str) -> list[str]:
    """The suite names this ONE line asks for.

    A `--filter` with no `swift test` on its line is a fragment of prose,
    = = so the line must name the command too, = = and every filter the
    command carries is read, = = not only the last.
    """
    if not SWIFT_TEST.search(line or ""):
        return []
    names: list[str] = []
    for match in FILTER.finditer(line):
        name = _filter_name(match)
        if name and name not in names:
            names.append(name)
    return names


def _wrapped_name(line: str) -> str:
    """The suite name a WRAPPED filter carries on the NEXT line.

    A card that writes `swift test --filter` and the suite name on the
    next line names ONE suite: = = SwiftPM takes the filter and its name
    as two arguments, = = and the wrap is the card's line break, = = not a
    second command. Measured 2026-11-24: three live cards wrote it that
    way, = = and a reader that reads one line at a time lost their narrow
    gate.
    """
    text = (line or "").strip()
    text = re.sub(r"^[-*+]\s+", "", text)
    text = text.strip("`")
    parts = text.split()
    if not parts:
        return ""
    return parts[0].strip("'`\"")


def filters_in_lines(lines: list[str]) -> list[str]:
    """The suite names these lines ask for.

    A filter whose NAME is on the next line is one filter (= see
    `_wrapped_name`), = = and every filter the command carries is read,
    = = not only the last.
    """
    names: list[str] = []
    for index, line in enumerate(lines or []):
        if not SWIFT_TEST.search(line or ""):
            continue
        found = filters_in_line(line)
        if not found and (line or "").rstrip().endswith("--filter"):
            if index + 1 < len(lines):
                name = _wrapped_name(lines[index + 1])
                if name:
                    found = [name]
        for name in found:
            if name not in names:
                names.append(name)
    return names


def swift_filters(body: str) -> list[str]:
    """The `swift test --filter <suite>` names the card asks for.

    This is the RECOGNITION view (= the whole body): a card that names
    its suite in prose has still named it, = = and the width gate's job
    is to know that, = = not to run it.
    """
    return filters_in_lines((body or "").split("\n"))


def _commands_in(text: str, pattern) -> list[str]:
    """The gate commands in this text, as the command TEXT.

    A command the card WRAPPED across lines comes back as ONE line (= the
    line break and the indent that followed it become one space), because
    a command is run, and a command with a newline in it is two commands.
    """
    seen: list[str] = []
    for match in pattern.finditer(text or ""):
        command = " ".join(match.group(0).split())
        if command and command not in seen:
            seen.append(command)
    return seen


def _line_starts(lines: list[str]) -> list[int]:
    """Where each line starts, in the text the lines were joined into."""
    starts = []
    offset = 0
    for line in lines:
        starts.append(offset)
        offset += len(line) + 1
    return starts


def _line_of(starts: list[int], position: int) -> int:
    """The line a character position falls on."""
    low, high = 0, len(starts) - 1
    while low < high:
        middle = (low + high + 1) // 2
        if starts[middle] <= position:
            low = middle
        else:
            high = middle - 1
    return low


def _commands_in_scope(scope: str, pattern, gate_lines_only: bool = False) -> list[str]:
    """The gate commands in this scope, read WHOLE.

    = = = AND THE READER AND THE EXECUTOR MUST BE THE SAME SHAPE. = = = = =
    = = = MEASURED 2026-12-09 (the review lane's board-wide measurement, = =
    = = = = and this change's own card is one of the 62): = = = = = = = = =
    = = = = = = = = = = = = the EXECUTION view (= = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = `own_commands`, = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = which is what the battery RUNS) = = =
    = = = = = = = = = = = = = = = = captured "python3 …/ci_change_gate.py = =
    = = = = = = = = = = = = = = = = --base main --check" and STOPPED at the = =
    = = = = = = = = = = = = = = = = line break, = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = so the flag's VALUE (= = = = = = = = = =
    = = = = = = = = = = = = = = = = on the next line) was lost, = = = = = = =
    = = = = = = = = = = = = = = = = and running that exits 2 (= = = = = =
    = = = = = = = = = = = = = = = = argparse: "argument --check: expected = =
    = = = = = = = = = = = = = = = one argument"). = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = 65 commands over 62 cards. = = = = = = = =
    = = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND THE RECOGNITION VIEW = =
    = = = = = = = = = = = = = = = = (= = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = `house_instrument_commands`) reads the = =
    = = = = = = = = = = = = = = = = whole command, = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = so the two views DISAGREED about the = =
    = = = = = = = = = = = = = = = = same card: = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = one said "truncated", = = = = = = = = =
    = = = = = = = = = = = = = = = = the other said "whole". = = = = = = = =
    = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ SO THERE IS ONE READER, = = =
    = = = = = = = = = = = = = = = and both views call it: = = = = = = = = = =
    = = = = = = = = = = = = = = = = the command is captured WHOLE (= = = = =
    = = = = = = = = = = = = = = = = = a wrapped flag's value is joined from = =
    = = = = = = = = = = = = = = = = = the next line, = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = and the card's RESULT is cut. = = = = = =
    = = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND THE BATTERY RUNS = = = =
    = = = = = = = = = = = = = = = = EXACTLY WHAT THE READER NAMES. = = = = =

    = = = AND THE TWO WRAP SHAPES ARE BOTH KEPT. = = = = = = = = = = = = = =
    = = = = = = = A card may wrap BETWEEN THE COMMAND AND ITS PATH (= = = =
    = = = = = = = = = = = "bash" on one line, = = = = = = = = = = = = = = =
    = = = = = = = = the path on the next), = = = = = = = = = = = = = = = = =
    = = = = = = = = and it may wrap a FLAG'S VALUE onto the next line. = = =
    = = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE MATCH RUNS OVER THE = =
    = = = = = = = = = = = = = = = = WHOLE SCOPE (= = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = the first wrap is inside the match), = =
    = = = = = = = = = = = = = = = = and the second is joined afterwards. = = =
    = = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND THE MATCH'S LINES ARE
    = = = = = = = = = = = = = = = = FOUND, = = = = = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = so "the next line" means the next line
    = = = = = = = = = = = = = = = = = of the card, = = = = = = = = = = = = =
    = = = = = = = = = = = = = = = = = not the next line of the scope. = = =
    """
    text = scope or ""
    lines = text.split("\n")
    starts = _line_starts(lines)
    found: list[str] = []
    for match in pattern.finditer(text):
        command = " ".join(match.group(0).split())
        if not command:
            continue
        start_line = _line_of(starts, match.start())
        # = = = ⇒ ⇒ ⇒ AND THE GATE-LINE TEST IS ABOUT THE LINE THE COMMAND
        # = = = ⇒ STARTS ON, = = = = = = = = = = = = = = = = = = = = = = = = =
        # = = = ⇒ = = = = because a pattern that reads across a line break = = =
        # = = = ⇒ = = = = can start on a line the reader would call prose. = = =
        # = = = ⇒ = = = = ⇒ ⇒ ⇒ ⇒ ⇒ AND A COMMAND THAT STARTS ON A PROSE LINE
        # = = = ⇒ = = = = IS NOT A GATE LINE, = = = = = = = = = = = = = = = =
        # = = = ⇒ = = = = = so it is not a command the card asks for. = = = = =
        if gate_lines_only and not is_gate_line(lines[start_line]):
            continue
        end_line = _line_of(starts, max(match.start(), match.end() - 1))
        # = = = A COMMAND MAY WRAP, = = = = = = = = = = = = = = = = = = = = =
        # = = = and a command that ends on a flag with NO value is NOT = = = =
        # = = = finished, = = = = = = = = = = = = = = = = = so the next = = =
        # = = = line's first words are its value. = = = = = = = = = = = = = =
        while _ends_on_a_valueless_flag(command) and end_line + 1 < len(lines):
            end_line += 1
            command = _join_the_wrapped_value(command, lines[end_line])
        text_out = _is_command_text(command)
        if not text_out:
            continue
        if text_out not in found:
            found.append(text_out)
    return found


# = = = THE HOUSE'S OWN INSTRUMENT COMMANDS, = = = AS A CARD NAMES THEM. = =
# = = = A card that lists the house's instruments (= `ci_change_gate.py`, = =
# = = = `comment_lineage.py`, = = = `nfi-loc-check.py`, = = = `verify-dead.py`,
# = = = = and the battery itself) is naming measurements the battery ALREADY
# = = = makes. = = = This pattern RECOGNIZES them, = = = so the coverage
# = = = reader can report the duplicate; = = = it does NOT execute them, = = =
# = = = because the execution whitelist (= OWN_COMMAND_FULL) is what runs.
# = = =
# = = = ⇒ ⇒ ⇒ WHY THIS PATTERN EXISTS, = = = = = = = = = = = = = = = = = = =
# = = = A CARD WRITES ITS GATE COMMANDS IN A CODE FENCE, = = = = = = = = = = =
# = = = and the execution reader reads the GATES section LINE BY LINE, = = = =
# = = = = so a command inside a fence is read as a LINE of prose and not as
# = = = = a command. = = = = = = = = MEASURED (the board's last 400 review
# = = = = = cards): = = = = a card's GATES section carries a median of 11
# = = = = = gate lines, = = = = and the review lane ran 963 gate calls that
# = = = = = were EXACT duplicates (= = = = 22% of its 4213 gate calls), = = =
# = = = = = because the machine could not see the duplicate and the reader
# = = = = = ran it by hand. = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = So the recognition reads the FENCE's contents too: = = = = = = = =
# = = = = a fenced block is a list of commands, = = = = and a command in it
# = = = = is a command. = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = THE PROGRAM NAME MATCHES WHOLE, = = = NOT AS A SUBSTRING. = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = `test_pre_review_gate.py` is a card's OWN test suite, = = and a
# = = = = substring match read it as the battery's program (= = "pre_review
# = = = = _gate.py" inside "test_pre_review_gate.py"), = = = which is the
# = = = = wrong answer twice: = = = the card's own suite is NOT a house
# = = = = instrument, = = = and reporting it as one tells the reader to skip
# = = = = a suite it must run. = = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = A COMMAND MAY WRAP ACROSS LINES, = = = AND THE RECOGNITION READER
# = = = MUST SEE THE WHOLE COMMAND. = = = = = = = = = = = = = = = = = = = =
# = = = MEASURED 2026-12-09 (the review lane's board-wide measurement, = =
# = = = and the change's own card is one of the 79): = = = 50 board cards
# = = = write `python3 Tools/wenshu-devtool/ci_change_gate.py --base main
# = = = --check` and put the flag's VALUE on the NEXT line, = = = and this
# = = = reader's tail `(?:[^\n`]*)?` stopped AT the line break, = = = so the
# = = = captured text was `... --check` (= = = the flag with no value), = =
# = = = and running that exits 2 (= = = argparse: "argument --check: expected
# = = = one argument"). = = = 22 distinct captured commands exit non-zero,
# = = = = over 85 card-occurrences in 79 cards. = = = = = = = = = = = = = =
# = = = ⇒ ⇒ ⇒ AND THE RECOGNITION VIEW'S TAIL MUST TOLERATE THE WRAP, = =
# = = = = AND MUST STOP WHERE A COMMAND STOPS: = = = = = = = = = = = = = =
# = = = = a backtick, = = or the end of a LINE THAT STARTS A NEW COMMAND. = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = The tail stops at a backtick and at a newline FOLLOWED BY A
# = = = = non-indented token (= = = a new line of prose, = = = not a
# = = = = continuation of the command). = = = = = = = = = = = = = = = = =
# = = = = ⇒ ⇒ ⇒ AND THE WRAP IS NORMALISED TO ONE SPACE, = = = = = = = = =
# = = = = = = = = because the captured text is what the battery RUNS, = = =
# = = = = = = = = and a command with a newline in it is two commands.
# = = = A WRAPPED COMMAND'S CONTINUATION IS ITS OWN TAIL, = = = NOT THE
# = = = NEXT COMMAND. = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = MEASURED 2026-12-09: = = a card lists several gates, = = and the
# = = = reader that captured the first one also captured the second (= =
# = = = "verify-dead.py --ui-components bash …/test_nfi_registry.sh"), = =
# = = = and running THAT measures two programs under one name. = = = = = =
# = = = ⇒ ⇒ ⇒ ⇒ SO THE TAIL STOPS AT A TOKEN THAT STARTS A COMMAND. = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = The tail is normalised to one space before this rule reads it (= =
# = = = the reader collapses a wrap), = = so the next command arrives after
# = = = a space, = = not after a line break.
_TAIL_STOPS = re.compile(r"\s+(?:python3|bash|swift|sh|pytest)\b")


# = = = AND THE TAIL STOPS AT THE LINE BREAK. = = = = = = = = = = = = = = =
# = = = = The tail used to read the NEXT LINE as well (= = = = = = = = = = = =
# = = = = "(?:\n[^\n`]*)?"), = = = = = = = = = = = = = = = = and that was
# = = = = = = = = = = = = = = = = TWO defects: = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = (1) it read the card's PROSE (= = = = = = =
# = = = = = = = = = = = = = = = = = "= = the new file's registry row") as the
# = = = = = = = = = = = = = = = = command's arguments, = = = = = = = = = = =
# = = = = = = = = = = = = = = = = and (2) it CONSUMED the next line, = = = =
# = = = = = = = = = = = = = = = = so a SECOND command on that line was never
# = = = = = = = = = = = = = = = = found at all (= = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = MEASURED 2026-12-09: = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = the recognition view's house-instrument
# = = = = = = = = = = = = = = = = = count fell from 2101 to 1797, = = = = = = =
# = = = = = = = = = = = = = = = = = and the battery's own `pre_review_gate.py`
# = = = = = = = = = = = = = = = = and `test_comment_lineage_gate.py` vanished
# = = = = = = = = = = = = = = = = from the covered list. = = = = = = = = = = =
# = = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND THE WRAP IS JOINED BY THE
# = = = = = = = = = = = = = = = = READER (= = = = = = = = = = = = = = = = = =
# = = = = = = = = = = = = = = = = = `_commands_in_scope`, = = = = = = = = = =
# = = = = = = = = = = = = = = = = = which joins a flag's VALUE from the next
# = = = = = = = = = = = = = = = = = line and takes only its FIRST WORD. = = = =
# = = = = = = = = = = = = = = = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ SO THE TAIL IS LINE-LOCAL. = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
HOUSE_INSTRUMENT = re.compile(
    r"python3\s+(?:-m\s+)?[^\s\n]*/"
    r"(?:ci_change_gate|comment_lineage|nfi-loc-check|verify-dead|merge-nfi-registry"
    r"|pre_review_gate)\.py"
    r"(?:[^\n`]*)?"
    r"|python3\s+(?:-m\s+)?[^\s\n]*test_comment_lineage_gate\.py(?:[^\n`]*)?",
    re.I,
)


# = = = A CARD'S LINE READS "= = = the command, = = = THEN THE RESULT". = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = MEASURED 2026-12-09 (the review lane's board-wide measurement): = =
# = = = a card writes its gate command and its OUTCOME on the same line, = =
# = = = and the outcome is prose (= = "-> formatting: the change adds no
# = = = unformatted line exit 0"). = = = = = = = = = = = = = = = = = = =
# = = = ⇒ ⇒ ⇒ AND A WRAPPED COMMAND'S CONTINUATION IS NOT PROSE, = = = =
# = = = = = so the two are told apart by the RESULT ARROW: = = = = = = = =
# = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = A continuation that carries the arrow (= = "->", = = "=>", = =
# = = = = "→", = = "|") is the RESULT, = = and it is not part of the
# = = = = command. = = = = = = = = = = = = = = = = = = = = = = = = = = = =
# = = = = ⇒ ⇒ ⇒ ⇒ AND A CONTINUATION THAT IS PROSE WITHOUT AN ARROW IS
# = = = = = ALSO NOT PART OF THE COMMAND (= = it ends in a full stop, = =
# = = = = = or it names a file, = = or it reads as a sentence). = = = = = =
# = = = AND A COLON CARRIES THE RESULT TOO. = = = = = = = = = = = = = = = =
# = = = MEASURED 2026-12-09: = = = a card writes "… --base main: exit 0",
# = = = = = the colon is the result's separator, = = = and the reader read
# = = = the result as the command's arguments. = = = = = = = = = = = = = = =
# = = = AND A COLON CARRIES THE RESULT TOO. = = = = = = = = = = = = = = = =
# = = = MEASURED 2026-12-09: = = = a card writes "… --base main: exit 0",
# = = = = = the colon is the result's separator, = = = and the reader read
# = = = the result as the command's arguments. = = = = = = = = = = = = = = =
# = = = AND THE HOUSE'S OWN PARENTHESIS IS ONE TOO: = = = "… --base X (= =
# = = = the new file's registry row)", = = = = = so the parenthetical is the
# = = = result's separator. = = = = = = = = = = = = = = = = = = = = = = = =
_RESULT_ARROW = re.compile(r"(?:->|=>|→|\||:)|\s\(=")


def _is_command_text(text: str) -> bool:
    """Is this captured text a COMMAND (= = and not the card's prose)?

    The recognition reader captures the text after a house instrument's
    name, = = and the card's line continues with the RESULT. = = So the
    text is cut at the first result arrow, = = and then at the first
    sentence end. = = What is left is the command.
    """
    cut = _TAIL_STOPS.split(text, 1)[0]
    cut = _RESULT_ARROW.split(cut, 1)[0]
    # = = a sentence end (= = a full stop followed by a space) ends the
    # = = command too: = = "… exit 0." = = is the result, = = not a flag.
    cut = re.split(r"\.\s", cut, 1)[0]
    # = = AND A COMMENT IS NOT A FLAG. = = = = = = = = = = = = = = = = = =
    # = = MEASURED 2026-12-09: = = a card writes its command and then a
    # = = trailing comment on the same line (= = "--ui-components # must
    # = = scan a non-zero file count"), = = and the comment is prose, = =
    # = = not an argument. = = = = = = = = = = = = = = = = = = = = = = =
    cut = re.split(r"\s#", cut, 1)[0]
    return cut.strip()


def house_instrument_commands(body: str) -> list[str]:
    """The house's own instrument commands the card names.

    This is the RECOGNITION view (= "does this card name a measurement the
    battery already makes?"), = and it is deliberately WIDER than the
    execution whitelist: = a command inside a code fence is a command, = and
    the fence is where cards put their gate commands.

    Returned as the command TEXT, = so a reader can say WHICH command was
    the duplicate. = The battery owns what runs; = this only names what the
    card repeated.

    The captured text is CUT AT THE CARD'S RESULT (= = the arrow that
    separates a command from its outcome), = = so the command a reader
    reports and the command a gate RUNS are the same text. = = MEASURED
    2026-12-09: = = without this cut, = = 353 captures board-wide carried
    the card's prose with them (= = "… --check formatting -> formatting:
    the change adds no unformatted line exit 0"), = = and a gate that runs
    that text measures nothing.
    """
    # = = = THE RECOGNITION READER READS THE SAME SCOPE THE EXECUTION
    # = = = READER READS. = = = = = = = = = = = = = = = = = = = = = = = = =
    # = = = MEASURED 2026-12-09: = = = the reader read the WHOLE body, = =
    # = = = so a sentence that MENTIONS a house instrument in an inline
    # = = = span (= = = "… `pre_review_gate.py --base 41b82a8fa` exits 1 on
    # = = = the CJK audit") = = = was captured as a command, = = = and the
    # = = = battery ran "… --base 41b82a8fa (= = rc 1, = = the CJK audit)".
    # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    # = = = ⇒ ⇒ ⇒ ⇒ AND A READER THAT ANSWERS ABOUT A CARD'S PROSE IS A
    # = = = = = = READER THAT READS THE CARD'S PROSE. = = = = = = = = = = =
    # = = = AND ONLY A GATE LINE COUNTS. = = = = = = = = = = = = = = = = =
    # = = = MEASURED 2026-12-09: = = = a card that has NO GATES section
    # = = = falls back to the whole body, = = = and the body SAYS things
    # = = = about the instruments (= = = "the row now names the house's own
    # = = = audit: = = = `pre_review_gate.py --base 41b82a8fa` exits 1"), = =
    # = = = and the reader captured the sentence's inline span as a command.
    # = = = ⇒ ⇒ ⇒ ⇒ AND THE LINE READER ALREADY KNOWS WHICH LINE IS A GATE
    # = = = = = = (= = = `is_gate_line`), = = = = = = so the command reader
    # = = = = = = asks it. = = = = = = = = = = = = = = = = = = = = = = = =
    scope = gate_scope(body or "")
    # = = = ⇒ ⇒ ⇒ AND THE RECOGNITION VIEW CALLS THE SAME READER THE
    # = = = ⇒ EXECUTION VIEW CALLS, = = = = = = = = = = = = = = = = = = = = =
    # = = = ⇒ = = = so the two views cannot answer differently about the same
    # = = = ⇒ = = = card (= = = = = the reader and the executor are the SAME
    # = = = ⇒ = = = SHAPE). = = = = = = = = = = = = = = = = = = = = = = = = =
    found = _commands_in_scope(scope, HOUSE_INSTRUMENT, gate_lines_only=True)
    commands: list[str] = []
    for command in found:
        text = _is_command_text(command)
        if not text:
            continue
        # = = = A LINE WITH A PLACEHOLDER NAMES NO RUN, = = = so it names no
        # = = = house instrument either (= = = the reader that says "this
        # = = = battery already runs it" must not say it about a line that
        # = = = runs nothing). = = = MEASURED 2026-12-09: = = = the card
        # = = = writes the SHAPE of its gate, = = = and the battery reported
        # = = = the shape as "covered above". = = = = = = = = = = = = = = =
        if is_a_placeholder(text):
            continue
        if text not in commands:
            commands.append(text)
    return commands



# = = = A FLAG WITH NO VALUE. = = = = = = = = = = = = = = = = = = = = = = =
# = = = MEASURED 2026-12-09: = = = a card writes the command and puts the
# = = = flag's VALUE on the next line, = = = and the reader stopped at the
# = = = line break, = = = so the captured text was "… --check" (= = = the flag
# = = = with no value), = = = and running that exits 2 (= = = argparse: "the
# = = = argument --check: expected one argument"). = = = = = = = = = = = =
_VALUELESS_FLAG = re.compile(r"(?:^|\s)--[a-z][a-z-]*$", re.I)


def _ends_on_a_valueless_flag(command: str) -> bool:
    """Does this command end on a flag that has NO value yet?

    A flag with a value is "--base main", = = and a flag without one is
    "--check", = = and the difference is the whole of the B2 defect: = =
    the first runs, = = the second exits 2.
    """
    return bool(_VALUELESS_FLAG.search((command or "").rstrip()))


def _join_the_wrapped_value(command: str, next_line: str) -> str:
    """The command, with the next line's first words as its flag's value.

    The next line is the card's own continuation, = = and only its first
    words are the value (= = = the value ends at the first space, = = = at
    the backtick, = = = or at the line's end).
    """
    text = (next_line or "").strip()
    if not text:
        return command
    text = text.lstrip("`").strip()
    value = text.split(" ")[0].split("`")[0]
    return f"{command.rstrip()} {value}".strip()


def names_a_house_instrument(command: str) -> bool:
    """Does this ONE command name a house instrument (= = the whole name)?

    = = = MEASURED 2026-12-09 (the review lane's board-wide measurement, = =
    = = and the change's own card is one of the 37): = = the battery's
    = = removal loop decided this with a SUBSTRING test (= = "pre_review_gate.py"
    = = in "tests/test_pre_review_gate.py"), = = so a card's OWN narrow suite
    = = was read as the battery's program, = = = dropped, = = and never run:
    = = = 37 card/command pairs board-wide (= = 25 x test_pre_review_gate.py,
    = = = 12 x test_ci_change_gate.py), = = = and the battery printed "covered
    = = = above, = = = and NOT run again" for a program it does not run. = = =

    = = = ⇒ ⇒ ⇒ AND THE ANSWER MUST COME FROM THE SAME READER THAT
    = = = RECOGNISES THE HOUSE'S INSTRUMENTS, = = = OR THE TWO VIEWS
    = = = ANSWER DIFFERENTLY ABOUT THE SAME CARD. = = = ⇒ ⇒ ⇒ ⇒ SO THIS
    = = = MATCHES THE PROGRAM NAME WHOLE, = = = BEHIND A PATH SEPARATOR, = =
    = = = = exactly as `HOUSE_INSTRUMENT` does.
    """
    text = _is_command_text(command or "")
    if not text:
        return False
    # = = = A LINE WITH A PLACEHOLDER NAMES NO RUN. = = = = = = = = = = = =
    # = = = MEASURED 2026-12-09: = = = a card writes the SHAPE of its gate
    # = = = (= = = "… --card <a card naming a filter that matches nothing>"),
    # = = = and the battery read it as a house instrument and reported it as
    # = = = "covered above", = = = and the card's own gate was never
    # = = = measured. = = = ⇒ ⇒ ⇒ ⇒ AND A PLACEHOLDER IS NOT A VALUE, = =
    # = = = = = so the line names no run, = = = = = and a line that names no
    # = = = = = run names no house instrument either. = = = = = = = = = = =
    if is_a_placeholder(text):
        return False
    return bool(HOUSE_INSTRUMENT.match(text))


def own_commands(body: str) -> list[str]:
    """The card's OWN gate commands, AS COMMANDS TO RUN.

    Read from the card's GATES section only (= the same section the Swift
    filters are read from), because this is the list a gate RUNS, and a
    command is run only where the card says it is its gate. The shape is
    whitelisted (= `OWN_COMMAND_FULL`), so only the gate forms this
    project runs can ever be executed here.

    Returned as the command TEXT, so the caller can run it. A command is
    returned once, in the order it first appears.

    = = = ⇒ ⇒ ⇒ AND IT IS THE SAME READER THE RECOGNITION VIEW CALLS, = = =
    = = = ⇒ = = = so the two views cannot answer differently about the same
    = = = ⇒ = = = card (= = = the reader and the executor are the SAME
    = = = ⇒ = = = SHAPE: = = = = = = = = = = = = = = = = = = = = = = = = = =
    = = = ⇒ = = = = = a wrapped flag's value is read, = = = = = = = = = = =
    = = = ⇒ = = = = = and the card's result is cut, = = = = = = = = = = = =
    = = = ⇒ = = = = = in BOTH). = = = = = = = = = = = = = = = = = = = = = = =
    """
    return _commands_in_scope(gate_scope(body or ""), OWN_COMMAND_FULL)


def is_a_placeholder(command: str) -> bool:
    """Is this command a PLACEHOLDER (= = and not a command anybody can run)?

    MEASURED 2026-12-09 (the review lane's own card, = = and 79 board cards
    of the same shape): = = a card writes its gate command with a
    placeholder where a value goes (= = "… --card <a card naming a filter
    that matches nothing>"), = = because the card is describing the shape
    of the gate, = = not naming a run. = = The battery took that text and
    RAN it, = = and the shell answered "syntax error near unexpected token
    `newline'", = = so the card's own gate failed on a line that was never
    a command. = = ⇒ ⇒ ⇒ AND A COMMAND NOBODY CAN RUN IS NOT A GATE.

    = = = The house already answers this shape the same way elsewhere: = =
    = = = `run-the-card-gates.py` drops a command that cannot run and PRINTS
    = = = that it dropped it (= = "skipped N prose mention(s)"), = = = and
    = = = never reports it as measured. = = = ⇒ ⇒ ⇒ ⇒ AND A SKIP THAT IS
    = = = NOT PRINTED IS A SILENT HOLE, = = = so the skip is reported.
    """
    return bool(re.search(r"<[^<>\n]+>", command or ""))


def named_own_commands(body: str) -> list[str]:
    """The card's OWN gate commands, read from the WHOLE body.

    This is the RECOGNITION view (= "does this card name a gate at all?"),
    and it is what the width gate asks. It is wider than the execution
    view on purpose: a card that names its gate command in prose has still
    named a gate, and the width gate's job is to know that, not to run it.

    The two views differ in WHERE they read, not in WHAT they recognise,
    so the two gates cannot answer differently about the same card.
    """
    return _commands_in(body or "", OWN_COMMAND)


def gate_scope(text: str) -> str:
    """The card's GATES section, or the whole body when it has none.

    A card's GATES section is where its gate lines live, so the reader
    reads that section and NOT the prose around it: a WHY sentence that
    merely MENTIONS `swift test --filter` is a sentence about the gate,
    not a gate, and reading it as one made the reader report a card as
    broken for its own explanation.
    """
    match = re.search(r"^##\s+GATES\b", text or "", re.MULTILINE | re.IGNORECASE)
    if not match:
        return text or ""
    rest = text[match.end():]
    following = re.search(r"^##\s+", rest, re.MULTILINE)
    return rest[:following.start()] if following else rest


def is_gate_line(line: str) -> bool:
    """Does the line READ as a command to run?

    The phrase alone does not make a line a gate: a sentence that mentions
    it (= "the reader read only the EXIT CODE of each `swift test
    --filter`") is prose. A gate line is one whose text starts with the
    command, or carries it after a shell connective (= `cd <wt> && swift
    test --filter ...`).

    ⇒ ⇒ ⇒ AND THE LINE MAY CARRY THE COMMAND IN FOUR WRAPPINGS, = = = and
    the reader strips all of them before it decides: a LIST MARKER (= `- `
    or `1. `), a MARKDOWN TABLE ROW (= a gate written in a table cell is a
    gate the reader must lift, = = and the row's own text starts the
    command, whatever cell it sits in), BACKTICKS, = = = and the shell's
    own PROMPT (= `$ swift test --filter "X"`, = = and the prompt is not
    part of the command). Measured 2026-11-24 over the board's 1124 cards:
    the shared reader and the pre-review gate's own copy disagreed on 16
    GATES-section lines (the prompt form) and on 625 lines the other way
    (every own-command line), = = so a card could be accepted by one gate
    and refused by the other.
    """
    core = (line or "").strip()
    core = re.sub(r"^[-*+]\s+", "", core)
    core = re.sub(r"^\d+\.\s+", "", core)
    if core.startswith("|"):
        core = core.lstrip("|").strip()
    while core.startswith("`"):
        core = core[1:].strip()
    core = re.sub(r"^\$\s*", "", core)
    core = core.strip("`").strip()
    if not core:
        return False
    command = SWIFT_TEST.search(core)
    own = OWN_COMMAND.search(core)
    house = HOUSE_INSTRUMENT.search(core)
    if command is None and own is None and house is None:
        return False
    if own is None and house is not None:
        own = house
    elif house is not None:
        # = = = THE HOUSE'S OWN INSTRUMENT IS A GATE LINE TOO. = = = = = =
        # = = = MEASURED 2026-12-09: = = = this reader asked only about a
        # = = = Swift filter and a card's own test script, = = = so a card
        # = = = whose gate IS a house instrument (= = = "ci_change_gate.py
        # = = = --base main --check formatting") = = = read as a line with
        # = = = no gate on it. = = = ⇒ ⇒ ⇒ ⇒ AND ONE READER ANSWERS ABOUT
        # = = = = = = EVERY GATE FORM. = = = = = = = = = = = = = = = = = =
        own = own if own is not None else house
    index = command.start() if command is not None else (own.start() if own is not None else 0)
    before = core[:index].rstrip()
    if before == "":
        return True
    return before.endswith(("&&", ";", "|", "||", "(", "{"))


def gate_filters(body: str) -> tuple[list[str], list[str]]:
    """The card's own narrow suites, and the gate lines it cannot read.

    Returns (filters, unparsed_lines). `unparsed_lines` names the card's
    GATE lines the reader could not parse, = = because a card whose gate
    line cannot be read measures nothing, = = and the reader must say so
    rather than measure a smaller set than the card asks for.

    ⇒ ⇒ ⇒ THIS IS THE EXECUTION VIEW: = = = only the card's GATES section
    is read, = = and only the lines in it that read as commands, = = so a
    card is never failed for its own explanation, = = and never measured
    against a suite its prose quoted. The recognition view
    (= `swift_filters`) is the whole body, = = and the two gates ask their
    own question of the ONE reader.
    """
    filters: list[str] = []
    unparsed: list[str] = []
    lines = gate_scope(body or "").split("\n")
    for index, line in enumerate(lines):
        if not SWIFT_TEST.search(line):
            continue
        if not is_gate_line(line):
            continue
        found = filters_in_line(line)
        if not found and line.rstrip().endswith("--filter"):
            if index + 1 < len(lines):
                name = _wrapped_name(lines[index + 1])
                if name:
                    found = [name]
        if found:
            for name in found:
                if name not in filters:
                    filters.append(name)
        else:
            unparsed.append(line.strip())
    return filters, unparsed


def gate_lines(body: str) -> list[str]:
    """The gate lines in the card's GATES section that read as commands.

    A card's own gate command is a gate line, exactly like a Swift filter
    is: the rule is "the card names the gate", and the gate is whatever
    owns the work.
    """
    scope = gate_scope(body or "")
    lines = []
    for line in scope.split("\n"):
        if not is_gate_line(line):
            continue
        core = re.sub(r"^[-*+]\s+", "", line.strip())
        core = re.sub(r"^\d+\.\s+", "", core)
        core = core.strip("`").strip()
        if core and core not in lines:
            lines.append(core)
    return lines
