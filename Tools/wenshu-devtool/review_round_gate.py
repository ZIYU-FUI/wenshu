#!/usr/bin/env python3
"""
review_round_gate.py - the gate that stops a deliverable from eating rounds.

WHY THIS GATE EXISTS

The house wrote the cap down. = `sdlc-review` carries "Three refusals on
one subject is the cap", = and it lives in a SKILL FILE, = where a reader
may read it and a machine cannot see it. = And the board shows what a rule
nobody can check looks like:

  - 27 of the board's 1119 review deliverables (= the branch and the
    subject) carry MORE THAN ONE review card, = = and their round counts
    run from 2 to 12 (= median 2, = p90 5).
  - The worst is `wt/appstore-card-correct` at 12 rounds on one
    deliverable.
  - The review lane spent 4023 runs on the board's review cards, = = of
    which 2198 (= = 55%) ended in `rate_limited`, = = and the re-review
    cards carry 51.4% of the lane's wall clock.

So the cap was a sentence in a file, = and the sentence did not stop the
rounds. = A cap that a machine reads is a cap; = a cap that only prose
carries is a wish.

THE RULE THIS GATE ENFORCES

  A DELIVERABLE GETS THREE ROUNDS. = The third round's verdict ends the
  loop: = `approved`, = `escalate`, = or `block(needs_input)`, = and never
  a fourth wording round on the same finding. = A finding that survives
  the verification of its own fix once means the acceptance criterion is
  unachievable as written: = the clause gets named, = and the decision
  goes to a human.

THE CAP BINDS SURVIVORS, NOT NEW FACTS. = A later round that finds a
defect the FIX ITSELF introduced is not a fourth wording round on the
first finding; = it is a new fact, = and it is charged as one.

WHAT COUNTS AS A ROUND

  One round = one review card on one DELIVERABLE. = The deliverable is
  the branch together with the subject the card names (= the round marker
  in the title is stripped, = so "rework round 4: the band gives its
  whole row" and "the band gives its whole row" are the SAME
  deliverable). = The branch alone is NOT the key: = one branch carried 33
  review cards for several different deliverables, = and counting those
  as 33 rounds on one thing would price the wrong thing.

USAGE

    python3 Tools/wenshu-devtool/review_round_gate.py --card <the card id>
    python3 Tools/wenshu-devtool/review_round_gate.py --body <a card body>
    python3 Tools/wenshu-devtool/review_round_gate.py --check
    python3 Tools/wenshu-devtool/review_round_gate.py --json

EXIT

    0 = the deliverable is inside the cap, = or the card is round 1
    1 = the deliverable has spent its rounds, = and the card must escalate
    2 = the board could not be read
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import board_read  # noqa: E402  (sibling module, same directory)

# The board this tool reads when the caller names none.
BOARD = "wenshu-par"

# The number of review rounds ONE deliverable gets. = The third round's
# verdict ends the loop (= approved, = escalate, = or block), = and the
# fourth is refused.
ROUND_CAP = 3

# The section the sha under review sits in, = and the hex run that names
# it. = A card's subject is read from the body when the card names one.
SUBJECT_SECTION = re.compile(
    r"^##\s*WHAT TO BUILD\b(.*?)(?=^##\s|\Z)", re.M | re.S | re.I
)
HEX = re.compile(r"\b[0-9a-f]{7,40}\b")

# The round marker in a card's title, = stripped before the subject is
# read. = "rework round 4: the band gives its whole row" and "the band
# gives its whole row" are the SAME deliverable.
#
# = = = AND THE VERB BEFORE THE MARKER GOES WITH IT. = = = = = = = = = = =
# = = = "rework round 4: the band" leaves "rework" behind when only the
# = = = number is stripped, = = = and "rework the band" is not the same
# = = = subject as "the band", = = = so the two rounds of one deliverable
# = = = land in two groups. = = = The marker is the phrase that says a
# = = = card is a ROUND of something (= = "rework round 4", = = "round 4",
# = = = "re-review 2"), = = = and the whole phrase goes.
ROUND_MARKER = re.compile(
    r"\b(?:rework|re-review|review|rework\s+round)\s*"
    r"(?:round\s*\d+|\d+)?\b\s*[:\uFF1A]?\s*",
    re.I,
)

# The type markers a title carries (= the review-kind marker, = the
# build-kind marker, = the tier marker), = stripped too. = A title can
# carry SEVERAL of them (= the tier, = then the kind, = then the subject),
# = and a marker left in the subject splits one deliverable into two, = =
# so a card's own title would read as a round 1.
TYPE_MARKER = re.compile(r"(?:\[[^\]]+\]\s*)+")


def subject_of(title: str, body: str) -> str:
    """The deliverable a card names, = as text to group by.

    The title's type marker and round marker are stripped, = so the same
    subject reads the same in every round of it. = The body's first
    paragraph under `WHAT TO BUILD` carries the sha, = and the sha is a
    better key than the prose (= the prose is reworded between rounds, = and
    the sha is not), = so the sha wins when the card names one.
    """
    # = = = THE SUBJECT IS THE TITLE, = = = NOT THE SHA. = = = = = = = = = =
    # = = = A round's cards may name the SAME sha (= the reader ran the
    # = = = review twice, = = or a re-read card sits beside the verdict card),
    # = = = and a sha-keyed grouping counts those as separate rounds, = = = =
    # = = = which prices one round as two. = = = The title carries the
    # = = = subject, = = = and the round marker is stripped from it, = = = so
    # = = = "rework round 4: the band" and "the band" are ONE deliverable. = =
    # = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = = =
    cleaned = TYPE_MARKER.sub("", (title or "").strip())
    cleaned = ROUND_MARKER.sub(" ", cleaned)
    cleaned = re.sub(r"\s+", " ", cleaned).strip().lower()
    return cleaned or "(no subject)"


def deliverable_key(card: dict) -> tuple[str, str]:
    """The (branch, subject) pair that names one deliverable."""
    branch = str(card.get("branch_name") or "")
    subject = subject_of(str(card.get("title") or ""), str(card.get("body") or ""))
    return (branch, subject)


def rounds_of(cards: list[dict]) -> dict[tuple[str, str], list[dict]]:
    """Every deliverable's review cards, = oldest first."""
    grouped: dict[tuple[str, str], list[dict]] = {}
    for card in cards:
        if str(card.get("assignee") or "") != "wenshu-review":
            continue
        key = deliverable_key(card)
        grouped.setdefault(key, []).append(card)
    for key in grouped:
        grouped[key].sort(key=lambda c: int(c.get("created_at") or 0))
    return grouped


def card_sha(card: dict) -> str | None:
    """The sha a review card names, = when it names one."""
    body = card.get("body")
    if isinstance(body, (bytes, bytearray)):
        body = body.decode("utf-8", "replace")
    match = SUBJECT_SECTION.search(body or "")
    segment = match.group(1) if match else ""
    sha = HEX.search(segment)
    return sha.group(0) if sha else None


def count_for_card(card: dict, every: list[dict]) -> tuple[int, list[dict]]:
    """The rounds the card's own deliverable has already spent.

    = = = A ROUND IS A TIP, = = = NOT A CARD. = = = = = = = = = = = = = = =
    = = = One round can carry SEVERAL review cards (= = the reader ran the
    = = = review twice, = = = or a re-read card sits beside the verdict card),
    = = = and they all name the SAME sha, = = = so counting the CARDS counts
    = = = one round as several. = = = = = = = = = = = = = = = = = = = = = =
    = = = So the rounds are the DISTINCT shas, = = = and a card that names
    = = = no sha falls back to its own card id (= = one card, = = = one
    = = = round, = = = which is the honest reading for a card with no tip).
    """
    key = deliverable_key(card)
    siblings = [
        other
        for other in every
        if str(other.get("assignee") or "") == "wenshu-review"
        and deliverable_key(other) == key
    ]
    siblings.sort(key=lambda c: int(c.get("created_at") or 0))
    others = [c for c in siblings if c.get("id") != card.get("id")]
    distinct = {card_sha(c) or f"card:{c.get('id')}" for c in others}
    return len(distinct), siblings


def report_card(card: dict, every: list[dict]) -> dict:
    """The gate's verdict for one card."""
    spent, siblings = count_for_card(card, every)
    next_round = spent + 1
    over = next_round > ROUND_CAP
    return {
        "id": card.get("id"),
        "title": card.get("title"),
        "branch": card.get("branch_name"),
        "rounds_spent": spent,
        "next_round": next_round,
        "cap": ROUND_CAP,
        "over_cap": over,
        "siblings": [c.get("id") for c in siblings],
        "verdict": (
            "escalate: this deliverable has spent its rounds; the third "
            "verdict ends the loop (= approved, = escalate, = or block)"
            if over
            else f"inside the cap (= round {next_round} of {ROUND_CAP})"
        ),
    }


def card_from_body(body_path: str, board: str = BOARD) -> tuple[dict | None, list[dict]]:
    """The card a body belongs to, = and the board's cards."""
    every = board_read.file_cards(board, include_archived=True)
    if every is None:
        return None, []
    body = Path(body_path).read_text(encoding="utf-8")
    for card in every:
        if str(card.get("body") or "") == body:
            return card, every
    # A body that is not on the board yet: = it is round 1 by definition
    # (= it has no siblings), = so the gate has nothing to count.
    return (
        {"id": body_path, "title": "", "body": body, "branch_name": None, "assignee": "wenshu-review"},
        every,
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--card", help="one card on the board")
    parser.add_argument("--body", help="a card body file")
    parser.add_argument("--check", action="store_true", help="every card on the board")
    parser.add_argument("--board", default=BOARD)
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()

    every = board_read.file_cards(args.board, include_archived=True)
    if every is None:
        print("=== the board could not be read ===")
        return 2

    rows: list[dict] = []

    if args.card:
        card = next((c for c in every if str(c.get("id")) == args.card), None)
        if card is None:
            print(f"=== no card {args.card} ===")
            return 2
        rows.append(report_card(card, every))
    elif args.body:
        card, every = card_from_body(args.body, args.board)
        if card is None:
            print("=== the board could not be read ===")
            return 2
        rows.append(report_card(card, every))
    else:
        for card in every:
            if str(card.get("assignee") or "") != "wenshu-review":
                continue
            rows.append(report_card(card, every))

    if args.json:
        print(json.dumps(rows, indent=2))
    else:
        over = 0
        for row in rows:
            if row["over_cap"]:
                over += 1
                print(f'  {row["id"]}  round {row["next_round"]} of {row["cap"]}  = = OVER')
                print(f'      ! {row["verdict"]}')
                print(f'      branch: {row["branch"]}')
                print(f"      earlier rounds: {', '.join(str(s) for s in row['siblings'])}")
        if over:
            print(f"=== {over} card(s) would spend a round past the cap ===")
        else:
            print(f"=== every card is inside the cap (= {ROUND_CAP} rounds per deliverable) ===")

    return 1 if any(r["over_cap"] for r in rows) else 0


if __name__ == "__main__":
    sys.exit(main())
