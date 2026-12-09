#!/usr/bin/env python3
"""
gate_width_gate.py - the gate-width gate: does this card ask for a narrow gate?

One question, one gate:

  CONTRACT  does the card body ask for a gate wider than its tier buys, and
            does it name the specific suite that owns the touched file?

WHY THE GATE EXISTS (measured on board wenshu-par, 2026-10-26):

  - 21 of the 36 open cards carried a gate the tool could read as WIDE:
    a whole-suite run, or a "no new failures against the baseline" demand.
  - The full suite is 224 s on this machine (3m44s, 531 test files). ONE
    filtered suite that owns the touched file is 10.5 s. That is 21x.
  - The baseline is RED (= WenshuAppTests reports failures on main), so
    "the whole suite has no new failures against the baseline" forces the
    worker to run the whole suite AND diff the result against a recorded
    baseline, which is the most expensive gate the board has.
  - Measured inside one tier: a body demanding the whole suite against a
    red baseline ran 3.44 times for 65.7 min per card; a body naming one
    filtered suite ran 2.00 times for 17.6 min per card. Same tier, same
    cap, same reviewer. The gate is the whole difference.
  - The cost of a wide gate is paid even when the card succeeds: the
    worker spends the cap running the suite, and the cap is per attempt.

WHAT THE GATE ALLOWS (the tier's gate, from ticket_tier.py):

  T1  swift build + ONE filtered suite that owns the touched file
  T2  swift build + a filtered suite per touched area; a baseline compare
      only where the baseline is red
  T3  the full gate set, incl. a red-baseline comparison and a visual proof

So a T3 card MAY ask for the whole suite. A T1 card may NOT, and the
tier tool already rejects that. What the tier tool does NOT do is
require the narrow gate to be NAMED: a card whose body says nothing
about tests gets "unstated" and passes silently. An unstated gate is
how a worker decides to run the whole suite on its own.

THE GATE IS ABOUT THE NAMED SUITE, NOT ABOUT THE WORK. A card that
writes one file needs the suite that owns that file, not the suite that
owns everything. A card that writes six files across three areas needs
one suite per area. Naming the suite is what makes the gate cheap and
complete at the same time.

THE GATE STARTS ON A DATE, NOT ON A FLAG. A card created before
GATE_CONTRACT_FROM was dispatched under the old contract: it is
reported, never blocked, because rewriting the cards already on the
board is not this tool's business.

Usage:
    gate_width_gate.py --body FILE   the contract of one draft body
    gate_width_gate.py --card ID     the contract of one card on the board
    gate_width_gate.py --check       every card on the board
    gate_width_gate.py --json        machine-readable output

Exit code 0 = the gate is satisfied, 1 = a contract error, 2 = the board
could not be read.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import board_read  # noqa: E402  (sibling module, same directory)
import card_gate_command  # noqa: E402  (sibling module, same directory)
import product_lines  # noqa: E402  (sibling module, same directory)
import ticket_tier  # noqa: E402  (sibling module, same directory)

# The board this tool reads when the caller names none. Declared in one
# place (= product_lines), so a tool that sweeps boards reads the same
# board list the rest of the devtool does.
BOARD = product_lines.DEFAULT_BOARD

# The epoch the gate-width contract starts at (= when this gate landed on
# main). A card dispatched before it is reported, never blocked.
GATE_CONTRACT_FROM = 1793164800  # 2026-10-28 16:00 CST

# A `swift test --filter <name>` invocation. The filter names the suite
# that owns the touched file, so its presence IS the narrow gate.
# = = = THE PATTERN LIVES IN THE ONE READER (= `card_gate_command.py`), = =
# = = because a second copy of it is a second answer: this gate's own copy
# = = took the suite name UNQUOTED, = = and the reader's took only the
# = = quoted spellings, = = so over the board's 1124 cards the two read
# = = 288 different sets, = = and 204 live cards were accepted here and
# = = refused by the pre-review gate. One reader, one answer.

# A whole-suite demand, in prose. Four spellings, all measured on this
# board:
#   "swift test" with no filter  (= the tier tool's own FULL_SUITE_RE)
#   "the whole app test suite" / "the whole suite" / "the entire suite"
#   "no new failures against the baseline" (= the suite PLUS a diff)
FULL_SUITE_PHRASE_RE = re.compile(
    r"the\s+whole\s+(?:app\s+)?(?:test\s+)?suite"
    r"|the\s+entire\s+(?:app\s+)?(?:test\s+)?suite"
    r"|the\s+full\s+(?:app\s+)?(?:test\s+)?suite"
    r"|all\s+(?:the\s+)?tests?\s+pass"
    r"|\bno\s+new\s+failures\s+against\s+the\s+baseline\b"
    r"|\bagainst\s+the\s+baseline\b"
    r"|\bversus\s+the\s+baseline\b",
    re.I,
)

# A bare `swift test` with no filter = the whole suite. The tier tool
# already reads this form (ticket_tier.FULL_SUITE_RE), so the gate-width
# gate reads the SAME form: two tools that disagree about what "wide"
# means is how a card slips through.
BARE_FULL_SUITE_RE = ticket_tier.FULL_SUITE_RE

# The word "suite" alone is not a wide gate: "the suite that owns this
# file" is the narrow form, and "a filtered suite per touched area" is
# the T2 form.
NARROW_SUITE_PHRASE_RE = re.compile(
    r"filtered\s+suite"
    r"|one\s+suite\s+per\s+touched\s+area"
    r"|suite\s+per\s+touched\s+area"
    r"|the\s+suite\s+that\s+owns"
    r"|owning\s+suite",
    re.I,
)

# A sentence that says the whole suite is NOT the gate is not a DEMAND for
# the whole suite = it is the card naming what it does not ask for, and it
# is the sentence the template tells the author to write. Measured over the
# 173 real cards, 37 of them carry that sentence (= the full-suite phrase
# AND a negation), and the gate read every one of them as a wide-gate
# demand, because the regex matched the phrase and never asked whether the
# sentence was asking or refusing.
#
# The negation that matters is the one that REFUSES THE DEMAND, so the
# pattern is a negation in a sentence that is ABOUT the whole suite:
# "the whole suite is NOT this card's gate", "Do NOT run the whole suite",
# "the full suite does not fit in the runtime cap", "swift test proves
# nothing about it". A negation in a sentence about something else (= "no
# new failures against the baseline", which is a whole-suite demand with
# its own phrase) does not refuse anything, so the line still counts as a
# demand.
#
# The shape is a negation and the whole-suite phrase in the SAME sentence,
# whichever comes first, with the suite phrase close enough that the
# sentence is about the suite. A card's prose puts them together when it
# means them together, and separates them when it does not.
#
# KNOWN LIMIT: the negation is an ENGLISH one. A card that writes its
# evidence in Chinese says that the full suite was run at the end and it
# was red, which is a PAST-TENSE fact about a run that already happened,
# and no English negation is present to find. Measured over the 173 real
# cards, four of them are Chinese and are read as wide demands. The
# template writes card bodies in English (rule 1.1), so this is a limit on
# the OLD cards, not on the flow: a new card that says "the full suite is
# NOT this card's gate" is read correctly.
#
# The other known limit is a card whose GATES heading runs into its first
# sentence, so the heading and the sentence are one string. That one is a
# parsing limit and it is cheap to see in the report, because the report
# prints the demand it found.
GATE_REFUSAL_RE = re.compile(
    r"(?:not|n't|never|nor|no)\b[^.\n]{0,80}?"
    r"(?:\bgates?\b|\b(?:run|execute|invoke|fits?|prove|proves|proven)\b|\bwhole\s+suite\b)"
    r"|\bgates?\b[^.\n]{0,80}?\b(?:not|isn't|aren't|never)\b"
    r"|\b(?:whole|entire|full)\b[^.\n]{0,60}?\b(?:not|never|n't)\b",
    re.I,
)

# A card that writes NO Swift code has no Swift suite to name: its gate is
# the command that owns what it writes (= the devtool's own test script, = a
# docs link check). A gate tool that insists on `swift test --filter` for
# those cards would block every tool card and every docs card, so the rule
# is: NAME THE GATE COMMAND, whatever owns the work.
#
# The forms accepted here are the ones this project runs as a gate:
#   python3 Tools/.../tests/test_x.py     (= the devtool's own suite)
#   pytest / python3 -m pytest             (= a python test run)
#   a markdown link check                   (= a docs gate)
# The reader of "the card names its own gate command" is SHARED with the
# pre-review gate (= `card_gate_command.py`), because the two gates used
# to answer differently about the same card: this gate accepted a card
# that names its own command, and the pre-review gate refused it (= it
# read only `swift test --filter` lines), so a card that writes no Swift
# code could never satisfy both. One reader, one answer.
from card_gate_command import OWN_COMMAND as NAMED_OTHER_GATE_RE  # noqa: E402


def _hermes() -> str | None:
    """The hermes executable, resolved so a missing PATH is not a silent pass."""
    found = shutil.which("hermes")
    if found:
        return found
    for candidate in (
        os.environ.get("HERMES_BIN"),
        str(Path.home() / ".local" / "bin" / "hermes"),
    ):
        if candidate and Path(candidate).is_file() and os.access(candidate, os.X_OK):
            return candidate
    return None


def _run_hermes(args: list[str]) -> tuple[int, str]:
    """Run the hermes CLI, returning (returncode, stdout)."""
    binary = _hermes()
    if binary is None:
        return 127, ""
    try:
        out = subprocess.run(
            [binary, "kanban", *args], capture_output=True, text=True, timeout=120
        )
    except (OSError, subprocess.SubprocessError) as exc:
        return 127, str(exc)
    return out.returncode, out.stdout


def is_subject(created_at: int | None) -> bool:
    """Whether a card was created under the gate-width contract."""
    if created_at is None:
        return True  # a draft body is a card that does not exist yet
    return created_at >= GATE_CONTRACT_FROM


def _sentences(body: str) -> list[str]:
    """The body's sentences, read across its line breaks.

    A card wraps its prose at ~70 columns, so one sentence is several
    lines, and a sentence split across lines reads as two halves that each
    say less than they mean. The gate's question is about a DEMAND (= "run
    the whole suite") or a REFUSAL (= "the whole suite is NOT this card's
    gate"), and both are properties of a sentence, not of a line.

    So the body is joined into one stream and cut at the sentence ends. A
    line that ends in a colon or a bullet marker continues the sentence,
    because that is how a list item introduces its own text.

    **A MARKDOWN HEADING IS ITS OWN BREAK.** A heading is not part of the
    sentence under it: "## GATE ONE filtered suite, named here so you do
    not explore: swift test --filter 'MemoryAdapter'" is a heading and
    then a sentence, and joining them made the filter and the heading one
    string, which the sentence-level patterns then read as one demand.
    """
    text = " ".join(part.strip() for part in body.splitlines())
    text = re.sub(r"\s+", " ", text)
    # A heading ends the stream before it: the heading is a label, and the
    # text after it starts a new sentence.
    text = re.sub(r"(#{1,6}\s+[^.\n]{0,60}?)\s+(?=[A-Za-z0-9`'\"])", r"\1\n", text)
    out: list[str] = []
    current = ""
    for chunk in re.split(r"(?<=[.!?])\s+|\n", text):
        if not chunk:
            continue
        current = f"{current} {chunk}".strip() if current else chunk
        # A chunk that ends a sentence ends it, unless it ends in a colon
        # (= a list item introducing the next chunk) or the chunk itself
        # ends with a comma (= the sentence is still running).
        if current.endswith((":", ",")) or not current.endswith((".", "!", "?")):
            continue
        out.append(current)
        current = ""
    if current:
        out.append(current)
    return out


def gate_demands(body: str) -> dict:
    """What gate the body asks for, and the sentences that ask for it.

    **THE BODY IS READ AS SENTENCES, NOT AS LINES.** A card wraps its
    prose, so the sentence that refuses the whole suite is split across
    lines: "The whole suite is NOT this card's" ends a line and "gate."
    starts the next. A line-by-line read saw the half and never the
    negation, so the gate called every one of those cards a wide-gate
    demand: measured over the 173 real cards, 37 of them carry that
    sentence and 37 of them were misread.
    """
    demands: list[str] = []
    for sentence in _sentences(body):
        stripped = sentence.strip()
        if not stripped:
            continue
        if card_gate_command.FILTER.search(stripped):
            continue
        if FULL_SUITE_PHRASE_RE.search(stripped):
            # A sentence that REFUSES the whole suite is not a demand for
            # it: "the whole suite is NOT this card's gate" is the card
            # naming the narrow gate it does ask for. Only a sentence that
            # ASKS for the whole suite counts.
            if GATE_REFUSAL_RE.search(stripped):
                continue
            demands.append(stripped)
        elif BARE_FULL_SUITE_RE.search(stripped):
            # A bare `swift test` = the whole suite. The tier tool reads
            # this form, so the gate-width gate reads it too.
            if GATE_REFUSAL_RE.search(stripped):
                continue
            demands.append(stripped)
    named = card_gate_command.swift_filters(body)
    named_other = card_gate_command.named_own_commands(body)
    return {
        "wide": bool(demands),
        "named_filters": named,
        "named_other": named_other,
        "demands": demands,
        "narrow_phrase": bool(NARROW_SUITE_PHRASE_RE.search(body)),
    }


def contract_errors(body: str, created_at: int | None = None) -> list[str]:
    """Every way the body breaks the gate-width contract."""
    tier, _reasons = ticket_tier.tier_of(body)
    demand = gate_demands(body)

    errors: list[str] = []

    if demand["wide"]:
        # T3 OWNS the full gate set, so a wide demand is legal there.
        if tier == "T3":
            pass
        else:
            errors.append(
                f"the body asks for a wide gate ({tier} buys a narrow one): "
                + "; ".join(d[:120] for d in demand["demands"][:3])
            )

    # A card must name the suite that owns what it writes, unless it
    # already says so in words. "unstated" is how a worker decides to
    # run the whole suite on its own. A card that writes no Swift code
    # names its own gate command instead (= the devtool's test script).
    if (
        not demand["named_filters"]
        and not demand["named_other"]
        and not demand["narrow_phrase"]
    ):
        errors.append(
            "the body names no suite: name the filtered suite that owns each "
            "touched file, so the gate is narrow and complete"
        )

    return errors


def duplicate_gate_findings(body: str) -> list[str]:
    """The house instruments the card names as its own gate, = = REPORTED.

    A card that names `ci_change_gate.py`, = = `comment_lineage.py`, = =
    `nfi-loc-check.py`, = = `verify-dead.py` or `pre_review_gate.py` is
    naming measurements the battery ALREADY makes, = = so the card's copy
    is a SECOND run of the same measurement.

    MEASURED (the board's last 1169 review cards): = 68% of them name a
    house instrument the battery already runs, = for 1887 duplicate
    invocations, = and the review lane's own tool calls show 963 EXACT
    duplicate gate calls (= 22% of its 4213).

    ⇒ ⇒ ⇒ THIS IS REPORTED, = = NOT A CONTRACT ERROR. = The cards already
    on the board wrote it that way, = and a finding that refuses a card
    would refuse the board's own history; = = and the width gate's own
    contract date carries the same rule (= a card dispatched under the old
    contract is reported, never blocked). = The card's OWN gate (= the
    narrow suite that owns the file it writes) is what the card must name,
    and the house's gates run themselves inside the one battery command.
    """
    duplicates = card_gate_command.house_instrument_commands(body)
    if not duplicates:
        return []
    return [
        "the body names a house instrument as its own gate: "
        + "; ".join(command[:100] for command in duplicates[:3])
        + " (= the battery runs it, = = so naming it again measures it twice)"
    ]


def card_body(card_id: str, board: str = BOARD) -> tuple[str, int | None]:
    """The card's body text and its creation epoch, or ("", None).

    The CLI's `show` output is the primary read and the board file is the
    fallback, for the same reason the sweep needs it: a delegated lane is
    refused the CLI. The fallback is the STRONGER read of the two (= the
    row's own `body` and `created_at`, not a body scraped between printed
    markers and an epoch poked out of prose with a regex), so a card whose
    `show` text this function failed to cut was still measured rather than
    skipped.
    """
    rc, out = _run_hermes(["--board", board, "show", card_id])
    if rc != 0:
        card = board_read.one_card(board, card_id)
        if card is None:
            return "", None
        return str(card.get("body") or ""), card.get("created_at")
    i = out.find("\nBody:\n")
    if i < 0:
        card = board_read.one_card(board, card_id)
        if card is None:
            return "", None
        return str(card.get("body") or ""), card.get("created_at")
    body = out[i + 7 :]
    for marker in ("\nComments (", "\nEvents", "\nRun History"):
        j = body.find(marker)
        if j >= 0:
            body = body[:j]
    created = None
    m = re.search(r"created[_ ]?(?:at)?[:=]\s*(\d{9,})", out, re.I)
    if m:
        created = int(m.group(1))
    return body, created


def report_body(body: str, created_at: int | None = None) -> dict:
    """The gate verdict for one body."""
    tier, reasons = ticket_tier.tier_of(body)
    demand = gate_demands(body)
    errors = contract_errors(body, created_at)
    if created_at is not None and not is_subject(created_at):
        errors = []  # pre-contract card: reported, never blocked
    return {
        "tier": tier,
        "reasons": reasons,
        "duplicate_gates": duplicate_gate_findings(body),
        "gate_width": "wide" if demand["wide"] else (
            "narrow"
            if demand["named_filters"] or demand["named_other"] or demand["narrow_phrase"]
            else "unstated"
        ),
        "named_filters": demand["named_filters"],
        "named_other": demand["named_other"],
        "demands": demand["demands"],
        "findings": errors,
    }


def report_card(card_id: str, board: str = BOARD) -> dict:
    body, created = card_body(card_id, board)
    row = report_body(body, created)
    row["id"] = card_id
    return row


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--body", help="check a card body from a file")
    parser.add_argument("--card", help="check one card on the board")
    parser.add_argument("--check", action="store_true", help="every card on the board")
    parser.add_argument("--board", default=BOARD, help="board slug")
    parser.add_argument("--json", action="store_true", help="machine-readable output")
    parser.add_argument(
        "--plan", action="store_true", help="print the gate contract table"
    )
    args = parser.parse_args()

    if args.plan:
        print("=== wenshu gate-width contract ===")
        print()
        print("T1 (trivial)")
        print("  gate       swift build + ONE filtered suite that owns the touched file")
        print("  may NOT ask for the whole suite, or a red-baseline comparison")
        print()
        print("T2 (standard)")
        print("  gate       swift build + a filtered suite per touched area")
        print("  may NOT ask for the whole suite")
        print()
        print("T3 (deep)")
        print("  gate       the full gate set, incl. a red-baseline comparison")
        print("  MAY ask for the whole suite (= T3 owns the full gate set)")
        print()
        print("Every tier must NAME its gate, as a command:")
        print()
        print("  swift build")
        print("  swift test --filter <the suite that owns the touched file>")
        print()
        print("A card that writes no Swift code names its own gate command")
        print("(= the devtool's own test script, = a docs link check).")
        print()
        print("Measured on this machine, 2026-10-26: one filtered suite is")
        print("10.5 s; the whole tree (531 test files) is 224 s. 21x, and the")
        print("baseline is red, so a whole-suite gate also pays a diff.")
        print()
        print("Say what the card DOES, not what it avoids: this gate reads")
        print("every line, so 'the whole suite is NOT this card's gate' reads")
        print("as a wide-gate DEMAND.")
        return 0

    rows: list[dict] = []

    if args.body:
        body = Path(args.body).read_text(encoding="utf-8")
        rows.append({"id": args.body, **report_body(body)})
    elif args.card:
        rows.append(report_card(args.card, args.board))
    else:
        # ONE reader for the board's card list, shared with the tier
        # contract's sweep: the CLI first, then the board's own file opened
        # READ-ONLY. The CLI is a read, but it runs through the command the
        # kernel gates for write access, so a delegated child (the review
        # lane) was refused here and `gate_width_gate.py --check` -- one of
        # the two commands this card's own HOW TO VERIFY tells the reviewer
        # to run -- ended on "the board could not be read". Measured on
        # 2026-11-24 over the 1124 cards of board `wenshu-par`. A gate the
        # reviewing lane cannot run is a gate nobody ran.
        data = board_read.cards(args.board)
        if data is None:
            if not args.json:
                print("=== the board could not be read ===")
            return 2
        for card in data:
            cid = card.get("id")
            if not cid:
                continue
            body = card.get("body") or ""
            if isinstance(body, bytes):
                body = body.decode("utf-8", "replace")
            rows.append({"id": cid, **report_body(body, card.get("created_at"))})

    if args.json:
        print(json.dumps(rows, indent=2))
    else:
        errors = 0
        for row in rows:
            if row["findings"]:
                errors += 1
                print(f'  {row["id"]}  {row["tier"]}  gate={row["gate_width"]}')
                for finding in row["findings"]:
                    print(f"      ! {finding}")
            for note in row.get("duplicate_gates") or []:
                print(f'  {row["id"]}  {row["tier"]}  gate={row["gate_width"]}')
                print(f"      ~ {note}")
        if errors:
            print(f"=== {errors} card(s) ask for a gate wider than their tier buys ===")
        else:
            print("=== every card names a gate its tier buys ===")

    return 1 if any(r["findings"] for r in rows) else 0


if __name__ == "__main__":
    sys.exit(main())
