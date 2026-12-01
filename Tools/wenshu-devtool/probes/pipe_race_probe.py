#!/usr/bin/env python3
"""pipe_race_probe.py — the registry guard's row test, measured over a real pair.

WHAT IT MEASURES. `Scripts/land_card.sh`'s `registry_rows_kept` decides
whether a landing dropped a registry row by testing each window key against
the tip's key list, INSIDE ITS OWN LOOP:

    while IFS= read -r key; do
      if printf '%s\n' "$keys_tip" | grep -qxF -- "$key"; then

The membership test can be written two ways, and the two ways do not agree:

    the PIPE form:   printf '%s\n' "$keys_tip" | grep -qxF -- "$key"
    the HERESTRING:  grep -qxF -- "$key" <<< "$keys_tip"

`grep -qxF` exits at its first match, so the pipe form closes the pipe early;
the writer on the other end (the shell's own `printf`) dies of SIGPIPE (141);
and under `set -uo pipefail` the PIPELINE's status is that 141, so an `if`
reading it takes the ELSE branch for a key that IS PRESENT. The herestring
form makes grep read a temp file: no writer, no SIGPIPE, and the status is
grep's own.

So this probe runs BOTH forms in the guard's OWN shape (one shell, one
pipeline per key, inside the loop) over a real pair of shas and prints, per
form, the SET of per-key pipeline statuses and the rate of trials that would
have refused the landing.

WHAT THE READING IS, AND WHAT IT IS NOT. The SET is the reading: the pipe form
produces 141 on some keys and the herestring form produces 0 on every key.
The RATE is NOT the reading: a refusal happens when `grep` exits before the
writer has finished handing over the list, so the rate moves with the
machine's load (measured across arms on this host: 40 of 40, 28 of 40, 25 of
40, 19 of 40, 20 of 20 and 13 of 20, = = all six on the same tree and the
same pair, = = and the trial count differs per arm too, = = so the arms are
comparable only as COUNT-OF-REFUSALS, never as one rate). A rate quoted as a fact would
be a number the next reader cannot reproduce, so this probe prints the rate
it measured AND the per-key status set, and the doc quotes the set.

WHAT IT DOES NOT CLAIM. It does not measure the guard's verdict (= whether a
row is lost): it measures the STATUS the membership test returns, which is
what the guard reads. The guard's own verdict is measured by the tree's own
case (`Tools/wenshu-devtool/tests/test_land_card_registry_kept.py`, case 7b),
which drives the SHIPPED function.

THE CONDITION IS THE MATCH'S POSITION, NOT A SIZE THRESHOLD. `grep` exiting at
its match is what closes the pipe, so what decides the race is how much the
writer still has to hand over when that happens. This probe prints the
per-size reading with the match FIRST and with the match LAST, so a reader can
see that a list UNDER the pipe's capacity still reproduces it.

Usage:
    python3 pipe_race_probe.py <window-sha> <tip-sha> [trials]

It prints the tree it measured on every line it prints, and exits 2 when it
took no number, so a run that read nothing cannot be read as a clean result.
"""
from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
REG = "docs/agents/nfi.md"

# The repo's OWN row-key extraction, run THROUGH THE SHELL: a python -c
# argument mangles the awk program's quotes, and an EMPTY key list measures
# NOTHING while printing a clean run (= a refusal wearing a green).
AWK = (
    r"""awk '/^\| `/ { line = substr($0, 3); sub(/[[:space:]]*\|[\t ]*$/, "", line); """
    r"""n = split(line, c, /[\t ]*\|[\t ]*/); if (n >= 2) print c[2] }'"""
)


def keys(sha: str) -> list[str]:
    out = subprocess.run(
        ["bash", "-c", f"git -C {REPO} show {sha}:{REG} | {AWK} | sort -u"],
        capture_output=True, text=True, check=True,
    ).stdout
    return sorted({k for k in out.split("\n") if k.strip()})


def pipe_form(window: list[str], tip: list[str], trials: int):
    """The PIPE form: printf | grep -qxF, under pipefail.

    ONE shell per TRIAL (not per key), because a subprocess per key makes the
    probe minutes long and the reader will not run it. Inside the shell, each
    key gets its OWN pipeline, which is the shape the guard uses: the status
    read is the pipeline's, and the pipeline's status is the writer's when the
    writer was still writing.
    """
    tip_blob = "\n".join(tip) + "\n"
    keys_blob = "\n".join(window) + "\n"
    script = (
        "set -uo pipefail\n"
        "TIP=\"$1\"\n"
        "while IFS= read -r key; do\n"
        "  [ -z \"$key\" ] && continue\n"
        "  printf '%s\\n' \"$TIP\" | grep -qxF -- \"$key\"\n"
        "  echo \"$?\"\n"
        "done <<< \"$2\"\n"
    )
    statuses: dict[str, int] = {}
    refused = 0
    for _ in range(trials):
        out = subprocess.run(
            ["bash", "-c", script, "_", tip_blob, keys_blob],
            capture_output=True, text=True,
        ).stdout.split("\n")
        trial_lost = 0
        for line in out:
            st = line.strip()
            if not st:
                continue
            statuses[st] = statuses.get(st, 0) + 1
            if st != "0":
                trial_lost += 1
        if trial_lost:
            refused += 1
    return refused, trials - refused, statuses


def herestring_form(window: list[str], tip: list[str], trials: int):
    """The HERESTRING form: grep -qxF <<< (= a temp file): no writer, no SIGPIPE."""
    tip_blob = "\n".join(tip) + "\n"
    keys_blob = "\n".join(window) + "\n"
    script = (
        "set -uo pipefail\n"
        "TIP=\"$1\"\n"
        "while IFS= read -r key; do\n"
        "  [ -z \"$key\" ] && continue\n"
        "  grep -qxF -- \"$key\" <<< \"$TIP\"\n"
        "  echo \"$?\"\n"
        "done <<< \"$2\"\n"
    )
    refused = 0
    for _ in range(trials):
        out = subprocess.run(
            ["bash", "-c", script, "_", tip_blob, keys_blob],
            capture_output=True, text=True,
        ).stdout.split("\n")
        if any(line.strip() not in ("", "0") for line in out):
            refused += 1
    return refused, trials - refused


def pipe_capacity() -> str:
    """The pipe's capacity on THIS host, MEASURED.

    `fcntl(F_GETPIPE_SZ)` is not callable on Darwin (= the call fails with
    EBADF on both ends), so the capacity is measured the way it matters: a
    non-blocking write tells how much the pipe holds before the writer is
    pushed out. The number is this host's, and the doc quotes it as such.
    """
    r, w = os.pipe()
    try:
        os.set_blocking(w, False)
        try:
            written = os.write(w, b"x" * (4 * 1024 * 1024))
            return f"{written} bytes (measured: a non-blocking write's worth)"
        except BlockingIOError:
            return ">= 4 MiB (the write blocked)"
    finally:
        os.close(r)
        os.close(w)


def _pipe_status(blob: str, key: str, writer: str) -> str:
    """One pipeline's status, with the writer's pattern chosen by the caller.

    writer = "one"    the whole list handed over in ONE write
    writer = "small"  the list handed over line by line (= many small writes,
                      which is what a shell pipeline does, and what makes the
                      race possible: the writer is still writing when grep
                      exits at its match)

    The LIST is the same in both arms (= the same bytes, the same match
    position); only the number of writes differs.
    """
    if writer == "one":
        script = "set -uo pipefail; printf '%s\\n' \"$1\" | grep -qxF -- \"$2\"; echo $?"
        args = ["_", blob.rstrip("\n"), key]
    else:
        script = (
            "set -uo pipefail\n"
            "while IFS= read -r line; do printf '%s\\n' \"$line\"; done <<< \"$1\" | "
            "grep -qxF -- \"$2\"; echo $?\n"
        )
        args = ["_", blob.rstrip("\n"), key]
    return subprocess.run(
        ["bash", "-c", script] + args, capture_output=True, text=True,
    ).stdout.strip()


def match_position_sweep(trials: int = 20) -> None:
    """The race's condition is the MATCH'S POSITION, not a size threshold.

    With the match FIRST, grep exits at once and the writer still has the rest
    of the list to hand over; the pipe closes under it and the writer dies of
    SIGPIPE. With the match LAST, grep has to read the whole list before it
    can exit, so the writer has finished and the status is grep's own.

    So the reading that matters is FIRST-vs-LAST AT ONE SIZE. If FIRST's set
    of statuses contains 141 and LAST's does not, at the SAME size, then the
    size is not the condition.
    """
    print("match position sweep (the same list, the match moved):")
    for size in (8 * 1024, 32 * 1024, 64 * 1024, 112 * 1024):
        filler = "x" * 40
        per = len(filler) + 1
        n = max(2, size // per)
        readings = {}
        for first in (True, False):
            key = "A0000.swift"
            lines = [filler] * n
            lines[0 if first else n - 1] = key
            blob = "\n".join(lines) + "\n"
            seen = set()
            for _ in range(trials):
                seen.add(_pipe_status(blob, key, "small"))
            readings["FIRST" if first else "LAST"] = sorted(seen)
        print(f"  {size:>7} bytes  match FIRST -> pipeline status {readings['FIRST']}"
              f"   match LAST -> pipeline status {readings['LAST']}")


def writer_pattern_isolation(size: int = 32 * 1024, trials: int = 20) -> None:
    """Three writer patterns at ONE size: only the many-small-writes one races.

    This is the arm that names the mechanism instead of the symptom: the
    status does not depend on how BIG the list is, it depends on whether the
    writer is still handing data over when grep exits at its match.
    """
    print(f"writer pattern isolation (one size = {size} bytes, match FIRST):")
    filler = "x" * 40
    n = max(2, size // (len(filler) + 1))
    key = "A0000.swift"
    lines = [filler] * n
    lines[0] = key
    blob = "\n".join(lines) + "\n"
    for writer, label in (("one", "one big write"), ("small", "many small writes")):
        seen = set()
        for _ in range(trials):
            seen.add(_pipe_status(blob, key, writer))
        print(f"  {label:<18} -> pipeline status {sorted(seen)}")
    seen = set()
    for _ in range(trials):
        seen.add(subprocess.run(
            ["bash", "-c",
             "set -uo pipefail; grep -qxF -- \"$1\" <<< \"$2\"; echo $?",
             "_", key, blob],
            capture_output=True, text=True,
        ).stdout.strip())
    print(f"  {'herestring':<18} -> pipeline status {sorted(seen)}")


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    window_sha = sys.argv[1]
    tip_sha = sys.argv[2]
    trials = int(sys.argv[3]) if len(sys.argv) > 3 else 40

    window = keys(window_sha)
    tip = keys(tip_sha)
    if not window or not tip:
        print(f"tree: {REPO}")
        print("read no registry keys (= NOT measured, = NOT clean)")
        return 2

    wb = ("\n".join(window) + "\n").encode()
    tb = ("\n".join(tip) + "\n").encode()
    print(f"tree: {REPO}")
    print(f"window {window_sha}: {len(window)} keys, {len(wb)} bytes of key list")
    print(f"tip    {tip_sha}: {len(tip)} keys, {len(tb)} bytes of key list")
    print(f"the tip's keys the window does NOT carry: {len(set(window) - set(tip))}")

    refused, clean, statuses = pipe_form(window, tip, trials)
    print(f"PIPE form:      refused {refused}/{trials}, clean {clean}/{trials}")
    print(f"  per-key pipeline statuses: {statuses}")
    r2, c2 = herestring_form(window, tip, trials)
    print(f"HERESTRING form: refused {r2}/{trials}, clean {c2}/{trials}")
    print(f"pipe capacity on this host: {pipe_capacity()}")
    match_position_sweep()
    writer_pattern_isolation()
    return 0


if __name__ == "__main__":
    sys.exit(main())
