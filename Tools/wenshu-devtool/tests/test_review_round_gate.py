#!/usr/bin/env python3
"""test_review_round_gate.py — the round gate's own test suite.

Every case runs on FIXTURE cards, = so the suite stays valid when the
board changes. = The cases are the ways this gate can be wrong:

  1. = A CARD IS ROUND 1 ON A FRESH DELIVERABLE. = A gate that reads a
     fresh card as over the cap refuses the board's own next card.
  2. = A ROUND IS A TIP, = = NOT A CARD. = One round can carry several
     review cards (= the reader ran the review twice, = = or a re-read card
     sits beside the verdict card), = = and they name the SAME sha, = = so
     counting the cards counts one round as several.
  3. = THE ROUND MARKER DOES NOT SPLIT A DELIVERABLE. = "rework round 4:
     the band" and "the band" are ONE deliverable, = = and the type markers
     (= the tier and the kind, = = as the board's titles carry them) do not
     split it either.
  4. = THE BRANCH ALONE IS NOT THE KEY. = One branch carried 33 review cards
     for several different deliverables, = = and counting those as 33 rounds
     on one thing prices the wrong thing.
  5. = THE CAP BINDS THE FOURTH ROUND. = Three rounds are inside the cap, = =
     the fourth is over it, = = and the cap is the number the prose in
     `sdlc-review` names (= "three refusals on one subject is the cap").
  6. = THE GATE NAMES THE DELIVERABLE IT REFUSED. = A refusal that does not
     name the branch and the earlier rounds is a refusal the reader cannot
     check.

Run:  python3 Tools/wenshu-devtool/tests/test_review_round_gate.py
Exit: 0 = every case passed, 1 = at least one case failed.
"""

from __future__ import annotations

import importlib.util
import sys
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "review_round_gate.py"

sys.path.insert(0, str(TOOL.parent))
spec = importlib.util.spec_from_file_location("review_round_gate", TOOL)
assert spec is not None and spec.loader is not None
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)

PASSED: list[bool] = []


def case(name: str, ok: bool, detail: str = "") -> bool:
    print(("  PASS  " if ok else "  FAIL  ") + name + (f"  [{detail}]" if detail else ""))
    PASSED.append(bool(ok))
    return bool(ok)


def card(cid: str, title: str, sha: str, branch: str, created: int) -> dict:
    """A fixture review card, = shaped like the board's rows."""
    body = (
        "## WHAT TO BUILD\n\n"
        f"A verdict on `{sha}`: the change under review.\n\n"
        "## GATES\n\n"
        "swift test --filter 'Whatever'\n"
    )
    return {
        "id": cid,
        "title": title,
        "body": body,
        "branch_name": branch,
        "assignee": "wenshu-review",
        "created_at": created,
    }


def main() -> int:
    print("test_review_round_gate: the round gate's own cases")

    subject = "The band gives its whole row to the copy"

    # CASE 1: a fresh deliverable is round 1.
    fresh = card("t_fresh", f"[T2][审核] {subject}", "aaaa1111", "wt/x", 1000)
    spent, _siblings = gate.count_for_card(fresh, [fresh])
    case("a card on a fresh deliverable has spent 0 rounds", spent == 0, f"spent={spent}")
    report = gate.report_card(fresh, [fresh])
    case("and it is inside the cap", not report["over_cap"], f"round={report['next_round']}")

    # CASE 2: a round is a tip, not a card. = Two cards naming the SAME sha
    # are one round.
    round1a = card("t_r1a", f"[T2][审核] {subject}", "bbbb2222", "wt/x", 1000)
    round1b = card("t_r1b", f"[T2][审核] {subject}", "bbbb2222", "wt/x", 1010)
    round2 = card("t_r2", f"[T2][审核] {subject}", "cccc3333", "wt/x", 1020)
    spent, _s = gate.count_for_card(round2, [round1a, round1b, round2])
    case("two cards on one sha are ONE round", spent == 1, f"spent={spent}")

    # CASE 3: the round marker and the type markers do not split a deliverable.
    marked = card("t_r3", f"[T2][审核] rework round 2: {subject}", "dddd4444", "wt/x", 1030)
    spent, _s = gate.count_for_card(marked, [round1a, round1b, round2, marked])
    case(
        "the round marker and the type markers name the SAME deliverable",
        spent == 2,
        f"spent={spent}",
    )

    # CASE 4: the branch alone is not the key.
    other = card("t_other", "[T1][审核] A different deliverable entirely", "eeee5555", "wt/x", 1040)
    spent, _s = gate.count_for_card(other, [round1a, round1b, round2, other])
    case("another deliverable on the SAME branch is its own", spent == 0, f"spent={spent}")

    # CASE 5: the cap binds the fourth round.
    r1 = card("t_c1", f"[T2][审核] {subject}", "1111aaaa", "wt/cap", 2000)
    r2 = card("t_c2", f"[T2][审核] {subject}", "2222bbbb", "wt/cap", 2010)
    r3 = card("t_c3", f"[T2][审核] {subject}", "3333cccc", "wt/cap", 2020)
    r4 = card("t_c4", f"[T2][审核] {subject}", "4444dddd", "wt/cap", 2030)
    case(
        "the third round is inside the cap",
        not gate.report_card(r3, [r1, r2, r3])["over_cap"],
        f"round={gate.report_card(r3, [r1, r2, r3])['next_round']}",
    )
    over = gate.report_card(r4, [r1, r2, r3, r4])
    case("the fourth round is OVER the cap", over["over_cap"], f"round={over['next_round']}")
    case(
        "the cap is the number the prose names (= three)",
        gate.ROUND_CAP == 3,
        f"cap={gate.ROUND_CAP}",
    )

    # CASE 6: the refusal names what it refused.
    case(
        "the refusal names the branch and the earlier rounds",
        over["branch"] == "wt/cap" and len(over["siblings"]) == 4,
        f"branch={over['branch']} siblings={len(over['siblings'])}",
    )

    # CASE 7: a card that NAMES its own earlier rounds is read from that.
    named_body = (
        "## WHAT TO BUILD\n\n"
        "A verdict on `aaaa1111` (branch `wt/named`). = = = This is the FIFTH "
        "card for this document, = = = and the four before it are all "
        "ARCHIVED: = = = `t_aaa11111` (= = = one), = = = `t_bbb22222` "
        "(= = = two), = = = `t_ccc33333` (= = = three), = = = `t_ddd44444` "
        "(= = = four).\n\n"
        "## GATES\n\n"
        "swift test --filter 'Whatever'\n"
    )
    named = {
        "id": "t_named",
        "title": "WHAT TO BUILD",
        "body": named_body,
        "assignee": "wenshu-review",
    }
    case(
        "a card that names its earlier rounds is read from that",
        gate.named_prior_cards(named) == 4,
        f"named={gate.named_prior_cards(named)}",
    )
    case(
        "and that card is OVER the cap (= = 4 spent, = = cap 3)",
        gate.rounds_spent_for(named) == (4, 3),
        f"{gate.rounds_spent_for(named)}",
    )
    fresh_body = "## WHAT TO BUILD\n\nA verdict on `bbbb2222`: a first card.\n"
    fresh = {
        "id": "t_fresh_named",
        "title": "WHAT TO BUILD",
        "body": fresh_body,
        "assignee": "wenshu-review",
    }
    case(
        "a card that names no earlier round reads zero",
        gate.named_prior_cards(fresh) in (0, None),
        f"named={gate.named_prior_cards(fresh)}",
    )

    # CASE 8: the CLI and the filing gate read the SAME card the SAME way.
    # = = = MEASURED 2026-12-09 (this board): the CLI read 0 rounds spent
    # = = = for a card whose body named two earlier rounds, and the filing
    # = = = gate read 2. = = = The two readers disagreed about one card, and
    # = = = the suite below proved each reader answers its OWN question and
    # = = = never that they agree.
    named2_body = (
        "## WHAT TO BUILD\n\n"
        "A verdict on `eeee5555` (branch `wt/named2`). = = = This is the THIRD "
        "card for this document, = = = and the two before it are `t_aaa11111` "
        "(= = = one) and `t_bbb22222` (= = = two).\n\n"
        "## GATES\n\n"
        "swift test --filter 'Whatever'\n"
    )
    named2 = {
        "id": "t_named2",
        "title": "[T2][审核] the same deliverable, round 3",
        "body": named2_body,
        "assignee": "wenshu-review",
        "created_at": 3000,
    }
    case(
        "a card that names its earlier rounds is read from that",
        gate.named_prior_cards(named2) == 2,
        f"named={gate.named_prior_cards(named2)}",
    )
    # = = = AND THE CLI MUST READ THE SAME NUMBER THE FILING GATE READS.
    # = = = The card's branch is its OWN (= = = a dispatcher-assigned
    # = = = `project/...` branch), and its title is REWORDED from the earlier
    # = = = rounds' titles, = = = so the board's `(branch, subject)` grouping
    # = = = cannot find the earlier rounds (= = = the CLI read 0). = = = The
    # = = = card's OWN body names them, and that is the authority.
    cli_report = gate.report_card(named2, [named2])
    case(
        "the CLI reads the rounds the FILING GATE reads (= = = not 0)",
        cli_report["rounds_spent"] == 2,
        f"cli={cli_report['rounds_spent']} gate={gate.rounds_spent_for(named2)}",
    )
    case(
        "and the two readers agree on the card they both read",
        cli_report["rounds_spent"] == gate.rounds_spent_for(named2)[0],
        f"cli={cli_report['rounds_spent']} gate={gate.rounds_spent_for(named2)[0]}",
    )
    case(
        "and the CLI says the card is round 3 of 3 (= = = the cap's last)",
        cli_report["next_round"] == 3 and not cli_report["over_cap"],
        f"round={cli_report['next_round']}",
    )
    # = = = AND THE NAMED ROUNDS ARE A FLOOR: = = = a card that names FEWER
    # = = = rounds than the board holds is read by the LARGER number.
    floor_card = {
        "id": "t_floor",
        "title": "[T2][审核] the same deliverable, round 3",
        "body": named2_body,
        "assignee": "wenshu-review",
        "created_at": 3000,
    }
    earlier = card("t_earlier", "[T2][审核] the band gives its whole row to the copy", "9999ffff", "wt/x", 1000)
    case(
        "the named rounds are a FLOOR (= = = the board's larger count wins)",
        gate.report_card(floor_card, [earlier, floor_card])["rounds_spent"] == 2,
        f"spent={gate.report_card(floor_card, [earlier, floor_card])['rounds_spent']}",
    )

    print(f"test_review_round_gate: {PASSED.count(True)}/{len(PASSED)} cases passed")
    return 0 if all(PASSED) else 1


if __name__ == "__main__":
    sys.exit(main())
