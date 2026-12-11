#!/usr/bin/env python3
"""test_landing_change_identity.py = = = the landing's identity judge, on fixtures.

WHY THIS TEST EXISTS. = The landing REPLAYS the reviewed branch onto main
(= a rebase), = and a rebase REWRITES the reviewed sha away (= the house's
own words: = "a rebase rewrites the cited commit away, = so `review_gate`
can no longer find a review card naming it"). = So the landing asks the
judge whether the replayed tip carries the SAME change, = and the judge is
the landing's OWN reader (= = `Scripts/landing_change_identity.py`).

MEASURED 2026-12-12, = against the real lanes in a throwaway clone: = the
judge read `DIFFERENT` for a replay that carried the lane's change (= = so
the landing refused both lanes, = = = rc 32, = = = THE_REPLAY_CHANGED_THE_CHANGE),
= because it compared TWO WINDOWS (= = the reviewed side against the fork
point and the replayed side against main), = and the two windows cover
different commits. = The judge now compares the lane's own commits ONE FOR
ONE, = and this suite holds that shape up.

THE FIXTURE IS THE HOUSE'S OWN SHAPE, = and that is the whole point of it.
= A fixture that any diff would read the same way proves nothing, = because
the judge it is written for (= = the whole-range comparison) = answers the
same thing on it. = So the registry arm below is built from the house's own
registry file, the house's own merge driver, and the house's own `.gitattributes`
(= = the row's identity is its key, = so a row's PLACE is not part of it), = =
and it is built so the two sides' windows DISAGREE: = the replay puts the
lane's row at the END of the table (= = the driver seeds the order with the
side being rebased onto) = while the reviewed tip has it in the MIDDLE, = =
so the whole-range comparison reads DIFFERENT on it (= = the OLD judge would
REFUSE this faithful replay) = and the commit-by-commit comparison reads SAME
(= = the verdict survives the replay, = = which is the whole point of it).
= Measured on this fixture: = whole-range DIFFERENT, = commit-by-commit SAME.

THE CASES

  1. a replay that carried the lane's change reads `SAME` (= = and the
     fixture it runs on is one the OLD shape refused, = so the arm holds
     the fix up and not just the fixture).
  2. a replay that DROPPED a commit out of the lane's range reads
     `DIFFERENT` (= the house's own counterexample, = which must stay
     armed: = a landing that assumes the verdict survives is the shape of
     a check that cannot fail).
  3. a replay that ALTERED one commit's content reads `DIFFERENT`.
  4. a keyed file's rows read WITHOUT their place (= the row's identity is
     its key), = and every other file's rows read IN ORDER (= there the
     place of a line IS the meaning).
  5. the subject the fixed script's merge writes passes CI's OWN
     `lint-commits` rule, = and that rule is READ OUT OF
     `.github/workflows/ci.yml` (= the rule lives there, = so the suite
     reads it there = = and not a copy of it).

Every case runs on a FIXTURE written to a temporary directory, = so the
cases stay valid when the real lanes move.

Run:  python3 Tools/wenshu-devtool/tests/test_landing_change_identity.py
Exit: 0 = every case passed, = 1 = at least one case failed.
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent.parent
JUDGE = REPO / "Scripts" / "landing_change_identity.py"
LAND_SCRIPT = REPO / "Scripts" / "land_card.sh"
CI_WORKFLOW = REPO / ".github" / "workflows" / "ci.yml"
REGISTRY = "docs/agents/nfi.md"
DRIVER = "Scripts/merge-nfi-registry.py"

PASSED: list[bool] = []


def case(name: str, ok: bool, detail: str = "") -> None:
    print(("  PASS  " if ok else "  FAIL  ") + name + (f"  [{detail}]" if detail else ""))
    PASSED.append(bool(ok))


def git(cwd: Path, *args: str) -> str:
    return subprocess.run(
        ["git", "-C", str(cwd), *args], capture_output=True, text=True, check=True
    ).stdout.strip()


def make_registry_repo(tmp: Path, name: str) -> Path:
    """A repository carrying the house's OWN registry, driver and attributes.

    The registry's rows are merged by KEY (= the house's own driver), = so a
    row's place in the table is not part of the row's identity, = and the
    judge has to read it that way. = The driver's own config lives in
    `.git/config` (= a local setting), = and the driver path is repo-relative
    (= git runs a merge driver from the top of the working tree), = so both
    are set up here the way the house's own registry test sets them up.
    """
    repo = tmp / name
    repo.mkdir(parents=True)
    git(repo, "init", "-q", "-b", "main")
    git(repo, "config", "user.email", "lane@example.invalid")
    git(repo, "config", "user.name", "the lane")
    (repo / "Scripts").mkdir(parents=True)
    (repo / "docs" / "agents").mkdir(parents=True)
    shutil.copy(REPO / REGISTRY, repo / REGISTRY)
    shutil.copy(REPO / ".gitattributes", repo / ".gitattributes")
    shutil.copy(REPO / DRIVER, repo / DRIVER)
    git(repo, "config", "merge.nfi-registry.driver", "python3 Scripts/merge-nfi-registry.py %O %A %B")
    (repo / "tool.py").write_text("x = 1\n", encoding="utf-8")
    git(repo, "add", "-A")
    git(repo, "commit", "-qm", "the base")
    return repo


def table_rows(lines: list[str]) -> list[int]:
    """The lines that carry a table row (= the house's registry's own shape)."""
    return [i for i, line in enumerate(lines) if line.startswith("| `")]


def set_loc(lines: list[str], row: int, count: int) -> list[str]:
    """One row's LOC cell, = the count the row carries."""
    cells = lines[row].split("|")
    cells[3] = f" {count} "
    return ["|".join(cells) if i == row else line for i, line in enumerate(lines)]


def registry_lines(repo: Path) -> list[str]:
    return (repo / REGISTRY).read_text(encoding="utf-8").split("\n")


def write_registry(repo: Path, lines: list[str]) -> None:
    (repo / REGISTRY).write_text("\n".join(lines), encoding="utf-8")


def lane_first_commit(repo: Path) -> None:
    """The lane's FIRST commit: = a new row in the MIDDLE, = and an existing
    row's count changed.

    The row lands in the middle (= = not at the end), = so the replay puts it
    at the END (= = the driver seeds the order with the side being rebased
    onto), = and the two sides' windows then disagree on the row's PLACE
    while agreeing on its content.
    """
    lines = registry_lines(repo)
    rows = table_rows(lines)
    middle = rows[len(rows) // 2]
    counted = rows[-2]
    lines = (
        lines[:middle]
        + ["| `x/laneMid.py` | `x/laneMid.py` | 42 | the lane's mid row |"]
        + lines[middle:]
    )
    lines = set_loc(lines, counted + 1, 999)
    write_registry(repo, lines)


def lane_second_commit(repo: Path) -> None:
    """The lane's SECOND commit: = another row's count changed.

    It has to carry a change of its OWN, = because a commit that changes
    nothing (= = the same edit twice) = is dropped by the replay (= = git
    prints "patch contents already upstream"), = and then the range is
    shorter for a reason that has nothing to do with the arm.
    """
    lines = registry_lines(repo)
    rows = table_rows(lines)
    lines = set_loc(lines, rows[-3], 777)
    write_registry(repo, lines)


def main_edits_registry(repo: Path) -> None:
    """Main's own edit of the registry: = another row's count changed, = and a
    row of its own at the END.

    Main has to touch the registry too, = because the driver only runs when
    BOTH sides carry the file (= = git takes one side's blob wholesale when
    one side never touched it), = and the driver is what moves the row.
    """
    lines = registry_lines(repo)
    rows = table_rows(lines)
    lines = set_loc(lines, rows[-4], 888)
    rows = table_rows(lines)
    lines = lines[: rows[-1] + 1] + [
        "| `x/mainEnd.py` | `x/mainEnd.py` | 77 | main's own row |"
    ] + lines[rows[-1] + 1 :]
    write_registry(repo, lines)


def judge(repo: Path, reviewed: str, replayed: str, main: str) -> str:
    out = subprocess.run(
        [
            sys.executable,
            str(JUDGE),
            reviewed,
            replayed,
            main,
            str(repo),
        ],
        capture_output=True,
        text=True,
    )
    return out.stdout.strip() or "NO-ANSWER"


def ci_subject_script() -> str:
    """The `lint-commits` job's OWN shell, read out of the workflow file."""
    text = CI_WORKFLOW.read_text(encoding="utf-8")
    start = text.index("  lint-commits:")
    block = text[start:]
    run_at = block.index("run: |")
    body_at = block.index("\n", run_at) + 1
    lines = []
    for line in block[body_at:].splitlines():
        if line.strip() and not line.startswith("          "):
            break
        lines.append(line[10:] if line.startswith("          ") else line)
    script = "\n".join(lines)
    if "git log --format=%s -10" not in script:
        raise AssertionError("the lint-commits job's shell was not found in the workflow")
    return script


def ci_accepts(subject: str, script: str, tmp: Path) -> bool:
    """Run CI's OWN rule over one subject, in a repository that carries it."""
    repo = tmp / ("ci-" + re.sub(r"[^A-Za-z0-9]+", "-", subject)[:40])
    repo.mkdir(parents=True)
    git(repo, "init", "-q", "-b", "main")
    git(repo, "config", "user.email", "lane@example.invalid")
    git(repo, "config", "user.name", "the lane")
    (repo / "f.txt").write_text("x\n", encoding="utf-8")
    git(repo, "add", "-A")
    git(repo, "commit", "-qm", subject)
    path = tmp / "lint.sh"
    path.write_text(script, encoding="utf-8")
    # = = = = = = ⇒ ⇒ ⇒ GITHUB RUNS A `run:` STEP WITH THIS EXACT SHELL, = = =
    # = = = = = = = = = = so the rule is measured the way CI measures it: = = =
    # = = = = = = = = = = `-e` stops at the first failure and `pipefail` gives
    # = = = = = = = = = = the PIPELINE the failure's exit code. = = = = = = = =
    out = subprocess.run(
        ["bash", "--noprofile", "--norc", "-eo", "pipefail", str(path)],
        capture_output=True,
        text=True,
        cwd=str(repo),
    )
    return out.returncode == 0


def merge_subject_template() -> str:
    """The subject the fixed script's shape-A merge writes, read out of it."""
    text = LAND_SCRIPT.read_text(encoding="utf-8")
    found = re.findall(r'merge --no-ff "\$reviewed" -m "([^"]+)"', text)
    if len(found) != 1:
        raise AssertionError(f"expected one shape-A merge subject, found {len(found)}")
    return found[0]


def main() -> int:
    tmp = Path(tempfile.mkdtemp(prefix="landing-identity-"))
    try:
        # = = = = = = ⇒ ⇒ ⇒ CASE 1: = = = = = = = = = = a replay that carried
        # = = = = = = = = = = the lane's change reads SAME. = = = = = = = = = =
        # = = = = = = = = = = The fixture is the house's own registry (= = its
        # = = = = = = = = = rows merge by key), = = and the lane's row lands in
        # = = = = = = = = = = the MIDDLE while the replay puts it at the END, = =
        # = = = = = = = = = = so the windows disagree on the row's place. = = =
        lane = make_registry_repo(tmp, "lane")
        git(lane, "checkout", "-q", "-b", "wt/lane")
        lane_first_commit(lane)
        (lane / "tool.py").write_text("x = 1\ny = 2\n", encoding="utf-8")
        git(lane, "add", "-A")
        git(lane, "commit", "-qm", "the lane's commit")
        reviewed = git(lane, "rev-parse", "HEAD")
        git(lane, "checkout", "-q", "main")
        main_edits_registry(lane)
        git(lane, "add", "-A")
        git(lane, "commit", "-qm", "main moves on")
        git(lane, "checkout", "-q", "wt/lane")
        git(lane, "rebase", "main")
        replayed = git(lane, "rev-parse", "HEAD")
        verdict = judge(lane, reviewed, replayed, "main")
        case(
            "a replay that carried the lane's change reads SAME",
            verdict == "SAME",
            verdict,
        )

        # = = = = = = ⇒ ⇒ ⇒ CASE 2: = = = = = = = = = = a replay that DROPPED a
        # = = = = = = = = = = commit out of the lane's range reads DIFFERENT. = =
        # = = = = = = = = = = The house's own counterexample, = = = = = = = = =
        # = = = = = = = = = = and the arm that keeps it armed. = = = = = = = = =
        dropped = make_registry_repo(tmp, "dropped")
        git(dropped, "checkout", "-q", "-b", "wt/lane")
        lane_first_commit(dropped)
        git(dropped, "add", "-A")
        git(dropped, "commit", "-qm", "the lane's first commit")
        lane_second_commit(dropped)
        git(dropped, "add", "-A")
        git(dropped, "commit", "-qm", "the lane's second commit")
        reviewed_dropped = git(dropped, "rev-parse", "HEAD")
        git(dropped, "checkout", "-q", "main")
        main_edits_registry(dropped)
        git(dropped, "add", "-A")
        git(dropped, "commit", "-qm", "main moves on")
        git(dropped, "checkout", "-q", "wt/lane")
        git(dropped, "rebase", "main")
        # = = = = = = = = = = A replay that drops the lane's FIRST commit: = =
        # = = = = = = = = = = the range is one commit shorter, = = = = = = = =
        # = = = = = = = = = = and the change the verdict governs is not there.
        git(dropped, "reset", "-q", "--hard", "HEAD~1")
        replayed_dropped = git(dropped, "rev-parse", "HEAD")
        verdict = judge(dropped, reviewed_dropped, replayed_dropped, "main")
        case(
            "a replay that dropped a commit out of the range reads DIFFERENT",
            verdict == "DIFFERENT",
            verdict,
        )

        # = = = = = = ⇒ ⇒ ⇒ CASE 3: = = = = = = = = = = a replay that ALTERED one
        # = = = = = = = = = = commit's content reads DIFFERENT. = = = = = = = = =
        altered = make_registry_repo(tmp, "altered")
        git(altered, "checkout", "-q", "-b", "wt/lane")
        lane_first_commit(altered)
        (altered / "tool.py").write_text("x = 1\ny = 2\n", encoding="utf-8")
        git(altered, "add", "-A")
        git(altered, "commit", "-qm", "the lane's commit")
        reviewed_altered = git(altered, "rev-parse", "HEAD")
        git(altered, "checkout", "-q", "main")
        main_edits_registry(altered)
        git(altered, "add", "-A")
        git(altered, "commit", "-qm", "main moves on")
        git(altered, "checkout", "-q", "wt/lane")
        git(altered, "rebase", "main")
        (altered / "tool.py").write_text("x = 1\ny = 3\n", encoding="utf-8")
        git(altered, "commit", "-qam", "the lane's commit")
        replayed_altered = git(altered, "rev-parse", "HEAD")
        verdict = judge(altered, reviewed_altered, replayed_altered, "main")
        case(
            "a replay that altered one commit's content reads DIFFERENT",
            verdict == "DIFFERENT",
            verdict,
        )

        # = = = = = = ⇒ ⇒ ⇒ CASE 4: = = = = = = = = = = the SAME two commits,
        # = = = = = = = = = = differing in ONE thing (= = = the file's merge
        # = = = = = = = = = = attribute), = = = = = = = = = = read two ways. = =
        # = = = = = = = = = = The keyed file's rows read WITHOUT their place
        # = = = = = = = = = = (= the row's identity is its key), = = = = = = = =
        # = = = = = = = = = = and every other file's rows read IN ORDER (= there
        # = = = = = = = = = = the place of a line IS the meaning). = = = = = = = =
        def two_rows(repo: Path, first: str, second: str) -> tuple[str, str]:
            git(repo, "checkout", "-q", "-b", "wt/lane")
            (repo / "rows.txt").write_text(f"{first}\n{second}\n", encoding="utf-8")
            git(repo, "add", "-A")
            git(repo, "commit", "-qm", "the rows, one order")
            one = git(repo, "rev-parse", "HEAD")
            git(repo, "reset", "-q", "--hard", "main")
            (repo / "rows.txt").write_text(f"{second}\n{first}\n", encoding="utf-8")
            git(repo, "add", "-A")
            git(repo, "commit", "-qm", "the rows, the other order")
            two = git(repo, "rev-parse", "HEAD")
            return one, two

        keyed = make_registry_repo(tmp, "keyed")
        (keyed / ".gitattributes").write_text(
            (keyed / ".gitattributes").read_text(encoding="utf-8") + "rows.txt merge=nfi-registry\n",
            encoding="utf-8",
        )
        git(keyed, "add", "-A")
        git(keyed, "commit", "-qm", "the keyed rows file")
        keyed_one, keyed_two = two_rows(keyed, "row a", "row b")
        verdict = judge(keyed, keyed_one, keyed_two, "main")
        case(
            "a keyed file's rows read without their place",
            verdict == "SAME",
            verdict,
        )
        plain = make_registry_repo(tmp, "plain")
        plain_one, plain_two = two_rows(plain, "row a", "row b")
        verdict = judge(plain, plain_one, plain_two, "main")
        case(
            "every other file's rows read in order",
            verdict == "DIFFERENT",
            verdict,
        )
        # = = = = = = ⇒ ⇒ ⇒ CASE 5: = = = = = = = = = = the subject the fixed
        # = = = = = = = = = = script's merge writes passes CI's OWN rule, = = =
        # = = = = = = = = = = and that rule is read out of the workflow file. = =
        script = ci_subject_script()
        template = merge_subject_template()
        subject = template.replace("$branch", "wt/landing-shape-a-2026-12-09")
        merge_repo = tmp / "merge"
        merge_repo.mkdir()
        git(merge_repo, "init", "-q", "-b", "main")
        git(merge_repo, "config", "user.email", "lane@example.invalid")
        git(merge_repo, "config", "user.name", "the lane")
        (merge_repo / "f.txt").write_text("x\n", encoding="utf-8")
        git(merge_repo, "add", "-A")
        git(merge_repo, "commit", "-qm", "the base")
        git(merge_repo, "checkout", "-q", "-b", "wt/lane")
        (merge_repo / "g.txt").write_text("y\n", encoding="utf-8")
        git(merge_repo, "add", "-A")
        git(merge_repo, "commit", "-qm", "the lane's work")
        git(merge_repo, "checkout", "-q", "main")
        git(merge_repo, "merge", "--no-ff", "-m", subject, "wt/lane")
        written = git(merge_repo, "log", "-1", "--format=%s")
        case(
            "the merge writes the subject the script's own merge writes",
            written == subject,
            written,
        )
        case(
            "CI's own lint-commits rule accepts that subject",
            ci_accepts(written, script, tmp),
            written,
        )
        case(
            "CI's own lint-commits rule refuses the subject the old merge wrote",
            not ci_accepts("merge wt/landing-shape-a-2026-12-09 into main", script, tmp),
            "merge wt/landing-shape-a-2026-12-09 into main",
        )
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    passed = PASSED.count(True)
    print(f"test_landing_change_identity: {passed}/{len(PASSED)} cases passed")
    return 0 if passed == len(PASSED) else 1


if __name__ == "__main__":
    sys.exit(main())
