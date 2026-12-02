#!/bin/bash
#  tab_picker_glass_plate.sh · Wenshu
#
#  The runner of the tab switcher's glass-plate probe: = it compiles the
#  probe's harness (= tab_picker_glass_plate.swift) together with the
#  app's own component (= tab_picker_glass_plate_component.swift) and
#  runs the result.
#
#  WHY A RUNNER AND NOT `swift <file>`: = the harness hosts the app's
#  own switcher (= a `View` from the app's target), = which an
#  executable cannot import: = ⇒ the two are compiled as ONE unit. = ⇒
#  AND the component's bytes come from the file beside this one, = which
#  carries the tree's own component: = ⇒ the numbers describe the tree's
#  component, = and the harness refuses to report a number when the tree's
#  own file differs from that copy.
#
#  Usage:
#    Tools/wenshu-devtool/probes/tab_picker_glass_plate.sh
#    Tools/wenshu-devtool/probes/tab_picker_glass_plate.sh --selftest
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$HERE/../../.." && pwd)"
COMPONENT="$HERE/tab_picker_glass_plate_component.swift"
HARNESS="$HERE/tab_picker_glass_plate.swift"

SCRATCH="${TMPDIR:-/tmp}"
WORK="$(mktemp -d "${SCRATCH%/}/wenshu-tab-picker-glass-plate.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

# The component first (= so its symbols are in scope for the harness),
# = and the harness's measuring half second (= the part that reads the
# = pixels; = the part that compiles itself is left out, = or the
# = compiled binary would compile itself again).
python3 - "$HARNESS" "$COMPONENT" "$WORK/probe.swift" <<'PYTHON'
import sys
harness_path, component_path, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
harness = open(harness_path, encoding="utf-8").read()
marker = "// WENSHU-MEASURING-HALF-BEGIN"
index = harness.rindex(marker)
component = open(component_path, encoding="utf-8").read()
open(out_path, "w", encoding="utf-8").write(component + "\n\n" + harness[index:])
PYTHON

/usr/bin/swiftc -O -o "$WORK/probe" "$WORK/probe.swift"
# The repo root travels WITH the run: = the compiled binary's own path is
# the scratch copy's (= and the reading needs the tree's paths).
exec "$WORK/probe" --repo-root "$REPO_ROOT" --component-copy "$COMPONENT" "$@"
