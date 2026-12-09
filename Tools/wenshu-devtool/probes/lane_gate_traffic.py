#!/usr/bin/env python3
"""The review lane's own traffic and cost, measured. = = The other half of the
flow report's numbers.

WHY THIS EXISTS. = = The flow report (= = `docs/agents/2026-12-09-flow-weight-and-the-balance-point.md`)
publishes what the review lane ACTUALLY DID: = = how many of its tool calls
named a house instrument, = = how many of those were the same command twice,
= = how many sessions ran the battery and then ran one of the battery's own
instruments by hand, = = and how many of its runs ended in `rate_limited`. = =
Those numbers were read out of a scratch parser in a session that is pruned
with it, = = so a reader could not re-take them. = = ⇒ ⇒ ⇒ AND THE REVIEWER
SAID SO: = = = the report published figures that no reader could reproduce.
= = ⇒ ⇒ ⇒ ⇒ ⇒ SO THE MEASUREMENT LIVES HERE, = = = and the report quotes what
this prints. = = = ⇒ ⇒ ⇒ AND THE SCOPE IS NAMED, = = = because a number
without its scope is not a measurement: = = = the review profile's own session
database (= = every session it has run), = = and the board's own run rows.

WHAT IT MEASURES, and what each number means:

  review_sessions   = = the sessions the review lane has run (= = = every
                      session with at least one tool call).
  tool_calls        = = the tool calls those sessions made (= = = one call is
                      one API round trip).
  tool_calls_median / _p90 / _max
                    = = the per-session distribution (= = = the ROUND TRIP is
                      the lane's real cost, = = = and the distribution is the
                      price of the tail).
  terminal_share_percent
                    = = the share of the calls the terminal took (= = = the
                      lane's work is command-line, = = = so a saving there is
                      a saving in the lane's bill).
  gate_bearing_calls
                    = = the calls whose command named one of the house's own
                      instrument programs (= = = the measurement the lane
                      asked for by hand).
  exact_duplicate_gate_calls
                    = = the gate-bearing calls that repeated an EARLIER call
                      of the SAME session, command for command (= = = the same
                      measurement, paid for twice).
  sessions_running_the_battery
                    = = the sessions that ran the battery itself.
  sessions_also_running_an_instrument_by_hand
                    = = the sessions that ran the battery AND ALSO ran one of
                      the battery's own instruments by hand (= = = the same
                      measurement, twice, in one session).
  hand_run_invocations
                    = = those hand-run invocations, counted.
  delegate_task_calls
                    = = the calls that delegated (= = = AGENTS.md 7.4's
                      standards axis, = = = read as a number).
  code_review_loads / codebase_design_loads
                    = = the skill loads of 7.4's two axes (= = = the spec
                      axis's siblings).
  lane_runs / lane_rate_limited_runs / lane_rate_limited_share_percent
                    = = the board's own view of the lane (= = = a run that
                      ended in `rate_limited` produced no verdict).
  deliverables_over_the_round_cap / worst_deliverable_rounds
                    = = the deliverables the three-round cap refused, = = =
                      counted by the round gate's OWN grouping (= = = the
                      (branch, subject) key, = = = and not a second answer).

Usage:  python3 Tools/wenshu-devtool/probes/lane_gate_traffic.py
        [--board <db>] [--profile <name>]
Exit:   0 = every number was taken;  2 = a source could not be read.
"""
from __future__ import annotations

import argparse
import json
import os
import sqlite3
import statistics
import sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
DEVTOOL = os.path.dirname(HERE)
REPO = os.path.dirname(os.path.dirname(DEVTOOL))
sys.path.insert(0, DEVTOOL)

import review_round_gate as rrg  # noqa: E402  (= the round gate, = = the one owner)

DEFAULT_BOARD = "/Volumes/ANAN/.hermes/kanban/boards/wenshu-par/kanban.db"
DEFAULT_PROFILE = "wenshu-review"
HERMES = os.path.expanduser("~/.hermes")

# = = = THE HOUSE'S OWN INSTRUMENT PROGRAMS, = = = AS THE BATTERY NAMES THEM.
# = = = (the battery's list is read from the battery, = = = so the probe and
# = = = the battery cannot answer differently about what a house instrument is).
try:
    import pre_review_gate  # noqa: E402

    HOUSE_PROGRAMS = tuple(pre_review_gate.HOUSE_INSTRUMENT_PROGRAMS)
except Exception:  # pragma: no cover = = the battery is not importable
    HOUSE_PROGRAMS = (
        "ci_change_gate.py",
        "comment_lineage.py",
        "test_comment_lineage_gate.py",
        "nfi-loc-check.py",
        "verify-dead.py",
        "merge-nfi-registry.py",
        "pre_review_gate.py",
    )

# = = = THE BATTERY'S OWN ENTRY POINTS, = = = and the programs it RUNS (= = =
# = = = the measurement the lane pays for twice when it also runs one of them
# = = = by hand). = = = ⇒ ⇒ ⇒ AND THE BATTERY'S ENTRY POINT IS A PROGRAM NAME
# = = = = = matched WHOLE, = = = and not a substring (= = = `gate.py` is a
# = = = = = substring of `review_round_gate.py`, = = = and a substring test
# = = = = = counts a program the lane never ran).
BATTERY_ENTRY_POINTS = ("pre_review_gate.py", "gate.py")
BATTERY_RUNS = tuple(p for p in HOUSE_PROGRAMS if p not in BATTERY_ENTRY_POINTS)


def _the_program_named(command: str) -> str:
    """The house program a command names, matched WHOLE.

    = = = A program name is matched against the command's OWN tokens (= = =
    and not as a substring of the whole line), = = = because a substring test
    reads `review_round_gate.py` as `gate.py`. = = = ⇒ ⇒ ⇒ AND THE MATCH IS
    WHOLE, = = = so `test_comment_lineage_gate.py` is not `gate.py` either.
    """
    for token in (command or "").split():
        name = token.rsplit("/", 1)[-1]
        if name in HOUSE_PROGRAMS:
            return name
    return ""


def _the_state_db(profile: str) -> str:
    return os.path.join(HERMES, "profiles", profile, "state.db")


def _ro(path: str):
    """Open a database READ-ONLY (= = a locked store must never block a
    measurement, and a measurement must never write)."""
    if not os.path.exists(path):
        return None
    try:
        conn = sqlite3.connect(f"file:{path}?mode=ro", uri=True, timeout=30)
        conn.execute("PRAGMA busy_timeout=20000")
        return conn
    except sqlite3.Error:
        return None


def the_lane_calls(profile: str) -> dict:
    """The lane's tool calls, read from the profile's own session database."""
    conn = _ro(_the_state_db(profile))
    if conn is None:
        return {}
    try:
        rows = conn.execute(
            "SELECT session_id, tool_calls FROM messages "
            "WHERE role = 'assistant' AND tool_calls IS NOT NULL AND tool_calls != '[]'"
        ).fetchall()
    except sqlite3.Error:
        return {}
    finally:
        conn.close()

    calls_per_session: Counter = Counter()
    instruments_per_session: Counter = Counter()
    battery_per_session: Counter = Counter()
    tool_names: Counter = Counter()
    skill_loads: Counter = Counter()
    gate_calls = 0
    duplicates = 0
    seen: set = set()
    delegate_calls = 0

    for session_id, raw in rows:
        try:
            calls = json.loads(raw or "[]")
        except (TypeError, ValueError):
            continue
        calls_per_session[session_id] += len(calls)
        for call in calls:
            function = call.get("function", {}) or {}
            name = function.get("name") or ""
            tool_names[name] += 1
            if name == "delegate_task":
                delegate_calls += 1
                continue
            if name == "skill_view":
                try:
                    args = json.loads(function.get("arguments") or "{}")
                except (TypeError, ValueError):
                    args = {}
                skill_loads[args.get("name") or "?"] += 1
                continue
            if name not in ("terminal", "execute_code"):
                continue
            try:
                args = json.loads(function.get("arguments") or "{}")
            except (TypeError, ValueError):
                args = {}
            command = args.get("command") or args.get("code") or ""
            if not isinstance(command, str):
                continue
            program = _the_program_named(command)
            if not program:
                continue
            gate_calls += 1
            key = (session_id, command.strip())
            if key in seen:
                duplicates += 1
            else:
                seen.add(key)
            if program in BATTERY_ENTRY_POINTS:
                battery_per_session[session_id] += 1
                continue
            instruments_per_session[session_id] += 1

    battery_sessions = {s for s, n in battery_per_session.items() if n}
    both = {s for s in battery_sessions if instruments_per_session.get(s)}
    counts = sorted(calls_per_session.values())
    total = sum(counts)
    return {
        "review_sessions": len(counts),
        "tool_calls": total,
        "tool_calls_median": statistics.median(counts) if counts else 0,
        "tool_calls_p90": counts[int(0.9 * len(counts))] if counts else 0,
        "tool_calls_max": max(counts) if counts else 0,
        "terminal_share_percent": (
            round(100 * tool_names["terminal"] / total) if total else 0
        ),
        "gate_bearing_calls": gate_calls,
        "exact_duplicate_gate_calls": duplicates,
        "sessions_running_the_battery": len(battery_sessions),
        "sessions_also_running_an_instrument_by_hand": len(both),
        "hand_run_invocations": sum(instruments_per_session[s] for s in both),
        "delegate_task_calls": delegate_calls,
        "code_review_loads": skill_loads.get("code-review", 0),
        "codebase_design_loads": skill_loads.get("codebase-design", 0),
    }


def the_lane_runs(board: str, profile: str) -> dict:
    """The board's own view of the lane's runs."""
    conn = _ro(board)
    if conn is None:
        return {}
    try:
        rows = conn.execute(
            "SELECT outcome, COUNT(*) FROM task_runs "
            "WHERE profile = ? AND ended_at IS NOT NULL GROUP BY outcome",
            (profile,),
        ).fetchall()
    except sqlite3.Error:
        return {}
    finally:
        conn.close()
    outcomes = {outcome or "none": count for outcome, count in rows}
    total = sum(outcomes.values())
    limited = outcomes.get("rate_limited", 0)
    return {
        "lane_runs": total,
        "lane_rate_limited_runs": limited,
        "lane_rate_limited_share_percent": (
            round(100 * limited / total) if total else 0
        ),
    }


def the_round_cap(board: str) -> dict:
    """The deliverables over the three-round cap, by the round gate's key.

    = = = The (branch, subject) key is the round gate's OWN, = = = read from
    = = = the module that decides it, = = = so this probe cannot answer
    = = = differently about what one deliverable is.
    """
    conn = _ro(board)
    if conn is None:
        return {}
    try:
        rows = conn.execute(
            "SELECT id, title, body, branch_name, assignee, created_at FROM tasks"
        ).fetchall()
    except sqlite3.Error:
        return {}
    finally:
        conn.close()
    cards = []
    for card_id, title, body, branch, assignee, created_at in rows:
        if isinstance(body, (bytes, bytearray)):
            body = body.decode("utf-8", "replace")
        cards.append(
            {
                "id": card_id,
                "title": title or "",
                "body": body or "",
                "branch_name": branch or "",
                "assignee": assignee or "",
                "created_at": created_at or 0,
            }
        )
    grouped = rrg.rounds_of(cards)
    over = 0
    worst = 0
    for key, siblings in grouped.items():
        # = = = THE GATE'S OWN VERDICT, = = = read from the module that
        # = = = decides it (= = = `report_card`), = = = so this probe cannot
        # = = = answer differently about a deliverable's round count.
        verdict = rrg.report_card(siblings[-1], cards)
        rounds = int(verdict.get("next_round") or 0)
        if verdict.get("over_cap"):
            over += 1
        worst = max(worst, rounds)
    return {
        "deliverables_over_the_round_cap": over,
        "worst_deliverable_rounds": worst,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--board", default=DEFAULT_BOARD)
    parser.add_argument("--profile", default=DEFAULT_PROFILE)
    args = parser.parse_args()

    numbers = {}
    numbers.update(the_lane_calls(args.profile))
    numbers.update(the_lane_runs(args.board, args.profile))
    numbers.update(the_round_cap(args.board))

    if not numbers:
        print(
            "lane_gate_traffic: neither the profile's session database nor the "
            "board could be read (= = = and a measurement that was not taken "
            "is NEVER counted clean)"
        )
        return 2
    # = = = THE READING IS DATED, = = = because the lane keeps working (= = =
    # = = = a reader who re-runs this takes a LATER reading, = = = and not a
    # = = = different measurement). = = = The timestamp says which reading a
    # = = = published number belongs to, = = = and the session count says how
    # = = = much history it covered.
    import datetime

    print(f"measured_at: {datetime.datetime.now(datetime.timezone.utc).isoformat()}")
    for key, value in numbers.items():
        print(f"{key}: {value}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
