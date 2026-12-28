# Probe index

One row per probe in `Tools/wenshu-devtool/probes/`. A probe measures one
visual subject, prints its numbers to standard output, and writes no file.

The commit column is what makes a number reusable. A number measured
against one commit does not describe a later commit, so every row says
which commit the measurement was taken against. A row with no measurement
behind it is worse than no row at all.

The commit named is the tree the probe ran against, and it is the commit
whose app source the numbers describe. The probe prints that tree's HEAD
at run time, so a re-run on a later commit prints that later commit; the
numbers are unchanged as long as the app source is unchanged, and this
card's commit does not touch the app source.

| Probe | Subject measured | Numbers printed | Commit measured against |
| --- | --- | --- | --- |
| `chat_bubble_metrics.swift` | The user's own chat bubble (the outgoing message surface in the chat column), painted width and corner radius read from rendered pixels at a stated host width. | `painted_width_pt`, `painted_height_pt`, `corner_radius_pt`, `shape_rule_radius_pt`, `subject_ink_width_pt`, `host_width_pt`, `calibration_radius_pt`, `calibration_measured_pt` | `3ee82bf48b18` |
| `column_chrome_band.py` | The column-top chrome band of two neighbouring columns of the running app (= the materials column's search band and the editor column's format-toolbar band), read from a 2x capture: the content ink band, the MATERIAL surface the band paints, and the closing hairline. RETIRED AS A BAND-PAIRING MEASUREMENT (2026-11-04: the editor column's format-toolbar band is gone with the format commands' move to the inspector column's format page, = so the pair this probe measured no longer exists, = and a probe that measured one column's band against a band the tree no longer draws would report a number for a subject that is not there). | `content_centre_delta_pt`, `band_surface_top_delta_pt`, `band_surface_bottom_delta_pt`, plus each column's content centre and band surface top/bottom | `ab0de05659` |
| `editor_chat_arrangement.py` | The editor and chat zone's arrangement (= which pane is where), read from the running app's accessibility tree as native coordinates: the chat's composer and the editor's body (= the editor column's leading edge). It names the arrangement from those coordinates and checks the production fragments it reproduces before it reports a number. The app has ONE arrangement (= the editor above the chat), so the probe's gate asks whether the panes are where the app puts them. | `composer_x`, `composer_y`, `editor_body_x`, `editor_body_y`, `arrangement`, plus `agreement` | `25e61e17e4ce` |
| `toolbar_preference_change.py` | The main window's toolbar after the app's preferences changed: the app's own Settings scene is driven through the accessibility tree, its group rows are switched N times (= N app-preference changes), and the process is watched for the abort AppKit raises when a window asks for more "Update Constraints in Window" passes than it has views. | `switches_landed`, `survived`, `pane_after`, `unresolvable_symbol_faults`, `max_update_constraints_count`, `layout_loop_warnings`, `new_crash_reports`, `other_crash_reports`, plus `bundle`, `bundle_id`, `executable`, `pid`, `instance_owned` and `source_commit` | `37e941c604` |
| `toolbar_preference_change.swift` | RETIRED AS A GUI DRIVER (2026-10-29: the AX press takes the operator's mouse and foreground; the GUI drive goes through the CUA tool). The accessibility driver the toolbar probe runs: it opens the app's own Settings scene, selects its group rows through the accessibility tree, and verifies every switch against the persisted group key, so a driver that silently did nothing cannot report a pass. It drives the PID it is given and never re-derives one from a path, because every build of the app ships the same bundle id and a path does not name an instance. It checks that the running instance claims the bundle id it was given, because the preferences it reads live in the domain of that id. | `group_rows`, `strategy`, `switches_landed`, plus the group and pane of each round | `37e941c604` |
| `render_path_contention_robust.swift` | The render path's measured costs, re-measured with a contention-ROBUST harness: the editor's per-keystroke character walk (= = A1 and A2 = = the same walk done twice), the sidebar's per-reload folder doc count (= = D1), and the reference-library row id (= = D2 = = the Hasher plus sixteen `String(format:)` calls). The harness reports the MINIMUM over many reps (= = the load-independent floor), because a mean is exactly the statistic that background CPU load inflates. = = READ-ONLY: it reads the user's library and writes no file. | `a1_walk_us`, `a1_a2_pair_us`, `d1_one_call_us`, `d1_whole_reload_us`, `d2_one_id_us`, `d2_formatting_only_us`, `d2_hasher_only_us`, `d2_twelve_tag_set_us`, plus `distinct_tags` | `lost:292f49670903` |
| `render_path_reload_total.swift` | The whole sidebar reload measured as ONE call (= = the ten folder doc counts of D1 and the cover reconciler's shelves walk of D3 in a single bench), = = which is the figure the sweep's path-class table quotes for the reload class. It is the same production shapes as `render_path_contention_robust.swift`, = = plus one bench that runs both walks together. = = READ-ONLY: it reads the user's library and writes no file. | `d4_one_whole_reload_us`, plus `d1_one_call_us`, `d1_whole_reload_us` and `d3_full_shelves_walk_us` for the two components it composes | `lost:292f49670903` |
| `segmented_control_material.swift` | The native segmented control's own material: = whether its cells paint an opaque fill of their own, = or let the host layer behind them read through. = Rendered offscreen at 2x, = and read from three named regions (= the cell's own area, = the host layer beside it, = and the same area under an opaque fill). | `drawn_band_pt`, `cell_area_pt`, `cell_area_rgb`, `cell_area_colours`, `backdrop_rgb`, `backdrop_colours`, `opaque_area_rgb`, `opaque_area_colours`, = one set per appearance, = with the parameters that decide them printed alongside | `5b941c68f` |
| `segmented_control_selected_fill.swift` | What fills the SELECTED segment of a segmented control in a KEY window: = the SYSTEM ACCENT (= the theme colour) or a material. = The sibling probe above measures an UNSELECTED cell in a window that is never the key window, = = = which cannot answer this question, = = = and the two questions have different answers. = The control carries the app's production parameters (= role .valueSelection, = size .small, = style .roundRect, = border shape .capsule, = segment distribution .fillEqually), = and the same area is read in a key window and in a non-key window (= the only variable changed), = beside an unselected segment of the same key window, = and with the accent painted over it. = The claim is scoped to THAT control and THAT state: = a differently configured control, = or the same control in a different macOS appearance, = is not covered by these numbers. | `panel_is_key`, `probe_took_foreground`, `key_window_selected_strip_rgb`, `key_window_selected_strip_colours`, `key_window_contrast_strip_rgb`, `distance_to_system_accent`, `distance_to_host_layer`, `fill_is_accent_dominant`, `teeth_accent_overlay_rgb`, `non_key_window_is_key`, `non_key_window_selected_strip_rgb`, = one set per appearance and cell shape, = with the parameters that decide them printed alongside | `fb8eeea67` |
| `inspector_card_load_cost.swift` | The trailing inspector column's three card pages (= the status page, the todo page and the board), measured on the user's own library (= /Users/anbaiqiang/Documents/anbaiqiang.ws): the board's markdown parse over the real task-body corpus, the board's card bodies built per body pass (= the eager card column against the lazy one, = over the real per-status groups), and the status page's card rebuilds per clock tick (= the page-level clock against the label-scoped one). The corpus is read from the live SwiftData store with the sqlite3 CLI in -readonly mode, = and every body is decoded with an EXPLICIT utf-8 decode. It CHECKS THE PRODUCTION FRAGMENTS IT REPRODUCES against the live source before it reports a number (= the house rule: = a number that cannot be tied to the source is worse than no number), = = so a tree that has moved any of the eight fragments reports NO NUMBER and exits 2. READ-ONLY: it writes no file. | `parse_corpus_us`, `parses_per_body_pass`, `card_bodies_per_body_pass_eager`, `card_bodies_per_body_pass_lazy`, `status_card_rebuilds_per_tick_page_clock`, `status_card_rebuilds_per_tick_label_clock`, plus `tasks`, `bodies_with_text` and `groups` | `9776b4dc7c6c37156b6432d489ccfebc79d2f179` |
| `card_surfaces_load_cost.swift` | The materials column's and the inspector's per-body-pass load, measured on the user's own library (= /Users/anbaiqiang/Documents/anbaiqiang.ws): = = the whole-library walk (= = the full-body door against the head-only door), = = the board's card construction (= = an eager column against a lazy one, = = over the real per-status groups), = = and the board's markdown parse count per body pass. It CHECKS THE PRODUCTION FRAGMENTS IT MEASURES against the live source before it reports a number (= the house rule: = a number that cannot be tied to the source is worse than no number), = = so a tree that has moved any of the four fragments reports NO NUMBER and exits 2. READ-ONLY: it reads the library and the app's own task store (= the .ws's WenshuStore.store) and prints numbers. | `parse_full_body_walk_us`, `parse_head_only_walk_us`, `card_bodies_per_body_pass_eager`, `card_bodies_per_body_pass_lazy`, `markdown_parses_per_body_pass`, plus `book_md_files`, `reference_md_files`, `book_md_bytes` and `groups` | `757cc688b509974a49464444159d43c580fea4a8` |
| `preview_scope_disk_reads.swift` | The editor zone's preview's SHELF scope and REFERENCE scope per-body-pass disk reads, measured on the user's own library (= /Users/anbaiqiang/Documents/anbaiqiang.ws): = = the shelf scope's union of every book's every folder (= = 20 files, = = 58 KB, = = re-read inside the ViewBuilder), = = the reference scope's read (= = every layer's OWN index (= = `entities/entities.json` + `raw/raw.json`) PLUS the bodies each layer's directory holds (= = the membership's own walk), = = re-read inside the ViewBuilder), = = and the chrome footer count's SECOND walk of the same scope (= = beside the grid that draws it). It CHECKS THE PRODUCTION FRAGMENTS IT MEASURES against the live source before it reports a number (= the house rule: = a number that cannot be tied to the source is worse than no number), = = so a tree that has moved any of the six fragments reports NO NUMBER and exits 2. | the shelf scope's disk reads per body pass (20 files, = = 58 KB), = = the reference scope's (8 files, = = 52134 bytes), = = the chrome count's second walk, = = and each scope's cost (min / median / p95) | `66ea6781b8` |
| `segmented_control_segment_frames.swift` | The native segmented control's per-segment geometry and its per-segment DRAWING HOOKS, = = = so a per-tab close mark can be drawn where the tab really is. = = = It reports how many times the cell's per-segment interior hook fired, = = = the frames AppKit gave it (= = = the equal division of the control's bounds), = = = whether the control is layer-backed, = = = and whether a MARKER drawn inside that hook REACHES the pixels (= = = the question the hook has to answer before anything is drawn in it). = = The control carries the app's production parameters (= role .valueSelection, = size .small, = style .roundRect, = segment distribution .fillEqually). | `draw_segment_calls`, `control_draw_calls`, `control_is_layer_backed`, `control_bounds`, `segment_frame_<n>`, `marker_pixels`, `marker_reaches_the_pixels`, = with the parameters that decide them printed alongside | `415cda906` |
| `board_gate_traffic.py` | The board's gate traffic: = = = the gate invocations the review lane's cards make (= = = the cards' own gate lines, = = = plus the house-instrument lines they name), = = = what the battery makes instead, = = = how many measurements the change costs (= = = a card/command pair the battery covers for a measurement it does not make), = = = and the captured commands whose flag carries no value (= = = they exit 2) or whose arguments carry the card's prose. It reads the board READ-ONLY and names its window from its OWN tree (= = = the merge base with the remote's main, = = = never from the current directory), = = = and it says NOTHING (= = = exit 2) when it cannot name that window or when the battery does not import. | `window`, `review_cards`, `gate_lines`, `house_instrument_lines`, `house_instrument_lines_covered`, `house_instrument_lines_still_run`, `overlap`, `separate_before`, `own_kept`, `house_still_run`, `separate_after`, `saved`, `saved_percent`, `cards_naming_a_house_instrument`, `measurements_lost`, `measurements_lost_shape_blind`, `measurements_lost_before_the_fix`, `truncated_commands`, `prose_commands`, `truncated_commands_execution_view`, `prose_commands_execution_view` | `96b401846f` |
| `lane_gate_traffic.py` | The review lane's own traffic and cost, measured: = = = the gate-bearing tool calls the lane made (= = = the calls that named one of the house's own instrument programs), = = = how many of those repeated an EARLIER call of the SAME session (= = = the same measurement, paid for twice), = = = the sessions that ran the battery and then ALSO ran one of the battery's own instruments by hand, = = = the per-session call distribution (= = = the tail is the price), = = = and the lane's runs that ended in `rate_limited` (= = = no verdict). It reads the review profile's own session database and the board READ-ONLY, and it prints its own `measured_at` (= = = the lane keeps working, = = = so a re-run takes a LATER reading, = = = not a different measurement). | `measured_at`, `review_sessions`, `tool_calls`, `tool_calls_median`, `tool_calls_p90`, `tool_calls_max`, `terminal_share_percent`, `gate_bearing_calls`, `exact_duplicate_gate_calls`, `sessions_running_the_battery`, `sessions_also_running_an_instrument_by_hand`, `hand_run_invocations`, `delegate_task_calls`, `code_review_loads`, `codebase_design_loads`, `lane_runs`, `lane_rate_limited_runs`, `lane_rate_limited_share_percent`, `deliverables_over_the_round_cap`, `worst_deliverable_rounds` | `6f751345ba` |
| `symlink_walk.swift` | What `FileManager.enumerator` reports for a tree holding a plain file, two real directories, `real/a.txt`, and `linkdir -> real/`, on exactly the three resource keys the import walk reads (= `isRegularFileKey`, `isSymbolicLinkKey`, `isDirectoryKey`), and whether it descends through a symlinked directory. The probe builds its own tree in the temporary directory and deletes it; it reads no app state and writes no repo file. It asserts both readings, so an engine change that moves either stops the run. | `entries_total`, `plain_file_is_regular`, `symlink_to_regular_file_is_regular`, `symlinked_directory_is_directory`, `symlinked_directory_is_symlink`, `walk_descends_into_symlinked_directory`, plus the per-entry table | 29b5a8371f |

| `comment_marker_runaway.py` | The house's comment-scaffold runaway, measured against the live tree: = = a run of 4+ arrows, = = a run of 4+ dashes, = = a marker on EVERY line of a paragraph, = = and a line over 100 columns. = = The comment-lineage gate charges CJK, = = ticket lineage and uncited dates, = = and it has no marker or width check, = = so a branch can be green there and still carry the runaway. = = The `--proof` mode is the other half: = = it compares the non-comment lines of two trees, = = so a comment-only pass can prove the code did not move. READ-ONLY: = = it writes no file. | `runaways`, `comment_rows`, `code_moved` | `d34741da44` |
| `seed_sample_rows.py` | How many board rows the dev seed wrote into a library store, = = counted from the sample's own identity (= the title AND body pair) read out of `Sources/WenshuApp/App/PlanSeed.swift` at run time, = = never copied into this probe (= a copied literal reports a number for rows the app no longer writes). = = It also counts the rows that carry no body, = = because those are the rows the pair predicate must never take (= a user's own task that borrows a sample's title). = = READ-ONLY by construction: = = it opens the store in `mode=ro`, = = there is no write mode, = = and removal belongs to the seed path that replaces its own rows. = = Exits 2 when it took no number, = = so a run that read nothing cannot be read as a clean store. | `sample pairs read from the seed`, `rows total`, `rows carrying a sample's title AND body`, `rows with no body (never eligible)`, `rows that are not the seed's`, = = each printed with the run's `tree` commit prefix | `0f9c784db6` |
| `chat_scroll_leaf_attribution.py` | Where a scroll run's CPU actually went, attributed to the BINARY that owns each sample's LEAF frame (= not summed over the stack, which charges a parent for its child and makes a share a function of stack depth). | `rows in the table`, `Main Thread rows`, one count and share per owner, the same buckets by leaf symbol, the app binary's leaf share against its anywhere share, and the top 15 leaf names | `ba2415ab86` |
| `chat_scroll_render_cost.py` | What one render cost the app, and how many renders cost more than one frame: the export writes a repeated duration ONCE and points at it with `ref=` thereafter, so a reader that takes only a cell's inline text counts a minority of the table, and the minority is the unusual values. | `rows in the table`, the rows it could NOT read, `median`, `p90`, `over one frame` as a count and a share, the SAME export read inline-only against it, and renders per second | `ba2415ab86` |
| `sidebar_reload_guard_trials.py` | The sidebar reload guard (`SidebarTreeReloadTests`), run as a trial SET per arm (= N independent `swift test --filter` processes against a warmed build, one arm at a time) so an intermittent red is reported as a rate and a failure SET and not as a single run's verdict. | `trials_per_arm`, `per_trial_wait_s`, `machine`, `disk_free_gb`; per trial the exit code, the status, the seconds, `loadavg1` and `tests`; per arm `red count: k of n trial(s)` with its `failure site set`, `failure issue-line set`, `failure message set`, `reads readings seen (from N to M)` and `failure shape set, digits collapsed`; the `swift_test_compare.py` verdict over the two arms and its `exit code`; then one `count: arm <label> <sha> red n of m trial(s), k site(s) in its set` line per arm, `wall` and `exit` | `fe8eb2fad5` |
| `pipe_race_probe.py` | The registry guard's row test (`registry_rows_kept` in `Scripts/land_card.sh`) over a real pair of shas: the PIPE form's membership test (= printf feeding grep -qxF) and the HERESTRING form's (= grep -qxF reading a herestring), each run in the guard's own shape (= one shell, one pipeline per key, inside the loop), so the reading is the STATUS the guard reads and not the guard's verdict. | per-key pipeline status counts (`0` and `141`), the trials that refused and the trials that did not, the pipe's capacity measured on this host, the match-position sweep (= the same list with the match moved), and the writer-pattern isolation (= one big write vs many small writes vs herestring at ONE size); the per-key STATUS SET is the reading and the refusal COUNT is not (= it moves with the machine's load), and the probe exits 2 when it read no keys | `d9d8414e0f96f3e673b9089d2543615fa0ef60c5` |
| `tab_picker_glass_plate.sh` | What the app's own tab switcher DRAWS: = the picked cell's glass plate, = read from the pixels the window server composites (= not from an offscreen draw, = which paints no material and no glass). = The strip is hosted in a real on-screen window over a saturated green surface, = and the picked cell is read against an unpicked cell: = a system's own glass plate LIFTS the surface behind it (= the picked cell reads lighter) = and ROUNDS its corners (= the picked cell's corner reads like the surface, = while a flat rectangle's corner reads like its own fill). = ⇒ The two numbers say what the user sees: = a glass capsule, = or a flat block. = The picked cell's TITLE is measured too (= the ink pixels that differ from that cell's fill). = ⇒ A LAYER CENSUS CANNOT ANSWER THIS: = the plate's `CABackdropLayer` STAYS IN THE TREE even when the strip stops drawing the glass (MEASURED 2026-12-02: = a control that wrote its titles from inside `draw(_:)` kept its `CABackdropLayer`, = and the strip drew as a flat rectangle). = ⇒ The probe carries a copy of the app's own component and REFUSES to report a number when the tree's component differs from that copy (= the house rule: = a number that cannot be tied to the source is worse than no number). | `plate_rgb`, `neighbour_rgb`, `corner_rgb`, `surface_rgb`, `plate_delta`, `corner_delta`, `title_ink_px`, `capture_is_the_strip_window`, = one set per reading (= at launch, = and after the pick moves) | `b37227c5e7` |

## Recorded measurement

The runs below are the proof that the rows above carry real numbers. They
are the probes' own output.

### `segmented_control_material.swift`

Taken against commit `5b941c68f`, = with the control alone over the
saturated host layer.

```
probe: segmented_control_material
source_commit: 5b941c68f
host_size_pt: 260 x 40
control_frame_pt: (10, 6, 240, 28)
control_size: small
control_role: valueSelection
control_style: roundRect
selected_segment: 1
measured_segment: 0
host_layer_colour: calibrated (0.0, 0.55, 0.25)
opaque_control_colour: calibrated white (0.5)
appearance: darkAqua
drawn_band_pt: (10, 30)
cell_area_pt: (38, 14, 24, 12)
cell_area_rgb: (96, 184, 142)
cell_area_colours: 141
backdrop_rgb: (0, 143, 76)
backdrop_colours: 1
opaque_area_rgb: (135, 135, 135)
opaque_area_colours: 1
appearance: aqua
drawn_band_pt: (10, 30)
cell_area_pt: (38, 14, 24, 12)
cell_area_rgb: (0, 95, 50)
cell_area_colours: 116
backdrop_rgb: (0, 143, 76)
backdrop_colours: 1
opaque_area_rgb: (135, 135, 135)
opaque_area_colours: 1
```

Four readings in that run are worth reading together:

- The backdrop reads `(0,143,76)`, = not the nominal `(0,140,64)`. = The
  nominal colour is what the app asks for, = and the rendered one is what
  the layer's colour space produces.
- The measured cell reads GREEN-DOMINANT in both appearances
  (`(96,184,142)` with 141 colours, = and `(0,95,50)` with 116), = = =
  so the host layer's colour comes THROUGH the cell.
- The SAME area under an opaque fill reads `(135,135,135)` with 1 colour
  = = = neutral grey, = = = not green. = ⇒ So the reading distinguishes
  a translucent cell from an opaque one: = = = the cell paints no
  opaque fill of its own. = ⇒ This is the probe's own proof that its
  number has teeth.
- The bitmap that `cacheDisplay(in:to:)` writes is TOP-DOWN, = while an
  NSView's coordinates are BOTTOM-UP. = ⇒ The probe MAPS the view's
  rect onto the bitmap's rows (= `(hostHeight - (y + height)) * scale`),
  = prints the drawn band and the measured area, = and places the
  measured area INSIDE the band. = ⇒ A reader can check the reading
  without trusting the mapping.

The probe measures the control ALONE on purpose: = a material container
(= an `NSVisualEffectView` behind the control, = or an `NSGlassEffectView`
around it) changes the reading by a factor of three, = and in the dark
appearance it changes the qualitative reading too. = So a container's
number would answer a different question.

### `segmented_control_selected_fill.swift`

Taken against commit `fb8eeea67`, = with the control alone over the
saturated host layer, = in a window that IS the key window.

```
probe: segmented_control_selected_fill
source_commit: fb8eeea67
host_size_pt: 260 x 40
control_frame_pt: (10, 6, 240, 28)
control_size: small
control_role: valueSelection
control_style: roundRect
border_shape: capsule
segment_distribution: fillEqually
selected_segment: 1
contrast_segment: 2
segment_count: 3
labels: Tag1 / Tag2 / Tag3
host_layer_colour: calibrated (0.0, 0.55, 0.25)
system_accent_rgb: (0, 122, 255)
host_layer_rgb: (0, 154, 80)
selected_strip_pt: (94, 10, 8, 20)
contrast_strip_pt: (174, 10, 8, 20)
offscreen_origin_pt: (-20000, -20000)

appearance: darkAqua
cell_shape: stock
panel_is_key: true
frontmost_before: com.wenshu.app
frontmost_after: com.wenshu.app
probe_took_foreground: false
key_window_selected_strip_rgb: (6, 118, 242)
key_window_selected_strip_colours: 20
key_window_selected_strip_white_ink: 0
key_window_selected_strip_dark_ink: 0
key_window_selected_strip_pixels: 640
key_window_contrast_strip_rgb: (20, 151, 89)
key_window_contrast_strip_colours: 1
key_window_contrast_strip_white_ink: 0
key_window_contrast_strip_dark_ink: 0
key_window_contrast_strip_pixels: 640
distance_to_system_accent: 14.9
distance_to_host_layer: 166.1
fill_is_accent_dominant: true
teeth_accent_overlay_rgb: (0, 114, 249)
teeth_accent_overlay_colours: 1
teeth_accent_overlay_white_ink: 0
teeth_accent_overlay_dark_ink: 0
teeth_accent_overlay_pixels: 640
non_key_window_is_key: false
non_key_window_selected_strip_rgb: (48, 163, 108)
non_key_window_selected_strip_colours: 15
non_key_window_selected_strip_white_ink: 0
non_key_window_selected_strip_dark_ink: 0
non_key_window_selected_strip_pixels: 640

appearance: darkAqua
cell_shape: custom-super
panel_is_key: true
frontmost_before: com.wenshu.app
frontmost_after: com.wenshu.app
probe_took_foreground: false
key_window_selected_strip_rgb: (6, 118, 242)
key_window_selected_strip_colours: 20
key_window_selected_strip_white_ink: 0
key_window_selected_strip_dark_ink: 0
key_window_selected_strip_pixels: 640
key_window_contrast_strip_rgb: (20, 151, 89)
key_window_contrast_strip_colours: 1
key_window_contrast_strip_white_ink: 0
key_window_contrast_strip_dark_ink: 0
key_window_contrast_strip_pixels: 640
distance_to_system_accent: 14.9
distance_to_host_layer: 166.1
fill_is_accent_dominant: true
teeth_accent_overlay_rgb: (0, 114, 249)
teeth_accent_overlay_colours: 1
teeth_accent_overlay_white_ink: 0
teeth_accent_overlay_dark_ink: 0
teeth_accent_overlay_pixels: 640
non_key_window_is_key: false
non_key_window_selected_strip_rgb: (48, 163, 108)
non_key_window_selected_strip_colours: 15
non_key_window_selected_strip_white_ink: 0
non_key_window_selected_strip_dark_ink: 0
non_key_window_selected_strip_pixels: 640

appearance: aqua
cell_shape: stock
panel_is_key: true
frontmost_before: com.wenshu.app
frontmost_after: com.wenshu.app
probe_took_foreground: false
key_window_selected_strip_rgb: (0, 111, 234)
key_window_selected_strip_colours: 21
key_window_selected_strip_white_ink: 0
key_window_selected_strip_dark_ink: 0
key_window_selected_strip_pixels: 640
key_window_contrast_strip_rgb: (0, 132, 70)
key_window_contrast_strip_colours: 1
key_window_contrast_strip_white_ink: 0
key_window_contrast_strip_dark_ink: 0
key_window_contrast_strip_pixels: 640
distance_to_system_accent: 23.7
distance_to_host_layer: 159.9
fill_is_accent_dominant: true
teeth_accent_overlay_rgb: (0, 114, 249)
teeth_accent_overlay_colours: 1
teeth_accent_overlay_white_ink: 0
teeth_accent_overlay_dark_ink: 0
teeth_accent_overlay_pixels: 640
non_key_window_is_key: false
non_key_window_selected_strip_rgb: (0, 115, 61)
non_key_window_selected_strip_colours: 14
non_key_window_selected_strip_white_ink: 0
non_key_window_selected_strip_dark_ink: 618
non_key_window_selected_strip_pixels: 640

appearance: aqua
cell_shape: custom-super
panel_is_key: true
frontmost_before: com.wenshu.app
frontmost_after: com.wenshu.app
probe_took_foreground: false
key_window_selected_strip_rgb: (0, 111, 234)
key_window_selected_strip_colours: 21
key_window_selected_strip_white_ink: 0
key_window_selected_strip_dark_ink: 0
key_window_selected_strip_pixels: 640
key_window_contrast_strip_rgb: (0, 132, 70)
key_window_contrast_strip_colours: 1
key_window_contrast_strip_white_ink: 0
key_window_contrast_strip_dark_ink: 0
key_window_contrast_strip_pixels: 640
distance_to_system_accent: 23.7
distance_to_host_layer: 159.9
fill_is_accent_dominant: true
teeth_accent_overlay_rgb: (0, 114, 249)
teeth_accent_overlay_colours: 1
teeth_accent_overlay_white_ink: 0
teeth_accent_overlay_dark_ink: 0
teeth_accent_overlay_pixels: 640
non_key_window_is_key: false
non_key_window_selected_strip_rgb: (0, 115, 61)
non_key_window_selected_strip_colours: 14
non_key_window_selected_strip_white_ink: 0
non_key_window_selected_strip_dark_ink: 618
non_key_window_selected_strip_pixels: 640
```

The `custom-super` cell shape (= a cell that overrides `drawSegment` and
calls super) reads the SAME as the stock cell in every appearance
(= the dark arms both read `(6, 118, 242)`, = the light arms both read
`(0, 111, 234)`, = the contrast arms both read `(20, 151, 89)` and
`(0, 132, 70)`, = and the non-key arms both read `(48, 163, 108)` and
`(0, 115, 61)`), = so the control's own selection painting survives a
strip that draws its own glyphs. = ⇒ The four arms are in the block
above, = so a reader can check that claim from the record itself.

What the numbers say, = and only that: = the SELECTED segment of THIS
control, = in a KEY window, = reads the SYSTEM ACCENT (= 14.9 away from
the accent in the dark appearance, = 23.7 in the light one, = against 166.1
and 159.9 away from the host layer's green). = ⇒ It is theme-coloured,
not a material. = The same area in a NON-KEY window reads the host layer
through (= `(48, 163, 108)` and `(0, 115, 61)`), = and an UNSELECTED
segment of the SAME key window reads the host layer through (= `(20, 151,
89)` and `(0, 132, 70)`), = so the accent belongs to the selection, = and
not to the whole control. = The strip carries no label ink
(= `white_ink` and `dark_ink` are 0 in the key-window arms), = because it
sits at the segment's leading edge, = where the centred label cannot
reach.

The claim is scoped to that control and that state. = A differently
configured control, = or another macOS appearance, = is not covered by
these numbers.

### `chat_bubble_metrics.swift`

Taken against commit `3ee82bf48b18`, with the subject `Hi` at the
reference host width.

```
probe: chat_bubble_metrics
subject: Hi
host_width_pt: 723.0
painted_width_pt: 36.9
painted_height_pt: 35.9
corner_radius_pt: 16.9
shape_rule_radius_pt: 18.0
subject_ink_width_pt: 11.0
calibration_radius_pt: 10.0
calibration_measured_pt: 9.8
source_commit: 3ee82bf48b18
```

Two numbers in that run are worth reading together:

- `corner_radius_pt` is what the pixels say, `shape_rule_radius_pt` is what
  the production shape rule computes. The fit reads the radius about one
  point under the rule, because the 50%-coverage contour of a rounded edge
  sits inside the drawn arc. The reference shape in the same run (a known
  10 PT radius) reads 9.8, so the reader can see the fit's own bias on the
  machine that took the measurement.
- `painted_width_pt` is the width the fill covers, not the width of the
  subject's ink. The production bubble paints its background BEFORE the
  width cap, so the fill hugs the words (= 36.9 PT for a two-character
  subject at a 723 PT host) and the cap only bounds the result.
  `subject_ink_width_pt` is the subject's own width.

### `column_chrome_band.py`

Taken against commit `ab0de05659`, on a 2x capture of the running app with
the window maximized. That commit is the one that put the materials
column's search row on the shared `ChromeTopBar` and gave it the editor
column's full 28 PT band, so its band geometry is the one the numbers
describe. The band itself lived in `ChromeTopBar.swift` and
`EditorFormatToolbar.swift` at that commit; the toolbar file is GONE now
(= the format commands moved into the trailing inspector column, = and
the icon strip's mount went with them).

`AssetsPane.swift` HAS changed since, = in FOUR commits (= the column's
bottom bar, = the cover, = the library's tags, = and `8f45e5dbba` = the
column-top band painting no surface of its own). The fourth one DID
touch the band this probe measures: = it changed what the band PAINTS
(= the shared `ChromeTopBar` takes `usesMaterial: false` there now, = so
the band shows the column's own background through it), = and its own
message says the band's shape, its content row height, its horizontal
inset and its Divider are unchanged. So of what the probe
recorded, the GEOMETRY number (= the content band's centre, = read from
the rows that hold glyphs) still describes the later tree, = while the
SURFACE numbers (= the band surface's top and bottom, = read from the
band's own surface luminance) describe `ab0de05659` ONLY, = because after
`8f45e5dbba` the assets band's own surface is not there to measure. The
recorded NUMBERS are untouched by this note.

```
probe: column_chrome_band
capture: recorded-capture.png   (= the skill wenshu-visual-audit, references/recorded-capture.png)
capture 3840x1968  scale=2.0
  CONTENT band = 96.0 .. 108.5 pt   centre 102.25
  BAND SURFACE = 88.5 .. 116.0 pt (28.5 pt tall, anchor 250.0)
  CONTENT band = 96.5 .. 108.5 pt   centre 102.50
  BAND SURFACE = 88.5 .. 116.0 pt (28.5 pt tall, anchor 250.0)
content centre : assets 102.25 pt   editor 102.50 pt   DELTA 0.25 pt (tolerance 1.0 pt)
band surface   : assets 88.5..116.0   editor 88.5..116.0   DELTA top 0.00 pt, bottom 0.00 pt (tolerance 1.0 pt)
GATE: PASSED
```

Two things in that run are worth reading together:

- The band SURFACE is measured separately from the content centre, because
  a short band centred in its slot has the RIGHT centre. Measured
  2026-10-23, before the fix: the assets surface was `94.5..110.0` (16.5
  PT) against the editor's `88.5..116.0` (28.5 PT) — a 6.00 PT inset on
  both edges — while the two content centres already agreed to 0.25 PT. A
  centre-only gate calls that a PASS.
- The closing hairline is printed for information and is NOT compared
  across the columns. The surface under a band differs per column (the
  editor's is the white canvas, the assets' is the sidebar background), so
  "the first darker row below the band" is a different thing in each.

### `editor_chat_arrangement.py`

Taken against commit `fdc4b6760a36` (= the commit that moved the
format commands to the inspector column's format page), on the running
app's own accessibility tree (= no screenshot; = the tree's coordinates
are the measurement).

**The run against the tree AFTER the removal of the side-by-side
arrangement** (= the probe's own shape changed with the removal: = its
fragments, = its mode request, = and its gate; = the run it replaces is
quoted after it):

```
probe: editor_chat_arrangement
source_commit: 25e61e17e4ce
source_fragments: 3/3 match
```

**The run this replaces** (= against the tree before the removal; = the
probe printed a mode it asked for, = and the automatic mode's answer
followed the window's width):

```
probe: editor_chat_arrangement
source_commit: fdc4b6760a36
source_fragments: 8/8 match
pid: 31320
bundle_id: com.wenshu.app
requested_mode: sideBySide
composer_x: 620
composer_y: 930
editor_body_x: 804
editor_body_y: 112
arrangement: sideBySide
agreement: yes (asked sideBySide, on screen sideBySide)
GATE: PASSED
```

The landmark changed with this card's tree (= 2026-11-04): the probe used
to find the editor's TOOLBAR by the AXButton labelled "bold", and the
format commands moved to the inspector column's format page, so that
button now belongs to a DIFFERENT column. The probe now reads the
editor's BODY (= the AXTextArea), which is the editor column's own
leading edge, and the arrangement question is asked of that.

The run before this one (= against `560c70ae51`) read the toolbar's
button and printed `editor_toolbar_x` / `editor_toolbar_y`; those two
numbers are GONE (= the probe does not print them any more, = and the
button they named now sits in the inspector column, = so a number read
from it would have described the wrong column).

Two things in that run are worth reading together:

- `source_fragments: 8/8 match` is the probe's own refusal: = it
  reproduces the production fragments it measures (= the preference key,
  = the three modes, = the width rule's thresholds, = the autosave
  names), = and it prints no number when one of them disagrees with the
  live source. = The numbers below describe the tree the probe read.
- `arrangement: sideBySide` with `requested_mode: sideBySide` and
  `agreement: yes` is the other half of the same rule: = in the
  automatic mode the arrangement follows the window's width, = and this
  window is wide enough for the panes to sit side by side, = so the
  probe reports the arrangement it found and whether it is the one that
  was asked for.

**⇒ ⇒ ⇒ AND EVERY ONE OF THOSE FRAGMENTS IS GONE** (= the preference
key, = the three modes, = the width rule's thresholds, = the autosave
names), = = so the probe now reproduces 3 fragments and asks no mode:
the app has ONE arrangement (= the editor above the chat), = = and the
gate asks whether the panes are where the app puts them. The
`requested_mode` line is gone from the probe's output for the same
reason: = there is nothing to request.

### `toolbar_preference_change.py`

Taken against commit `37e941c604`, the commit that gave the inspector's
toggle a symbol the system has. The app source the numbers describe is
that commit's: `InspectorView.swift` and `SettingView.swift` are
byte-identical from it to `main` today, so the numbers still describe a
later tree. The probe prints the tree it ran in as `source_commit`, so a
re-run on a later tree prints that later tree.

The run was given a RELATIVE bundle path, with another copy of the same
bundle id already running at another path. That is the case the probe
used to answer with "the app did not launch".

```
bundle: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_58e0967a/build/Wenshu.app
bundle_id: com.wenshu.app
executable: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_58e0967a/build/Wenshu.app/Contents/MacOS/WenshuApp
pid: 7597
instance_owned: yes
pane_before: network
opened_settings: yes
group_rows: 8
strategy: AXSelected
switches_landed: 10/10
SURVIVED
survived: yes
pane_after: network
unresolvable_symbol_faults: 0
max_update_constraints_count: 0
layout_loop_warnings: 0
new_crash_reports: none
other_crash_reports: none
GATE: PASSED
```

Three things in that run are worth reading together:

- The probe named the instance it drove by the REAL executable path, so
  the other copy at another path was never a candidate. Before the fix
  the probe matched a PATTERN over the command line, and the relative
  path `build/Wenshu.app/Contents/MacOS/WenshuApp` is a suffix of every
  worktree's build: measured 2026-10-24, that pattern named two
  processes, one of them another worktree's.
- `instance_owned: yes` and the other session's instance still running
  afterwards are the same fact seen from both ends. The probe stopped
  the PID it started and nothing else, so no `pkill` by name took the
  other copy with it.
- `other_crash_reports` counts the crash reports of this app that
  belong to a different process, and `new_crash_reports` the ones that
  belong to this run's PID. A crash of another copy of the app is
  neither.

### `tab_picker_glass_plate.sh`

Taken against commit `b37227c5e7`, = with the app's own component carried
by the probe, = hosted in a real on-screen window over the calibrated green.

```
Tools/wenshu-devtool/probes/tab_picker_glass_plate.sh
```

```
probe: tab_picker_glass_plate
component: /Volumes/ANAN/Engineering/wenshu/Sources/WenshuApp/Shared/UI/WenshuTabPicker.swift
tree: b37227c5e711
at_launch: plate_rgb=(43,169,94) neighbour_rgb=(39,151,84) corner_rgb=(34,148,81) surface_rgb=(35,149,81) plate_delta=21.5 corner_delta=6.3 title_ink_px=144
after_pick: plate_rgb=(38,150,83) neighbour_rgb=(43,169,94) corner_rgb=(35,149,81) surface_rgb=(35,149,81) plate_delta=22.4 corner_delta=25.6 title_ink_px=154
capture_is_the_strip_window: true
```

⇒ ⇒ ⇒ THE READING, = AND WHAT IT PROVES: = the picked cell's fill reads
21.5 apart from its neighbour (= the plate LIFTS the surface behind it)
= and its corner reads 6.3 from the neighbour (= the corner is NOT
filled, = so the plate is ROUNDED) = = = which is the glass capsule the
user sees. = The picked cell carries 144 ink pixels (= its own name).

⇒ ⇒ ⇒ AND THE SAME PROBE ON THE COMPONENT THAT HAD THE REGRESSION:
= the same reading was `(61,159,99)` with `corner_delta=12.6` (= the
fill lifts the surface, = but the corner is filled too, = so the plate is
a flat rectangle, = and the glass is gone) = = = MEASURED 2026-12-02, = on
the tree that carried the `draw(_:)` override.

⇒ ⇒ ⇒ AND THE LAYER TREE COULD NOT SEE IT: = that tree's control kept
its `CABackdropLayer` (= the layer that carries the glass) = = = so a
layer census read the glass as PRESENT while the strip drew a flat
rectangle. = ⇒ A probe that reads the layer tree answers a different
question than the one a user asks.
## The constraint a probe that launches the app must obey

A probe that starts the app owns ONE process: the one it started, and it
must prove which process that is. On this machine the app ships the same
bundle id from every build, so a path does not name an instance.

  * The bundle id comes from the bundle's own Info.plist, and the
    instance is located through LaunchServices' own table
    (`lsappinfo`). A copy of that id at another path is reported as
    "another copy", never as a missing app.
  * The process is found by its REAL executable path (the process
    table's `comm`, compared whole) and by the PID that owns it. A
    pattern match over the command line cannot do this: a relative path
    such as `build/Wenshu.app/Contents/MacOS/WenshuApp` is a SUFFIX of
    every other worktree's build, so `pgrep -f` names another build's
    process. Measured 2026-10-24: the relative pattern matched two
    processes, one of them another worktree's. The path the probe
    compares against is the RESOLVED one, so a relative bundle path
    cannot degrade into a suffix match.
  * The driver takes the PID as its argument and never re-derives one
    from a path. `NSRunningApplication.executableURL?.path` is
    ABSOLUTE, so an exact comparison against the path as it was typed
    never matches a relative path. The bundle id travels with the PID
    because the preferences the driver reads live in the domain of that
    id, and the driver checks that the running instance claims it.
  * A crash report counts as the run's only when the report names the
    run's PID, so another session's crash is never read as this run's.
  * The probe stops the PID it started and NOTHING else: no `pkill` by
    name and no `pkill` by pattern. `pkill -x WenshuApp` kills every
    copy on the machine, including the instance another session is
    using. Before the probe signals a PID it checks that the PID still
    runs this bundle's binary, because a PID the system handed to
    another process in the meantime is not the probe's to stop.

A probe that reports "the app did not launch" without saying which
copy the system resolved to is a harness error, not a measurement. So
a probe that cannot find its instance names the copies the system holds
for that bundle id: the ones running now, and the ones registered with
LaunchServices. Measured 2026-10-24: the system held 87 registered
bundles for this bundle id, 10 of them on disk.

## Re-measuring

```
swift Tools/wenshu-devtool/probes/chat_bubble_metrics.swift "Hi"
python3 Tools/wenshu-devtool/probes/column_chrome_band.py <capture.png>
python3 Tools/wenshu-devtool/probes/column_chrome_band.py --selftest
python3 Tools/wenshu-devtool/probes/toolbar_preference_change.py --selftest
python3 Tools/wenshu-devtool/probes/toolbar_preference_change.py <app-bundle> [rounds]
swift Tools/wenshu-devtool/probes/segmented_control_selected_fill.swift
```

The bubble probe exits 0 when the measurement is sound, 2 when the
production source no longer matches what the probe reproduces (no number
is reported), and 3 when the fill was not found in the rendered pixels. A
number that cannot be tied to the source is worse than no number.

The chrome-band probe exits 0 when the two columns' bands agree within the
tolerances, and 1 when they disagree or the capture is unusable. Its
`--selftest` builds three synthetic captures and asserts the gate REJECTS a
short band whose centre agrees — a gate that has only ever passed has no
discriminating power.

The toolbar probe exits 0 when the app survived with no crash report of
its own and no unresolvable symbol name, 1 when it crashed, died, or
logged an unresolvable symbol name, and 2 when the probe could not put
the driver in front of a known instance. Its `--selftest` asserts the
identity rules on fixtures, and every case calls the function the probe
itself calls: that a pattern match over the command line names both
builds where the whole-path match names one, that a resolved relative
path still names one build, that an instance of the same bundle id at
another path is reported as another copy rather than as ours, that a
crash report of another process is not this run's crash, and that a PID
the system handed to another process is not the probe's to stop.

The selected-fill probe exits 0 when every arm reached its key state and
read its region, and 3 when a key state was not reached, a region could
not be read, or the probe's own process took the foreground (= a run that
measured the wrong state says so instead of reporting a number).

### `render_path_reload_total.swift`

Taken against commit `292f49670903`, on the user's own library.

`292f49670903` is not an object in this repository: this run predates the 2026-11
rebuild chain that rewrote these commits, and `git cat-file -t 292f49670903`
exits 128 here. The row cell is therefore marked `lost:292f49670903` (= the
declaration itself, machine-checked: the registry guard rejects a lost marker
whose token does resolve, so the marker cannot paper over a real commit), and
the recorded block below is kept exactly as the run printed it.

```
probe: render_path_reload_total  source_commit: 292f49670903
  D1 one loadFolderDocCount call                             min    69.667 us | median    76.417 us | p95   285.375 us
  D1 the whole reload (books x 5 user-facing folders)        min   789.958 us | median   817.000 us | p95  2773.167 us
  D3 the full shelves walk                                   min   790.667 us | median   888.208 us | p95  4722.334 us
  D4 one reload = D1's ten counts + D3's shelves walk        min  1615.209 us | median  1740.959 us | p95  7947.792 us
```

The p95 is far above the minimum in this run: = = the machine was busy
(= = other probes were running), = = which is exactly the condition the
minimum is there for. = = ⇒ ⇒ The sweep's figure is the MINIMUM
(= = 1,589.667 us on a quiet machine), = = and this run's higher
minimum (= = 1,615.209 us) is the same floor measured on a busier one.

### `inspector_card_load_cost.swift`

Taken against commit `9776b4dc7c6c37156b6432d489ccfebc79d2f179`, on the user's own library.

```
probe: inspector_card_load_cost  source_commit: 9776b4dc7c6c
source_fragments: 8/8 match
corpus: library=/Users/anbaiqiang/Documents/anbaiqiang.ws
        store=/Users/anbaiqiang/Documents/anbaiqiang.ws/WenshuStore.store
        tasks=563  bodies_with_text=511
        body_column_types=[null x 52, text x 511]
        groups=blocked:73 done:124 failed:73 new:73 ready:73 running:74 triage:73

[A] the board's markdown parse
  the corpus parsed once (= the load's one-shot cost)        min  2601.459 us | median  2681.500 us | p95  2973.708 us
  parses per body pass: BEFORE 511 (= one per card) | AFTER 0 (= parsed at the load)

[B] the board's card bodies built per body pass (= the real board shape)
  BEFORE: eager card column (every card on the board)        min       563    | median       563    | p95       563
  AFTER: lazy card column (only the cards on screen)         min        21    | median        21    | p95        21

[C] the status page's card rebuilds over ten clock ticks (= 8 cards on the page)
      (= the elapsed label's own bodies over the same ten ticks: 0)
      (= the elapsed label's own bodies over the same ten ticks: 0)
      (= the elapsed label's own bodies over the same ten ticks: 0)
      (= the elapsed label's own bodies over the same ten ticks: 0)
      (= the elapsed label's own bodies over the same ten ticks: 0)
  BEFORE: the page-level 1 Hz clock (every card rebuilds)    min        80    | median        80    | p95        80
      (= the elapsed label's own bodies over the same ten ticks: 80)
      (= the elapsed label's own bodies over the same ten ticks: 80)
      (= the elapsed label's own bodies over the same ten ticks: 80)
      (= the elapsed label's own bodies over the same ten ticks: 80)
      (= the elapsed label's own bodies over the same ten ticks: 80)
  AFTER: the clock on the elapsed label alone                min         0    | median         0    | p95         0

path classes:
  [A] the markdown parse = PER BODY PASS (before) / ONCE PER LOAD (after)
  [B] the card bodies built = PER BODY PASS
  [C] the status page's rebuilds = PER SECOND
```

The three counts are the shape's own numbers, not a timing: = = 563 is
every card on the user's board, = = 21 is what a 320x600 column builds
on screen, = = and 80 is the eight cards on the status page rebuilt
once a second (= = 8 x 10 ticks). = = ⇒ The AFTER column is 0 for the
parse and for the status page's rebuilds because the parse moved to the
load and the clock moved into the label.

⇒ ⇒ ⇒ AND THE RUN IS RECORDED WHOLE, = = NOT AS AN EXCERPT: = = the ten
lines that carry the elapsed label's OWN body count are in it. ⇒ ⇒ ⇒ AND
READ THEM IN THE ORDER THE PROBE PRINTS THEM: = = each sample prints its
own label count BEFORE its shape's summary line, = = so the five lines
that read 0 belong to the BEFORE shape (= = that shape's card carries NO
label at all: = = the page's clock reached the card's own text) = = and
the five lines that read 80 belong to the AFTER shape (= = that shape's
card carries one label, = = and eight cards x ten ticks = = 80 label
bodies). ⇒ ⇒ ⇒ PRODUCTION DIFFERS FROM THE PROBE'S MODEL HERE, = = AND
THE INDEX SAYS SO: = = `InspectorStatusElapsedLabel.swift` ticks only in
the `.running` case (= = `.pending` is `EmptyView` and the finished
states are frozen text), = = so the real residual cost is ONE ticking
label per running card, = = not eight. ⇒ ⇒ ⇒ The number the card
publishes is a CARD-rebuild count (= = 80 → 0), = = and that one is
faithful to production.

## The index's own test

```
python3 Tools/wenshu-devtool/tests/test_probe_index.py
```

The index and the probes directory must agree in both directions: a probe
with no row, and a row with no probe behind it, are both reported.


### `card_surfaces_load_cost.swift`

Taken against commit `757cc688b509974a49464444159d43c580fea4a8` (= = the tree whose head holds the card only when it holds it completely, = = and whose editor's save announces the library change).

```
probe: card_surfaces_load_cost  source_commit: 757cc688b509
source_fragments: 6/6 match
fact: book .md files in the library = 20
fact: reference .md files in the library = 6
fact: book .md bytes on disk = 61927

=== A. the materials column: the whole-library walk ===
A1 full-body walk (= the OLD door)                   min=    441.2 us  median=    489.5 us  p95=    569.0 us
A2 card-head-only walk (= the NEW door)              min=    227.1 us  median=    248.6 us  p95=    271.1 us
fact: A walks per body pass: BEFORE = 2 (= the grid walked the library AND the chrome count walked it again)
fact: A walks per body pass: AFTER = 0 (= the list is walked once per library change, = = and the chrome count reads that same list)
fact: A bytes read per walk: BEFORE = 61927 (= every .md's FULL body)
fact: A bytes read per walk: AFTER = 61927 (= each .md's HEAD, = = min(its size, 8 KB))
fact: A the head read on THIS library = reads the same bytes (= the .md files are smaller than the 8 KB head) = = so the saving is NOT bytes
fact: A per-body-pass saving = 2 whole-library walks per body pass (= = the whole library, = = every body pass)
fact: library-level kanban tasks (= the board's cards) = 560
fact: of those, the ones carrying a body = 497

=== C. the inspector board: cards built per body pass ===
fact: C cards a plain VStack builds per body pass = 560
fact: C cards a LazyVStack builds per body pass = ~15 (= the visible window)
fact: C multiplier removed = 560 card bodies -> ~15

=== D. the inspector board: markdown parses per body pass ===
D1 parse every task body (the current shape)         min=   2129.4 us  median=   2213.3 us  p95=   2910.2 us
fact: D multiplier = 497 parses per body pass (= inside the card body)

=== the totals a body pass costs today ===
materials column (all-library scope):
  = BEFORE: 2 whole-library walks per body pass (the grid + the chrome count)
  = BEFORE: each walk reads every .md's FULL body
  = AFTER: 0 whole-library walks per body pass (= the ONE list is walked
           once per library change, = = and the chrome count reads it)
  = AFTER: the walk reads each .md's HEAD (= = 8 KB), = = not its body
  = AFTER: the scope draws ONE grid (= = the ONE list, = = not two)
inspector board (= as main has it, = = this branch does not carry that fix):
  = 1 store read (once, on appear) = = NOT the per-pass cost
  = 560 card bodies + 497 markdown parses per body pass
inspector status page (= as main has it):
  = the whole ScrollView is inside TimelineView(.periodic(by: 1))
  = so EVERY card's body re-runs every second (= the draw cost)
inspector todo page (= as main has it):
  = a plain VStack (= every card built per body pass) + the array is
    reassigned every second (= every row's identity churns)

probe done.
```

Taken against commit `b53dfcdbb749e87b4cabf19b0f3630280eba05a2` (= = the tree that keeps the head read's complete characters).

```
probe: card_surfaces_load_cost  source_commit: b53dfcdbb749
source_fragments: 5/5 match
fact: book .md files in the library = 20
fact: reference .md files in the library = 6
fact: book .md bytes on disk = 61927

=== A. the materials column: the whole-library walk ===
A1 full-body walk (= the OLD door)                   min=    439.8 us  median=    470.7 us  p95=    539.1 us
A2 card-head-only walk (= the NEW door)              min=    244.9 us  median=    254.8 us  p95=    278.2 us
fact: A walks per body pass: BEFORE = 2 (= the grid walked the library AND the chrome count walked it again)
fact: A walks per body pass: AFTER = 0 (= the list is walked once per library change, = = and the chrome count reads that same list)
fact: A bytes read per walk: BEFORE = 61927 (= every .md's FULL body)
fact: A bytes read per walk: AFTER = 61927 (= each .md's HEAD, = = min(its size, 8 KB))
fact: A the head read on THIS library = reads the same bytes (= the .md files are smaller than the 8 KB head) = = so the saving is NOT bytes
fact: A per-body-pass saving = 2 whole-library walks per body pass (= = the whole library, = = every body pass)
fact: library-level kanban tasks (= the board's cards) = 560
fact: of those, the ones carrying a body = 497

=== C. the inspector board: cards built per body pass ===
fact: C cards a plain VStack builds per body pass = 560
fact: C cards a LazyVStack builds per body pass = ~15 (= the visible window)
fact: C multiplier removed = 560 card bodies -> ~15

=== D. the inspector board: markdown parses per body pass ===
D1 parse every task body (the current shape)         min=   2351.9 us  median=   2385.5 us  p95=   2558.2 us
fact: D multiplier = 497 parses per body pass (= inside the card body)

=== the totals a body pass costs today ===
materials column (all-library scope):
  = BEFORE: 2 whole-library walks per body pass (the grid + the chrome count)
  = BEFORE: each walk reads every .md's FULL body
  = AFTER: 0 whole-library walks per body pass (= the ONE list is walked
           once per library change, = = and the chrome count reads it)
  = AFTER: the walk reads each .md's HEAD (= = 8 KB), = = not its body
  = AFTER: the scope draws ONE grid (= = the ONE list, = = not two)
inspector board (= as main has it, = = this branch does not carry that fix):
  = 1 store read (once, on appear) = = NOT the per-pass cost
  = 560 card bodies + 497 markdown parses per body pass
inspector status page (= as main has it):
  = the whole ScrollView is inside TimelineView(.periodic(by: 1))
  = so EVERY card's body re-runs every second (= the draw cost)
inspector todo page (= as main has it):
  = a plain VStack (= every card built per body pass) + the array is
    reassigned every second (= every row's identity churns)

probe done.
```

Taken against commit `9225b9941d098d4e0e235ae3b1092a366e60f6b5`, on the user's own library.

```
probe: card_surfaces_load_cost  source_commit: 9225b9941d09
source_fragments: 4/4 match
fact: book .md files in the library = 20
fact: reference .md files in the library = 6
fact: book .md bytes on disk = 61927

=== A. the materials column: the whole-library walk ===
A1 full-body walk (= the OLD door)                   min=    434.9 us  median=    479.1 us  p95=    537.2 us
A2 card-head-only walk (= the NEW door)              min=    228.8 us  median=    248.0 us  p95=    259.5 us
fact: A walks per body pass: BEFORE = 2 (= the grid walked the library AND the chrome count walked it again)
fact: A walks per body pass: AFTER = 0 (= the list is walked once per library change, = = and the chrome count reads that same list)
fact: A bytes read per walk: BEFORE = 61927 (= every .md's FULL body)
fact: A bytes read per walk: AFTER = 61927 (= each .md's HEAD, = = min(its size, 8 KB))
fact: A the head read on THIS library = reads the same bytes (= the .md files are smaller than the 8 KB head) = = so the saving is NOT bytes
fact: A per-body-pass saving = 2 whole-library walks per body pass (= = the whole library, = = every body pass)
fact: library-level kanban tasks (= the board's cards) = 560
fact: of those, the ones carrying a body = 497

=== C. the inspector board: cards built per body pass ===
fact: C cards a plain VStack builds per body pass = 560
fact: C cards a LazyVStack builds per body pass = ~15 (= the visible window)
fact: C multiplier removed = 560 card bodies -> ~15

=== D. the inspector board: markdown parses per body pass ===
D1 parse every task body (the current shape)         min=   2307.3 us  median=   2331.6 us  p95=   2899.1 us
fact: D multiplier = 497 parses per body pass (= inside the card body)

=== the totals a body pass costs today ===
materials column (all-library scope):
  = BEFORE: 2 whole-library walks per body pass (the grid + the chrome count)
  = BEFORE: each walk reads every .md's FULL body
  = AFTER: 0 whole-library walks per body pass (= the ONE list is walked
           once per library change, = = and the chrome count reads it)
  = AFTER: the walk reads each .md's HEAD (= = 8 KB), = = not its body
  = AFTER: the scope draws ONE grid (= = the ONE list, = = not two)
inspector board (= as main has it, = = this branch does not carry that fix):
  = 1 store read (once, on appear) = = NOT the per-pass cost
  = 560 card bodies + 497 markdown parses per body pass
inspector status page (= as main has it):
  = the whole ScrollView is inside TimelineView(.periodic(by: 1))
  = so EVERY card's body re-runs every second (= the draw cost)
inspector todo page (= as main has it):
  = a plain VStack (= every card built per body pass) + the array is
    reassigned every second (= every row's identity churns)

probe done.
```

### `preview_scope_disk_reads.swift`

Taken against commit `66ea6781b8` (= = the tree whose editor zone's preview draws four scopes, = = and whose shelf and reference scopes read the disk inside their SwiftUI body).

⇒ ⇒ ⇒ AND THE RUN BELOW WAS MADE IN THE TREE THAT CARRIES THE FIX: = = the block's own first line names it (= = `source_commit: 02177c909519`), = = because the numbers it prints are the AFTER numbers (= = the scopes read their stores) = = and the BEFORE figures in it are what the BASE tree read. = = The commit column above names the BEFORE subject (= = the tree the numbers are compared against), = = and the run's own line names the tree the run happened in.

```
probe: preview_scope_disk_reads  source_commit: 02177c909519
source_fragments: 6/6 match
shelves in the library: 2
books across them: 2
book .md files the SHELF scope reads: 20
book .md bytes the SHELF scope reads: 61927
reference .md files (the BODIES, = = read when a reader OPENS one): 6
reference .md bytes (the bodies): 48778
the reference INDEXES the scope view reads (= = one per layer): raw.json + entities.json
the reference INDEXES' bytes per read: 3356
A the SHELF scope's disk reads per body pass: BEFORE: 20 files (= every book's every folder, = = re-read on every body pass)
A the SHELF scope's bytes per body pass: BEFORE: 57916 (= every .md's FULL body)
A the SHELF scope's cost per body pass: BEFORE: min 0.195 ms / median 0.947 ms / p95 1.291 ms
A the SHELF scope's disk reads per body pass: AFTER: 0 (= the shelf's documents are read ONCE per shelf change, = = off the main actor (= = the walk runs on a background task), = = and the scope view reads the list the store holds)
A the SHELF scope's bytes per body pass: AFTER: 0 (= the list is already in memory)
A the SHELF scope's cost per body pass: AFTER: 0.000 ms (= = = = the body pass reads NOTHING)
B the REFERENCE scope's disk reads per body pass: BEFORE: 8 files (= every layer's index (= = 2 of them) + = the bodies each layer's directory holds (= = the membership's own walk), = = re-read on every body pass)
B the REFERENCE scope's bytes per body pass: BEFORE: 52134 (= the indexes and the bodies, = = not one index alone)
B the REFERENCE scope's cost per body pass: BEFORE: min 0.358 ms / median 0.382 ms / p95 0.687 ms
B the REFERENCE scope's disk reads per body pass: AFTER: 0 (= the entities are read ONCE per library change, = = and the scope view reads the store's list)
B the REFERENCE scope's bytes per body pass: AFTER: 0 (= the list is already in memory)
C the chrome count's disk reads per body pass: BEFORE: the scope's files, = = AGAIN (= the grid read them, = = and the count reads them a second time)
C the chrome count's bytes per body pass: BEFORE: 110050
C the chrome count's cost per body pass: BEFORE: min 0.529 ms / median 0.938 ms / p95 1.114 ms
C the chrome count's disk reads per body pass: AFTER: 0 (= the count reads the SAME list the grid draws)
C the chrome count's bytes per body pass: AFTER: 0
D ONE body pass in the SHELF or REFERENCE scope: BEFORE: min 0.529 ms / median 0.938 ms / p95 1.114 ms
D ONE body pass in the SHELF or REFERENCE scope: AFTER: 0.000 ms (= = = = the body pass reads NOTHING, = = and the list is already in memory)
D the multiplier removed: 20 files + 8 reference files per body pass (= = and the bytes they carry)
```

⇒ ⇒ ⇒ AND THE READ IS THE PRODUCTION ONE: = = the shelf scope's read is every book's every folder (= = the shape `PreviewPaneOps.loadBookDocs` walks), = = and the reference scope's read is every layer's index PLUS the bodies each layer's directory holds (= = the shape `FileSystemReferenceStore.loadAllReferencesFromFileSystem` reads, = = because the MEMBERSHIP is what is on disk and not the index alone).

### `symlink_walk.swift`

- Question: does the import walk skip every symlink, or only the ones that point
  outside the source tree — and what does it do with a directory that IS a link?
  The comment in `ImportServiceFileSystem.swift` attributed the narrower reading
  to Apple, and the adjudication of it (ledger row E1 in
  `docs/agents/2026-11-22-session-close-soft-cites-swept-and-landed.md`) flipped
  once already on reasoning instead of measurement.
- Run:

```
git rev-parse --short HEAD
swift Tools/wenshu-devtool/probes/symlink_walk.swift
```

- Recorded run, on macOS 27.2 / swift-6.4.2, the parent tree `fb2a8de22e5c8b0adc0d346be6bf524005d36e15`
  (= the parent tree of the run's base worktree; a tree is what a message-only rebuild of the
  commits below cannot move, which is why this block names the tree and not a commit) with the
  run's probe overlaid (`symlink_walk.swift`
`af5d124e2173c246a800f2d2317b1f359d308ef3`; the
  probe measures Foundation's enumerator and not this app's code), against a root
  holding `top.txt`, `sub/`, `real/a.txt` and `linkdir -> real/`:

```
walk of a tree holding top.txt, sub/, real/a.txt and linkdir -> real/:
  a.txt regular=Optional(true) symlink=Optional(false) dir=Optional(false)
  linkdir regular=Optional(false) symlink=Optional(true) dir=Optional(false)
  real regular=Optional(false) symlink=Optional(false) dir=Optional(true)
  sub regular=Optional(false) symlink=Optional(false) dir=Optional(true)
  top.txt regular=Optional(true) symlink=Optional(false) dir=Optional(false)
entries_total: 5
plain_file_is_regular: true
symlink_to_regular_file_is_regular: false
symlinked_directory_is_directory: false
symlinked_directory_is_symlink: true
walk_descends_into_symlinked_directory: false
```

### `seed_sample_rows.py`

Taken against commit `0f9c784db6`, = on the user's own library store and on
the store's own pre-repair backup, = so the same instrument answers both
"how many did the seed write" and "is any of it left".

The `(tree ...)` a line prints is the checkout the probe was **run from**, not the
tree the store came from: = the backup arm printed `7be5534aa161` and the live arms
`0f9c784db60c`, = while the same commands run today print whatever `main` is. = = The
header names the commit the readings were taken against; = the arms name the tool that
produced them, = = and a mismatch between the two is not a mismatch in the counts.

```
$ python3 Tools/wenshu-devtool/probes/seed_sample_rows.py --dry-run <backup copy>
store: ~/Documents/wenshu-backups/2026-11-26-pre-seed-cleanup/WenshuStore.store
(tree 7be5534aa161, re-taken after `pragma journal_mode=delete` on the copy)
sample pairs read from the seed: 7
rows total: 576
rows carrying a sample's title AND body: 518
rows with no body (never eligible): 58
rows that are not the seed's: 58

$ python3 Tools/wenshu-devtool/probes/seed_sample_rows.py --dry-run /Users/anbaiqiang/Documents/anbaiqiang.ws
store: /Users/anbaiqiang/Documents/anbaiqiang.ws/WenshuStore.store (tree 0f9c784db60c)
sample pairs read from the seed: 7
rows total: 58
rows carrying a sample's title AND body: 0
rows with no body (never eligible): 58
rows that are not the seed's: 58

$ python3 Tools/wenshu-devtool/probes/seed_sample_rows.py --dry-run /tmp/no-such-store-dir
no store at /tmp/no-such-store-dir (tree 0f9c784db60c)
exit 2
```

The third run is the arm: = = a store the probe could not read must not be
reportable as a clean store, = and the exit code is what says so.

The **live** arm's numbers are a reading of one minute, = = and that store's row
count moves: = = the app on `main` runs a launch sweep that drops every board card
naming no owner, body or book, = = so the count printed for the live store is true
at the minute it was taken and false after the next launch. = = The reading that
carries a claim is therefore the **backup** arm, = = whose file does not move, = =
and the live arm is published with the minute it was taken at (= = the store's own
`ACHANGE` table names the delete transactions, = = 518 rows at 16:22:45 = = the
seed's own, = = and 58 rows at 21:43:45 = = cards the launch sweep took).
### `chat_scroll_leaf_attribution.py`

Taken against commit `ba2415ab86`, = the tree the pinned gate-ON arm was built
from. The input is an `xctrace export` of the `time-profile` table from the run
that produced that arm's own render median, so the attribution and the cost
number come from ONE recording rather than from a separate idle sample.

The export lives on the data disk (11 MB, deliberately not in git), beside the
`.trace` bundles and the A/B driver scripts. A reader whose copy has been
released re-runs the export command in the closure doc first.

```
$ python3 Tools/wenshu-devtool/probes/chat_scroll_leaf_attribution.py \
    /Volumes/ANAN/wenshu-jank-traces/ab2/run-on/tp.xml 'gate-ON (the pinned arm, its own run)' JankGateOn
== gate-ON (the pinned arm, its own run) ==
rows in the table: 5161
Main Thread rows: 5100
--- the OWNER of the leaf frame (by the binary that declares it) ---
    1965   38.5%  the Swift / ObjC runtime
    1709   33.5%  SwiftUI's own machinery
     378    7.4%  Foundation / CoreFoundation
     255    5.0%  no binary names the leaf
     217    4.3%  AppKit / the hosting bridge
     209    4.1%  no frames at all
     107    2.1%  the graphics stack
     102    2.0%  the system libraries
      59    1.2%  another binary (DesignLibrary)
      44    0.9%  the text engine
      24    0.5%  THE APP'S OWN BINARY
      15    0.3%  the render server
      11    0.2%  another binary (libswiftObservation.dylib)
       5    0.1%  another binary (libhvf.dylib)
    5100  100.0%  THE TOTAL (= the Main Thread row count)
--- the app's own binary (JankGateOn) ---
  its frames are the LEAF in 24 of 5100 rows (0.5%)
  its frames appear ANYWHERE in 4673 of 5100 rows (91.6%)
```

The two shares of the app's own binary are the whole lesson of this probe:
91.6% is what a stack-wide roll-up reports for a binary that is where the CPU
sat 0.5% of the time. The pair is printed by the probe itself, so a reader
does not have to trust the prose. `JankGateOn` is the throwaway A/B executable,
not the shipped `WenshuApp`.

### `chat_scroll_render_cost.py`

Taken against commit `ba2415ab86`, = the tree the pinned gate-ON arm was built
from, = the same recording the leaf attribution above reads. The input is an
`xctrace export` of the bundle's `hitches-renders` table:

```
xcrun xctrace export --input <bundle> \
  --xpath '/trace-toc/run[@number="1"]/data/table[@schema="hitches-renders"]'
```

The exports live on the data disk (295 KB and 492 KB, deliberately not in git),
beside the `.trace` bundles and the A/B driver scripts.

```
$ python3 Tools/wenshu-devtool/probes/chat_scroll_render_cost.py \
    /Volumes/ANAN/wenshu-jank-traces/ab2/run-on/renders.xml 'gate-ON (the pinned arm)' 42
probe: chat_scroll_render_cost  file: /Volumes/ANAN/wenshu-jank-traces/ab2/run-on/renders.xml
arm: gate-ON (the pinned arm)
rows in the table: 1124   (= 1124 durations read)
rows with no readable duration: 0
--- the frame budget is 16.67 ms ---
  read WITH the ref chains resolved: rows read 1124  median 34.10 ms  p90 36.18 ms  over one frame 1025 of 1124 (91.2%)
  read INLINE only (the trap): rows read 611  median 34.00 ms  p90 36.07 ms  over one frame 512 of 611 (83.8%)
  the inline-only read loses 513 of 1124 rows (45.6%)
  renders per second over the 42 s recording: 26.8
```

The same probe on the boss's own bundle (`build/Wenshu.app`, 38031600 bytes,
built Nov 25 12:51, recorded 60 s, exported at `ab/stale/renders.xml`):

```
$ python3 Tools/wenshu-devtool/probes/chat_scroll_render_cost.py \
    /Volumes/ANAN/wenshu-jank-traces/ab/stale/renders.xml 'the boss bundle (Nov 25)' 60
probe: chat_scroll_render_cost  file: /Volumes/ANAN/wenshu-jank-traces/ab/stale/renders.xml
arm: the boss bundle (Nov 25)
rows in the table: 3840   (= 3840 durations read)
rows with no readable duration: 0
--- the frame budget is 16.67 ms ---
  read WITH the ref chains resolved: rows read 3840  median 14.54 ms  p90 16.62 ms  over one frame 374 of 3840 (9.7%)
  read INLINE only (the trap): rows read 2789  median 14.38 ms  p90 16.19 ms  over one frame 198 of 2789 (7.1%)
  the inline-only read loses 1051 of 3840 rows (27.4%)
  renders per second over the 60 s recording: 64.0
```

The two readings of ONE file are the row's whole point. `xctrace export`
declares a repeated value once and cites it by `ref=` afterwards, so a reader
that takes only a cell's inline text sees 611 of 1124 rows (= 45.6% of the
table is invisible to it), and the rows it drops are precisely the repeated
ones, so what survives is biased toward values that occurred once. The
session's own A/B script reads that way and prints `512 of 611` for these
bytes; the resolved count for the same file is `1025 of 1124`. The median
barely moves (= 34.00 against 34.10), because the dropped rows cost about what
the kept ones did, = so the partial reader looks sound on the statistic that
was wrong least and unsound on nothing at all. Counts are where the trap
bites, and a count is what a budget verdict is made of.

### `sidebar_reload_guard_trials.py`


Taken against two arms, each checked out clean into its own detached worktree
and built once before its first trial: `870cf1f259` (= `main`, the tree this
guard is red on with no change in it at all) and `fe8eb2fad5` (= the tree whose
baseline is taken after the first load drains). Ten trials per arm, a 300 s
budget per trial, the arms run in sequence on one machine. Four such windows were
taken on 2026-11-29 between 00:43 and 00:53. Every trial in every arm of
those four windows printed a run summary the probe could read (= each of the
eight kept logs carries ten `===== trial N: rc=X =====` blocks and ten
`Test run with N tests in M suites` summaries), which is what the probe's own
`exit: 0` means (= = no arm's checkout or build failed and no trial was
unreadable = a red trial does not move it). The two later windows print that
`exit: 0` verbatim in their quoted stdout blocks (:1191 and :1297). The two earlier windows are quoted
only as digest lines, and the probe writes its summary to stdout only (= = a
kept log carries the raw `swift test` output and no `exit:` line at all:
`grep -c 'exit:'` = 0 in all ten kept logs), so their exit codes are DERIVED
from those ten trial blocks and ten run summaries per log, not read from a
printed `exit:` line.

THE HEADLINE OF EACH WINDOW, re-laid-out from the `red count:` line the probe
prints per arm and from the window's own log directory (= a digest, not the
probe's output; the two runs below are the probe's output verbatim):

```
window 20261128T164341Z  main 870cf1f259  red  6 of 10 trial(s), 1 site in its set
window 20261128T164341Z  tip  fe8eb2fad5  red  0 of 10 trial(s), 0 sites in its set
window 20261128T164639Z  main 870cf1f259  red  6 of 10 trial(s), 1 site in its set
window 20261128T164639Z  tip  fe8eb2fad5  red  0 of 10 trial(s), 0 sites in its set
window 20261128T165008Z  main 870cf1f259  red  8 of 10 trial(s), 1 site in its set
window 20261128T165008Z  tip  fe8eb2fad5  red  0 of 10 trial(s), 0 sites in its set
window 20261128T165149Z  main 870cf1f259  red  4 of 10 trial(s), 1 site in its set
window 20261128T165149Z  tip  fe8eb2fad5  red  0 of 10 trial(s), 0 sites in its set
```

Totals over the four complete windows: the repaired arm is green on 40 of 40 trials and
printed NO failure at all in any window, and the base arm is red on 24 of 40 and
was never green for a whole window. So the two arms do NOT print the same set:
the base arm's set is one site and one message in every window (=
`SidebarTreeReloadTests.swift:189:9` at `870cf1f259`, the `#expect` whose text is
"the reads went from 3 to 6"), and the repaired arm's set is empty. The same
`#expect` is at `SidebarTreeReloadTests.swift:224` in the repaired tree, so the
two arms' sites are the one assertion at two line numbers, not two assertions.

WHAT MOVED AND WHAT DID NOT. The base arm's count moved across the four complete windows
(6, 6, 8, 4 red out of the same ten trials on the same tree) while its set never
did. The load average each window's own base-arm log prints at its first trial
is 10.23, 4.97, 4.29 and 3.98 on a 10-core machine (= each window's `main.log`,
its first line), which is the whole reason the card asks for the
set: a count is the machine talking, and only the set is the tree talking. The
repaired arm's 40-of-40 green was read with the arms in both orders, so the
order effect the earlier pair of logs showed does not survive the warm build.

The empty set on the repaired arm is not a silenced guard, and that half is NOT
measured by this command: it is the mutation arms printed by the repair's own
commit, where deleting the selection line leaves the count green but takes the
guard's witness red, and where making the selection rebuild the tree turns this
same site red on five of five runs with "the reads went from 6 to 9". A reader
who wants those arms re-taken has to mutate a tree, which is that commit's work
and not this row's.

The run below is the primary window (= `20261128T165008Z`), verbatim, with the
base arm first:

```
probe: sidebar_reload_guard_trials
tree: fe8eb2fad5691d03330defaa7ff7749934498031 (the checkout the probe code runs from; the arms are checked out by rev)
suite: SidebarTreeReloadTests
trials_per_arm: 10
per_trial_wait_s: 300
build: warmed once per arm before trial 1, so no trial pays a cold build
arms run in: sequence, one trial at a time on this machine
machine: cores=10 loadavg1/5/15=4.29,6.73,7.05
disk_free_gb: 1626.9 at /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees
scratch_root: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees
logs: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/logs/20261128T165008Z
failure grammar: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/Tools/wenshu-devtool/swift_test_compare.py (imported, not copied)

== arm main (870cf1f259) ==
  arm main: reusing warm checkout /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/arm-870cf1f259
  commit: 870cf1f25985d5e5a3bcc4c53b67d3e72fe032cd
  checkout: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/arm-870cf1f259
  build: ok in 2.5s (budget 2400s)
  trial  1: rc=1 red after 4.2s loadavg1=4.29 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial  2: rc=1 red after 4.1s loadavg1=4.35 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial  3: rc=1 red after 4.2s loadavg1=4.40 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial  4: rc=1 red after 4.1s loadavg1=4.45 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial  5: rc=1 red after 4.0s loadavg1=4.41 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial  6: rc=0 green after 3.9s loadavg1=4.30 tests=2
  trial  7: rc=1 red after 4.0s loadavg1=4.30 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial  8: rc=0 green after 4.1s loadavg1=4.19 tests=2
  trial  9: rc=1 red after 4.0s loadavg1=4.18 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial 10: rc=1 red after 3.9s loadavg1=4.16 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  red count: 8 of 10 trial(s)
  failure site set (1):
    SidebarTreeReloadTests.swift:189:9
  failure issue-line set (1):
    Test "The selection does not rebuild the tree" recorded an issue at SidebarTreeReloadTests.swift:189:9: Expectation failed: fixture.counter.count == afterFirstLoad
  failure message set (1):
    the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
  reads readings seen (from N to M) (1):
    went from 3 to 6
  failure shape set, digits collapsed (2):
    Test "The selection does not rebuild the tree" recorded an issue at SidebarTreeReloadTests.swift:N:N: Expectation failed: fixture.counter.count == afterFirstLoad
    the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from N to N.

== arm tip (fe8eb2fad5) ==
  arm tip: reusing warm checkout /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/arm-fe8eb2fad5
  commit: fe8eb2fad5691d03330defaa7ff7749934498031
  checkout: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/arm-fe8eb2fad5
  build: ok in 2.8s (budget 2400s)
  trial  1: rc=0 green after 5.8s loadavg1=4.07 tests=2
  trial  2: rc=0 green after 5.7s loadavg1=3.90 tests=2
  trial  3: rc=0 green after 5.7s loadavg1=3.91 tests=2
  trial  4: rc=0 green after 5.7s loadavg1=3.76 tests=2
  trial  5: rc=0 green after 5.6s loadavg1=3.79 tests=2
  trial  6: rc=0 green after 5.5s loadavg1=4.21 tests=2
  trial  7: rc=0 green after 5.4s loadavg1=4.11 tests=2
  trial  8: rc=0 green after 5.5s loadavg1=4.02 tests=2
  trial  9: rc=0 green after 5.5s loadavg1=3.86 tests=2
  trial 10: rc=0 green after 5.6s loadavg1=3.71 tests=2
  red count: 0 of 10 trial(s)
  failure site set (0):
    (none)
  failure issue-line set (0):
    (none)
  failure message set (0):
    (none)
  reads readings seen (from N to M) (0):
    (none)
  failure shape set, digits collapsed (0):
    (none)

== the two-log reader over main against tip ==
  base: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/logs/20261128T165008Z/main.log
  tip:  /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/logs/20261128T165008Z/tip.log
  exit code: 0
  | === arm main 870cf1f259: 1 failure(s) ===
  |   SidebarTreeReloadTests.swift:189:9
  | === arm tip fe8eb2fad5: 0 failure(s) ===
  | 
  | VERDICT: the arm tip fe8eb2fad5 introduced NO new failure.
  |   (1 failure(s) present in the arm main 870cf1f259 and absent in the arm tip fe8eb2fad5:
  |   - SidebarTreeReloadTests.swift:189:9
  |    = = the two shapes of that difference are a load-sensitive suite that red under
  |    = = parallel load and green alone, = or a fix. = The SET is the verdict, = not the count.)

kept: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees (re-runs of the same arms reuse it warm)

wall: 101.8s
machine at exit: loadavg1/5/15=3.82,5.89,6.68
count: arm main 870cf1f259 red 8 of 10 trial(s), 1 site(s) in its set
count: arm tip fe8eb2fad5 red 0 of 10 trial(s), 0 site(s) in its set
exit: 0
```

The same two checkouts with the arm ORDER swapped (= `20261128T165149Z`),
verbatim. The two-log reader's direction follows the arm order, which is why this
window prints `exit code: 1` for "the second arm introduced 1 NEW failure" while
the window above prints `exit code: 0` for the same two trees:

```
probe: sidebar_reload_guard_trials
tree: fe8eb2fad5691d03330defaa7ff7749934498031 (the checkout the probe code runs from; the arms are checked out by rev)
suite: SidebarTreeReloadTests
trials_per_arm: 10
per_trial_wait_s: 300
build: warmed once per arm before trial 1, so no trial pays a cold build
arms run in: sequence, one trial at a time on this machine
machine: cores=10 loadavg1/5/15=3.82,5.89,6.68
disk_free_gb: 1626.9 at /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees
scratch_root: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees
logs: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/logs/20261128T165149Z
failure grammar: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/Tools/wenshu-devtool/swift_test_compare.py (imported, not copied)

== arm tip (fe8eb2fad5) ==
  arm tip: reusing warm checkout /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/arm-fe8eb2fad5
  commit: fe8eb2fad5691d03330defaa7ff7749934498031
  checkout: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/arm-fe8eb2fad5
  build: ok in 2.4s (budget 2400s)
  trial  1: rc=0 green after 6.0s loadavg1=3.67 tests=2
  trial  2: rc=0 green after 5.7s loadavg1=3.70 tests=2
  trial  3: rc=0 green after 5.5s loadavg1=3.72 tests=2
  trial  4: rc=0 green after 5.4s loadavg1=3.82 tests=2
  trial  5: rc=0 green after 5.6s loadavg1=3.68 tests=2
  trial  6: rc=0 green after 5.6s loadavg1=3.70 tests=2
  trial  7: rc=0 green after 5.5s loadavg1=3.65 tests=2
  trial  8: rc=0 green after 5.6s loadavg1=3.94 tests=2
  trial  9: rc=0 green after 5.8s loadavg1=3.78 tests=2
  trial 10: rc=0 green after 5.9s loadavg1=3.88 tests=2
  red count: 0 of 10 trial(s)
  failure site set (0):
    (none)
  failure issue-line set (0):
    (none)
  failure message set (0):
    (none)
  reads readings seen (from N to M) (0):
    (none)
  failure shape set, digits collapsed (0):
    (none)

== arm main (870cf1f259) ==
  arm main: reusing warm checkout /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/arm-870cf1f259
  commit: 870cf1f25985d5e5a3bcc4c53b67d3e72fe032cd
  checkout: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/arm-870cf1f259
  build: ok in 3.0s (budget 2400s)
  trial  1: rc=0 green after 4.3s loadavg1=3.98 tests=2
  trial  2: rc=0 green after 4.2s loadavg1=3.98 tests=2
  trial  3: rc=1 red after 4.3s loadavg1=4.06 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial  4: rc=0 green after 4.1s loadavg1=4.06 tests=2
  trial  5: rc=0 green after 4.3s loadavg1=3.89 tests=2
  trial  6: rc=0 green after 4.1s loadavg1=3.82 tests=2
  trial  7: rc=1 red after 4.1s loadavg1=3.83 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial  8: rc=1 red after 4.2s loadavg1=3.83 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial  9: rc=1 red after 4.2s loadavg1=3.77 tests=2
      site: SidebarTreeReloadTests.swift:189:9
      said: the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
      read: went from 3 to 6
  trial 10: rc=0 green after 4.1s loadavg1=3.86 tests=2
  red count: 4 of 10 trial(s)
  failure site set (1):
    SidebarTreeReloadTests.swift:189:9
  failure issue-line set (1):
    Test "The selection does not rebuild the tree" recorded an issue at SidebarTreeReloadTests.swift:189:9: Expectation failed: fixture.counter.count == afterFirstLoad
  failure message set (1):
    the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from 3 to 6.
  reads readings seen (from N to M) (1):
    went from 3 to 6
  failure shape set, digits collapsed (2):
    Test "The selection does not rebuild the tree" recorded an issue at SidebarTreeReloadTests.swift:N:N: Expectation failed: fixture.counter.count == afterFirstLoad
    the selection MUST NOT re-read the library (= the tree is the library's shape, = and a scope change does not change it); the reads went from N to N.

== the two-log reader over tip against main ==
  base: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/logs/20261128T165149Z/tip.log
  tip:  /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees/logs/20261128T165149Z/main.log
  exit code: 1
  | === arm tip fe8eb2fad5: 0 failure(s) ===
  | === arm main 870cf1f259: 1 failure(s) ===
  |   SidebarTreeReloadTests.swift:189:9
  | 
  | VERDICT: the arm main 870cf1f259 introduced 1 NEW failure(s):
  |   + SidebarTreeReloadTests.swift:189:9

kept: /Volumes/ANAN/Engineering/wenshu/.worktrees/t_6e076548/.scratch/probe-worktrees (re-runs of the same arms reuse it warm)

wall: 103.8s
machine at exit: loadavg1/5/15=3.80,5.27,6.34
count: arm tip fe8eb2fad5 red 0 of 10 trial(s), 0 site(s) in its set
count: arm main 870cf1f259 red 4 of 10 trial(s), 1 site(s) in its set
exit: 0
```

`--selftest` runs the probe's own classification on fixtures with no build and
no arm (16 cases, exit 0), including the case that a run whose summary says
`passed` but whose exit code is nonzero is counted RED, never green, and the case
that a timed-out trial is counted as no reading at all rather than as a green.

## `outline_bridge_probe.swift` — the outline view's own answers, measured before the tree was rewritten

```bash
swift Tools/wenshu-devtool/probes/outline_bridge_probe.swift
```

What it measures, on Apple's own control (= the control the HIG names for a macOS
hierarchy), in a window at `(-20000, -20000)` (= offscreen, = the operator's screen is
never taken):

- the rows the outline draws and **the level each row sits at** (= a child under its
  parent, = and not a row of its own);
- `expandItem` opening **the path** to a row (= the ancestors first, = because a row
  under a closed row is not a row of the outline at all);
- the expansion state persisted through the SDK's own pair (`persistentObjectForItem:`
  and `itemForPersistentObject:`);
- a clicked row carrying **its own identity** (= the selection).

Why it exists: the decision was Apple's to make. The HIG names `NSOutlineView` and
`OutlineGroup` for a macOS hierarchy, and SwiftUI's `OutlineGroup` carries **no**
expansion state (= its subgroup IS a `DisclosureGroup`), = so the app's own open rows
(= the persisted ones, = the ones a reveal opens) could live nowhere else. The probe
answers the four questions the rewrite rested on, before the rewrite was written.
