#!/usr/bin/env python3
"""sidebar_reload_guard_trials.py — the sidebar reload guard, run as a trial SET per arm.

THE SUBJECT

The guard "The selection does not rebuild the tree" in
Tests/WenshuAppTests/Library/View/SidebarTreeReloadTests.swift, run as the suite
`SidebarTreeReloadTests`. It counts the reads the sidebar's own loaders perform
while the selection moves, and it claims that count does not move.

WHY A SET AND NOT ONE RUN

The guard's red is intermittent, so a single green run is not the claim. The
first load of the view reads the library in two waves, and a baseline captured
inside the first wave reports the load as a rebuild: on a tree with no change in
it at all the same command goes red on a minority of runs and green on the rest.
The earlier arm-order experiment on that suite also flipped its reading with the
order, which is the cold build and not the tree. So this probe runs the suite
`--trials` times per arm against a warmed build, and prints the red count AND
the failure set, because a count moves with the machine's load while a set does
not.

WHAT IT PRINTS

  header: the probe name, the tree it runs from, the suite, the trial count, the
          per-trial wait, the scratch root, the core count and the load average
  per trial: exit code, red / green / no-reading, seconds, loadavg(1), the test
             count the run summary reported (= proof the filter ran something)
  per arm:   the red count out of the trials, the site set taken from
             Tools/wenshu-devtool/swift_test_compare.py (= the same reader that
             compares two logs, so these are the sets IT compares), the issue
             lines exactly as the run printed them, and the same lines with
             every digit collapsed to N (= the shape two arms are compared on)
  across two arms: the two-log reader run as a subprocess over the two aggregate
             logs, with its own exit code printed
  at the end: one `count:` line per arm, and the probe's own `exit:` code

The load average is printed because the machine this runs on is not guaranteed
idle: a reader must be able to reuse the numbers without assuming quiet air.

ARMS

An arm is `label=rev` (a commit, branch or tag in this repository) or
`label=/path/to/checkout` (a tree already on disk, used as it stands and never
written to). A rev is checked out into a detached worktree under the scratch
root, named `arm-<sha>`, and built once before trial 1 so that no trial pays a
cold build. An arm directory that already exists at that sha is reused warm; one
that exists at another sha is refused rather than moved, because it may be
another session's tree.

WRITES

Only under the scratch root (default `<repo>/.scratch/probe-worktrees`, which
this repository's ignore file already excludes). Worktrees this run created are
removed at the end unless `--keep` is given; worktrees it reused are left as
they were found. Nothing in the repository is written, and no app state is read:
the fixture the suite builds lives in the temporary directory.

USAGE

  python3 Tools/wenshu-devtool/probes/sidebar_reload_guard_trials.py \
      --arm main=870cf1f259 --arm tip=fe8eb2fad5 --trials 10 --wait 300

  python3 Tools/wenshu-devtool/probes/sidebar_reload_guard_trials.py --selftest

The `--selftest` mode runs the classification cases above on fixtures and needs
no build, no arm, and no idle machine: it is the half that shows the printed
counts have teeth, since a probe that has only ever reported green has never
been seen to be able to report red.

EXIT

  0  every trial of every arm produced a run summary this probe could read
  1  a trial timed out, crashed, or printed no run summary (= the arm's count is
     a partial, and a partial count is not the reading the guard is judged by)
  2  an arm produced no reading at all (= the rev does not resolve, the checkout
     or the build failed, or no trial could be run). A count of nobody's tree is
     never reported as a measurement.
"""
from __future__ import annotations

import argparse
import datetime as dt
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEVTOOL = HERE.parent
REPO = DEVTOOL.parents[1]

sys.path.insert(0, str(DEVTOOL))
# The house's own two-log reader. Its extractors are imported, never copied:
# a probe that re-derived the failure grammar would print sets that the reader
# comparing the same two logs does not agree with.
import swift_test_compare  # noqa: E402

SUITE = "SidebarTreeReloadTests"

# The run summary Swift Testing prints. The match is on the sentence, not on
# the unit, because the toolchain localises its timings on this host.
RUN_SUMMARY = re.compile(r"Test run with (\d+) tests? in (\d+) suites? (passed|failed)", re.I)
XCTEST_TALLY = re.compile(
    r"Executed (\d+) tests?, with (?:\d+ tests? skipped and )?(\d+) failures?", re.I
)
# One line per failed expectation: the site the run reports.
ISSUE_LINE = re.compile(r"recorded an issue at\s+\S+:\d+:\d+")
# What follows an issue line is that issue's own block: the guard's message, the
# source context, and the expression dump. A block ends at the next result line.
BLOCK_END = re.compile(r"^(?:Test|Suite|Test run|Note:|warning:|error:)")
# The guard's own reading, spelled out in its message and in its dump.
DIGITS = re.compile(r"\d+")
READS_PAIR = re.compile(r"went from \d+ to \d+")
# Swift Testing's status glyphs live in the Unicode private-use areas. They are
# decoration on the line, and a set that carries them is not copy-comparable.
MARKER = re.compile(r"[\ue000-\uf8ff\U000f0000-\U000ffffd\U00100000-\U0010fffd]")


def clean(line: str) -> str:
    return MARKER.sub("", line).strip()


def is_dump(line: str) -> bool:
    """An expression-dump or source-context line, not the guard's message."""
    return "\u2192" in line or line.startswith("//")


def git(*args: str, cwd: Path = REPO) -> tuple[int, str]:
    proc = subprocess.run(
        ["git", "-c", "color.ui=false", *args], cwd=str(cwd), capture_output=True, text=True
    )
    return proc.returncode, proc.stdout.strip()


def resolve_rev(rev: str) -> str | None:
    """The commit a rev names, or None. A tree or blob is not an arm."""
    rc, out = git("rev-parse", "--verify", "--quiet", f"{rev}^{{commit}}")
    return out if rc == 0 and out else None


def head_of(directory: Path) -> str | None:
    rc, out = git("rev-parse", "HEAD", cwd=directory)
    return out if rc == 0 and out else None


def short(sha: str, width: int = 10) -> str:
    return sha[:width]


def loadavg() -> tuple[float, float, float]:
    try:
        return os.getloadavg()
    except OSError:
        return (float("nan"), float("nan"), float("nan"))


def cores() -> int:
    return os.cpu_count() or 0


def parse_arm(spec: str) -> tuple[str, str]:
    """`label=ref`, or a bare ref whose label comes from what it is."""
    if "=" in spec and not spec.startswith("="):
        label, _, ref = spec.partition("=")
        return label.strip() or "arm", ref.strip()
    bare = Path(spec).expanduser()
    if bare.is_dir():
        return bare.resolve().name, spec
    sha = resolve_rev(spec)
    return (short(sha) if sha else short(spec)), spec


def arm_dir_for(root: Path, sha: str) -> Path:
    return root / f"arm-{short(sha)}"


def checkout_for(label: str, ref: str, root: Path, notes: list[str]) -> tuple[Path | None, str, bool]:
    """The directory holding the arm, its commit, and whether this run built it.

    Returns (None, "", False) when the arm cannot be measured, with the reason
    already appended to notes.
    """
    path = Path(ref).expanduser()
    if path.is_dir():
        sha = head_of(path)
        if not sha:
            notes.append(f"arm {label}: {path} is not a git checkout")
            return None, "", False
        rc, dirty = git("status", "--porcelain", cwd=path)
        if rc != 0:
            notes.append(f"arm {label}: {path} could not be read")
            return None, "", False
        if dirty:
            notes.append(
                f"arm {label}: {path} is DIRTY (= {len(dirty.splitlines())} line(s) of "
                "git status), so its reading is that working tree's, not any commit's"
            )
        return path, sha, False

    sha = resolve_rev(ref)
    if not sha:
        notes.append(f"arm {label}: {ref} does not resolve to a commit here")
        return None, "", False

    target = arm_dir_for(root, sha)
    if target.exists():
        existing = head_of(target)
        if existing != sha:
            notes.append(
                f"arm {label}: {target} is a worktree at {short(existing or 'nothing')}, "
                f"not at {short(sha)} (= pass --keep, or remove it; this run does not "
                "move another run's checkout)"
            )
            return None, "", False
        notes.append(f"arm {label}: reusing warm checkout {target}")
        return target, sha, False

    target.parent.mkdir(parents=True, exist_ok=True)
    proc = subprocess.run(
        ["git", "-C", str(REPO), "worktree", "add", "--detach", str(target), sha],
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        notes.append(
            f"arm {label}: git worktree add failed for {short(sha)}: "
            f"{proc.stderr.strip().splitlines()[-1] if proc.stderr.strip() else 'no message'}"
        )
        return None, "", False
    notes.append(f"arm {label}: created detached checkout {target}")
    return target, sha, True


def warm_build(directory: Path, budget: int) -> tuple[bool, float]:
    """Build the test bundle once, so no trial pays a cold build."""
    started = time.monotonic()
    try:
        proc = subprocess.run(
            ["swift", "build", "--build-tests"], cwd=str(directory),
            capture_output=True, text=True, timeout=budget,
        )
    except subprocess.TimeoutExpired:
        return False, time.monotonic() - started
    return proc.returncode == 0, time.monotonic() - started


def classify(text: str, rc: int, timed_out: bool) -> tuple[str, int]:
    """(status, tests seen). red / green / no-reading are the only outcomes."""
    if timed_out:
        return "no-reading (trial timed out)", 0
    summary = RUN_SUMMARY.search(text)
    if summary:
        tests = int(summary.group(1))
        verdict = summary.group(3).lower()
        if verdict == "failed":
            return "red", tests
        if rc == 0:
            return "green", tests
        # The summary says the suite passed and the toolchain still exited
        # nonzero: that is a red run of a different shape, never a green.
        return "red (summary passed, exit nonzero)", tests
    tally = XCTEST_TALLY.findall(text)
    if tally:
        failed = sum(int(f) for _n, f in tally)
        executed = max(int(n) for n, _f in tally) if tally else 0
        return ("red" if failed or rc != 0 else "green"), executed
    return ("no-reading (exit nonzero, no summary)" if rc != 0 else "no-reading"), 0


def shape(line: str) -> str:
    """The issue line with every digit collapsed: the two arms' comparison key."""
    return DIGITS.sub("N", line)


def extract(text: str) -> tuple[set[str], set[str], set[str]]:
    """The issue lines, the guard's own message lines, and its reads readings.

    The site keys come from swift_test_compare (see the header); the message
    lines come from the block that follows each issue, which is where the guard
    spells out the count it compared.
    """
    issues: set[str] = set()
    messages: set[str] = set()
    lines = text.splitlines()
    index = 0
    while index < len(lines):
        line = clean(lines[index])
        if ISSUE_LINE.search(line):
            issues.add(line)
            follow = index + 1
            while follow < len(lines):
                detail = clean(lines[follow])
                if not detail or BLOCK_END.match(detail):
                    break
                if not is_dump(detail):
                    messages.add(detail)
                follow += 1
            index = follow
            continue
        index += 1
    pairs = {match.group(0) for match in READS_PAIR.finditer(text)}
    return issues, messages, pairs


def run_arm(label: str, sha: str, directory: Path, trials: int, wait: int,
            suite: str, logdir: Path, out) -> dict:
    """The trial set for one arm, printed as it is measured."""
    aggregate: list[str] = []
    rows: list[dict] = []
    for number in range(1, trials + 1):
        before = loadavg()[0]
        started = time.monotonic()
        timed_out = False
        try:
            proc = subprocess.run(
                ["swift", "test", "--filter", suite], cwd=str(directory),
                capture_output=True, text=True, timeout=wait,
            )
            rc, text = proc.returncode, proc.stdout + proc.stderr
        except subprocess.TimeoutExpired as exc:
            rc, timed_out = 124, True
            text = (exc.stdout or b"").decode(errors="replace") + (exc.stderr or b"").decode(errors="replace")
        elapsed = time.monotonic() - started
        after = loadavg()[0]
        status, tests = classify(text, rc, timed_out)
        sites = swift_test_compare._swift_failures(text) | swift_test_compare._xctest_failures(text)
        issues, messages, pairs = extract(text)
        rows.append({
            "number": number, "rc": rc, "status": status, "tests": tests,
            "seconds": elapsed, "load": max(before, after), "readable": not timed_out,
            "sites": sites, "issues": issues, "messages": messages, "pairs": pairs,
            "text": text,
        })
        aggregate.append(f"===== trial {number}: rc={rc} {status} "
                         f"({elapsed:.1f}s, loadavg1 {before:.2f}) =====\n{text}")
        out(f"  trial {number:>2}: rc={rc} {status} after {elapsed:.1f}s "
            f"loadavg1={before:.2f} tests={tests}")
        for site in sorted(sites):
            out(f"      site: {site}")
        for message in sorted(messages):
            out(f"      said: {message}")
        for pair in sorted(pairs):
            out(f"      read: {pair}")

    logpath = logdir / f"{re.sub(r'[^A-Za-z0-9._-]', '_', label)}.log"
    logpath.write_text("\n".join(aggregate), encoding="utf-8")

    red = sum(1 for r in rows if r["status"].startswith("red"))
    unreadable = sum(1 for r in rows if not r["status"].startswith(("red", "green")))
    sites_all: set[str] = set()
    issues_all: set[str] = set()
    messages_all: set[str] = set()
    pairs_all: set[str] = set()
    for row in rows:
        sites_all |= row["sites"]
        issues_all |= row["issues"]
        messages_all |= row["messages"]
        pairs_all |= row["pairs"]
    return {
        "label": label, "sha": sha, "rows": rows, "red": red, "unreadable": unreadable,
        "sites": sites_all, "issues": issues_all, "messages": messages_all,
        "pairs": pairs_all, "log": logpath,
    }


def print_arm(result: dict, out) -> None:
    trials = len(result["rows"])
    out(f"  red count: {result['red']} of {trials} trial(s)"
        + (f"  ({result['unreadable']} trial(s) gave no reading)" if result["unreadable"] else ""))
    for name, values in (
        ("failure site set", result["sites"]),
        ("failure issue-line set", result["issues"]),
        ("failure message set", result["messages"]),
        ("reads readings seen (from N to M)", result["pairs"]),
    ):
        out(f"  {name} ({len(values)}):")
        for value in sorted(values) or ["(none)"]:
            out(f"    {value}")
    shapes = sorted({shape(line) for line in result["issues"] | result["messages"]})
    out(f"  failure shape set, digits collapsed ({len(shapes)}):")
    for line in shapes or ["(none)"]:
        out(f"    {line}")


def compare_two_logs(base: dict, tip: dict, out) -> None:
    """The house's own two-log reader, over the two aggregate logs."""
    script = DEVTOOL / "swift_test_compare.py"
    proc = subprocess.run(
        [sys.executable, str(script), str(base["log"]), str(tip["log"]),
         "--base-label", f"arm {base['label']} {short(base['sha'])}",
         "--tip-label", f"arm {tip['label']} {short(tip['sha'])}"],
        capture_output=True, text=True,
    )
    out(f"  exit code: {proc.returncode}")
    for line in proc.stdout.splitlines():
        out(f"  | {line}")
    for line in proc.stderr.splitlines():
        out(f"  ! {line}")


def selftest(out) -> int:
    """The probe's own arms, so a reading can be checked without a build.

    Each case calls the functions the run calls. A probe that has only ever
    printed green has no proven discriminating power, and this suite's subject
    is a suite that goes red on a minority of runs.
    """
    green = "􀁽  Test run with 2 tests in 1 suite passed after 2.872 seconds."
    red = "\n".join([
        ' 􀢄  Test "The selection does not rebuild the tree" recorded an issue at '
        "SidebarTreeReloadTests.swift:189:9: Expectation failed: fixture.counter.count == afterFirstLoad",
        " 􀄵  // ⇒ ⇒ ⇒ THE SELECTION IS A SCOPE, = NOT A CHANGE OF THE TREE:",
        " 􀄵  the selection MUST NOT re-read the library (= a scope change); the reads went from 3 to 6.",
        " 􀄵  fixture.counter.count == afterFirstLoad → false",
        " 􀄵    fixture.counter.count → 6",
        " 􀢄  Suite SidebarTreeReloadTests failed after 1.152 seconds with 1 issue.",
        " 􀢄  Test run with 2 tests in 1 suite failed after 1.152 seconds with 1 issue.",
    ])
    xctest_red = "Test Case '-[WenshuAppTests.Suite case]' failed (0.100 seconds).\nExecuted 10 tests, with 1 failure"
    build_failure = "error: emit-module command failed with exit code 1"
    cases = [
        ("a green run is green", classify(green, 0, False), ("green", 2)),
        ("a red run is red", classify(red, 1, False)[0].startswith("red"), True),
        ("a red run names its site", classify(red, 1, False)[1], 2),
        ("a timed-out trial is no reading", classify(red, 124, True)[0].startswith("no-reading"), True),
        ("a run with no summary is no reading", classify(build_failure, 1, False)[0].startswith("no-reading"), True),
        ("a summary that passed on a nonzero exit is red",
         classify(green, 1, False)[0].startswith("red"), True),
        ("the XCTest tally's failure is red", classify(xctest_red, 1, False)[0].startswith("red"), True),
        ("the XCTest tally's zero is green",
         classify("Executed 10 tests, with 0 failures", 0, False)[0], "green"),
    ]
    issues, messages, pairs = extract(red)
    cases += [
        ("the issue line carries its site", any("189:9" in line for line in issues), True),
        ("the message line is the guard's own sentence",
         any("the reads went from 3 to 6." in line for line in messages), True),
        ("the source context is not read as a message",
         any("THE SELECTION IS A SCOPE" in line for line in messages), False),
        ("the expression dump is not read as a message",
         any("→" in line for line in messages), False),
        ("the reading is printed as the pair it is", pairs, {"went from 3 to 6"}),
        ("a green run's sets are empty", extract(green), (set(), set(), set())),
        ("the shape collapses the numbers only",
         shape("the reads went from 3 to 6."), "the reads went from N to N."),
        ("the shape keeps the words",
         shape("the reads went from N to N."), "the reads went from N to N."),
    ]
    failures = 0
    for name, got, want in cases:
        ok = got == want
        out(f"  {'ok  ' if ok else 'FAIL'} {name} (= {got!r}, wanted {want!r})" if not ok
            else f"  ok   {name}")
        failures += 0 if ok else 1
    out(f"selftest: {len(cases)} case(s), {failures} failure(s)")
    return 1 if failures else 0


def main() -> int:
    ap = argparse.ArgumentParser(
        description="run the sidebar reload guard N times per arm and print both counts and both failure sets",
    )
    ap.add_argument("--arm", action="append", default=[], metavar="LABEL=REV_OR_PATH",
                    help="an arm to measure; repeat once per arm (= the first is the base for the two-log reader)")
    ap.add_argument("--trials", type=int, default=10, help="runs per arm (default 10)")
    ap.add_argument("--wait", type=int, default=300, help="per-trial wall budget in seconds (default 300)")
    ap.add_argument("--build-wait", type=int, default=2400,
                    help="per-arm build budget in seconds (default 2400)")
    ap.add_argument("--suite", default=SUITE, help=f"the test filter (default {SUITE})")
    ap.add_argument("--scratch-root", default=os.environ.get("WENSHU_PROBE_SCRATCH", str(REPO / ".scratch" / "probe-worktrees")),
                    help="where the arm checkouts and logs live")
    ap.add_argument("--keep", action="store_true",
                    help="keep the checkouts and logs this run created (they are warm evidence for the next run)")
    ap.add_argument("--selftest", action="store_true",
                    help="run the probe's own classification cases on fixtures and exit (no build, no arm)")
    args = ap.parse_args()

    out = print
    if args.selftest:
        out("probe: sidebar_reload_guard_trials --selftest")
        return selftest(out)

    stamp = dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    root = Path(args.scratch_root).expanduser()
    logdir = root / "logs" / stamp
    logdir.mkdir(parents=True, exist_ok=True)

    rc, tree = git("rev-parse", "HEAD")
    started = time.monotonic()
    first_load = loadavg()

    out("probe: sidebar_reload_guard_trials")
    out(f"tree: {tree} (the checkout the probe code runs from; the arms are checked out by rev)")
    out(f"suite: {args.suite}")
    out(f"trials_per_arm: {args.trials}")
    out(f"per_trial_wait_s: {args.wait}")
    out("build: warmed once per arm before trial 1, so no trial pays a cold build")
    out(f"arms run in: sequence, one trial at a time on this machine")
    out(f"machine: cores={cores()} loadavg1/5/15={first_load[0]:.2f},{first_load[1]:.2f},{first_load[2]:.2f}")
    out(f"disk_free_gb: {shutil.disk_usage(root).free / 1e9:.1f} at {root}")
    out(f"scratch_root: {root}")
    out(f"logs: {logdir}")
    out(f"failure grammar: {DEVTOOL / 'swift_test_compare.py'} (imported, not copied)")

    if args.trials < 1:
        out("no trial was asked for, so nothing was measured")
        return 2

    notes: list[str] = []
    results: list[dict] = []
    owners: list[tuple[Path, bool]] = []
    failed_arm = False

    for spec in args.arm:
        label, ref = parse_arm(spec)
        out("")
        out(f"== arm {label} ({ref}) ==")
        directory, sha, created = checkout_for(label, ref, root, notes)
        for note in notes:
            out(f"  {note}")
        notes.clear()
        if directory is None:
            failed_arm = True
            continue
        owners.append((directory, created))
        out(f"  commit: {sha}")
        out(f"  checkout: {directory}")

        built, build_s = warm_build(directory, args.build_wait)
        out(f"  build: {'ok' if built else 'FAILED'} in {build_s:.1f}s "
            f"(budget {args.build_wait}s)")
        if not built:
            failed_arm = True
            continue

        result = run_arm(label, sha, directory, args.trials, args.wait, args.suite, logdir, out)
        print_arm(result, out)
        results.append(result)

    if len(results) == 2:
        out("")
        out(f"== the two-log reader over {results[0]['label']} against {results[1]['label']} ==")
        out(f"  base: {results[0]['log']}")
        out(f"  tip:  {results[1]['log']}")
        compare_two_logs(results[0], results[1], out)

    if not args.keep:
        for directory, created in owners:
            if created and directory.exists():
                subprocess.run(["git", "-C", str(REPO), "worktree", "remove", "--force", str(directory)],
                               capture_output=True, text=True)
                if directory.exists():
                    shutil.rmtree(directory, ignore_errors=True)
        if logdir.exists():
            shutil.rmtree(logdir, ignore_errors=True)
        git("worktree", "prune")
    else:
        out("")
        out(f"kept: {root} (re-runs of the same arms reuse it warm)")

    end_load = loadavg()
    out("")
    out(f"wall: {time.monotonic() - started:.1f}s")
    out(f"machine at exit: loadavg1/5/15={end_load[0]:.2f},{end_load[1]:.2f},{end_load[2]:.2f}")

    code = 2
    if not failed_arm and results:
        code = 1 if any(r["unreadable"] for r in results) else 0
    for result in results:
        out(f"count: arm {result['label']} {short(result['sha'])} red {result['red']} "
            f"of {len(result['rows'])} trial(s), {len(result['sites'])} site(s) in its set")
    out(f"exit: {code}")
    return code


if __name__ == "__main__":
    sys.exit(main())
