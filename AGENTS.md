---
name: wenshu-agents
description: Wenshu SSOT hard rules + project baseline. Load on every wenshu turn.
version: 3.2.0
license: MIT
platforms: [macos]
metadata:
  hermes:
    tags: [wenshu, ssot, hard-rule]
    default_on: true
    category: policy
    note: "SSOT. English-only. 1-3 lines per rule. No narrative."
related_skills: [wenshu-pocock-workflow, wenshu-parallel-dev, wenshu-apple-api-first]
---

# AGENTS.md — Wenshu SSOT

SSOT for every contributor and agent on /Volumes/ANAN/Engineering/wenshu.

## §0 Load order (read on every wenshu turn)

> Order matters. Skip = silent drift.

1. AGENTS.md (this file) — 10 sections of project SSOT (reached via the .hermes.md pointer; see 1.9).
2. ~/.hermes/shared/wenshu-skills/wenshu-pocock-workflow/SKILL.md — workflow entry.
3. ~/.hermes/shared/wenshu-skills/wenshu-pocock-workflow/references/wenshu-swift-standards.md — Swift standards.
4. .scratch/<date>-<topic>/spec.md if a ticket is open (= the plan of record: the four canonical sections, and its `issues/` set = the tickets cut from it).
5. OOB.md if any rule references (see OOB.md #YYYY-MM-DD).

## §1 Hard rules (project-wide, non-negotiable)

> The rules with a machine gate block the commit. A rule whose cell says Manual has no gate.

| #   | Rule | Enforcement |
| --- | ---- | ----------- |
| 1.1 | English-only in code, comments, commits, prompts, all .md. No CJK characters. Exempt: CJK that IS the data (= a user-facing string, a localization catalog's value, a test fixture that must read like the user's own Chinese text, a probe's label (= the literal the probe draws, not a comment that names it)), and the boss's quoted words inside `OOB.md` (= that file's whole purpose). Never exempt: prose a writer chose (= a comment, a commit message, a doc's own sentence). | CI lint-commits job (no CJK in the subject); the xianxia family by commit_filter.py + SwiftLint. Comment-level CJK: `Tools/wenshu-devtool/comment_lineage.py` (= the ONE judge, and the pre-review gate runs it). |
| 1.2 | Sole address for the user = "老板". No other forms. | Manual. commit_filter.py permits the project literals (老板 / 文枢 / 拍 / 拍板 / ※). |
| 1.3 | Forbidden hedges (replace with yes/no/yes-yes): 可 / 应当 / 或许 / 可能 / 应该 / 建议 / 考虑 / 试图 / 尽量 / 大概 / 也许 / 或 / 任意 / 大概率 / 通常 / 一般来说. | Manual (= no machine gate). |
| 1.4 | Forbidden xianxia vocabulary (replace with 修 / 改 / fix / 替换 / 调整): 修真 / 渡劫 / 筑基 / 返虚 / 结丹 / 金丹 / 元婴 / 飞升 / 天劫 / 雷劫 / 心魔 / 魔障. | commit_filter.py (pre-commit + commit-msg + pre-push hooks in .git/hooks/) + .swiftlint.yml xianxia_forbidden_vocab (severity error) + CI Pollution check. |
| 1.5 | Comment policy: engineering intent only. Forbidden: boss directive text, ticket IDs, Q-numbers, version narratives, phase numbering, refactor history, ticket lineage. Carve-out: the tree's own review machinery (= `Tools/wenshu-devtool/` and `Scripts/`) = where the card and the round that built a gate ARE its engineering intent (= a gate whose provenance is stripped cannot be audited). The ban holds in full under `Sources/` and `Tests/`. The carve-out does not reach `Tools/wenshu-devtool/probes/`, and 1.1's ban is never carved out. | `Tools/wenshu-devtool/comment_lineage.py --base <sha>` (= the judge over the comment lines the window adds; `pre_review_gate.py` runs it; arms in `tests/comment_lineage_arms.txt`) |
| 1.6 | OOB references in code: only (see OOB.md #YYYY-MM-DD). Never directive text inline. | `Tools/wenshu-devtool/comment_lineage.py --base <sha>` (= the form AND a citation naming a date the register carries no row for; the census prints from `Tools/wenshu-devtool/citation_inventory.py`) |
| 1.7 | NFI registration: every extracted or added file MUST be registered in `docs/agents/nfi.md` with parent ref + LOC + content tag. Discoverable < 5s by name. Register a new row there, not here. | Manual. |
| 1.8 | High information density. One line per argument. No narrative paragraphs. | Manual; shape = to-spec. |
| 1.9 | Load chain: .hermes.md at the repo root is the file Hermes injects (it wins over AGENTS.md) and points here + at the skill chain. A skill body loads on demand via skill_view; only its description is injected. | .hermes.md. `skills.auto_load` in config.yaml injects a body; a frontmatter `default_on` does not. |
| 1.10 | One ticket = one commit + one atomic verification + one 4-section spec + one dual-axis dispatch + one P0 fix + one verify round + merge gate. | Tools/wenshu-devtool/ticket_tier.py; Scripts/merge-preflight.sh. |
| 1.11 | The NFI registry = `docs/agents/nfi.md`, append-only; `merge=nfi-registry` in .gitattributes merges two cards' rows at the key level. | docs/agents/nfi.md. |
| 1.12 | One developer: pocock finds and writes the code in its own session and worktree, and creates NO board card for the work. After the commit, ONE review card goes to `wenshu-review`. | wenshu-parallel-dev |
| 1.13 | Difficulty tier: the review card carries a tier (`[T1]` / `[T2]` / `[T3]`), DERIVED by `ticket_tier.py`, never hand-set. The tier sets the runtime cap, retry budget, gate width and body budget. A REVIEW-lane card answers to that lane's floor (5400s), not its cap. | ticket_tier.py; ticket-tiers.md. |
| 1.14 | Independent review: the card IS the review. Its body names the sha and the gates; the reviewer ends with the verdict field (7.9), or `"changes_requested"` after a comment. NOT `kanban_request_changes` (= the board refuses it for a reviewer-owned card). The reviewer is never the implementer. The verdict attaches to the CHANGE, not the commit id (= the sha, or the same edit after a rebase), so landings never void each other's. THE REVIEWER DOES NOT DISPATCH AN IMPLEMENTER CARD: a `changes_requested` verdict IS the hand-off (= the board's `dispatch_profiles` do not include the implementer, = = so a card addressed to the implementer is never spawned = = and it waits forever). = = pocock reads the verdict and REWORKS IT (= = a review finding about the requirement's OWN diff is the requirement not being done right = = and that is inside the scope = = rule 1.16), = = fixes it, = = commits, = = and creates ONE new review card naming the NEW sha. | review_gate.py; merge-preflight.sh. |
| 1.15 | Evidence before code: a card that reads names its read list, stop condition, forbidden lookups and deliverable in an `## EVIDENCE BUDGET` section, and its write order in `## WHAT TO BUILD`. `ready` means executable. | Tools/wenshu-devtool/effort_budget_gate.py (the gate is 7.11). |
| 1.16 | Scope discipline: one requirement = one scope, and the session STOPS at that scope's edge. It never expands the scope on its own (= no adjacent cleanup, no "while I was in there", no tree-wide sweep of the same defect). An expansion that is REQUIRED to ship the requirement (= a gate its own diff trips, = a defect its own change introduces, = a measurement its own claim rests on) is REPORTED to the boss BEFORE it is built (= what it is, = why the requirement cannot ship without it, = its cost), and it gets its own line in the landing table, never folded into the requirement's verdict. An expansion that is merely USEFUL is NOT built: it is proposed in the report, and the boss decides. A REWORK is NOT an expansion: = = a review finding about the requirement's OWN diff is the requirement not being done right, = = so fixing it and re-reviewing it are inside the scope, = = and the session does them without asking. The test is CAUSAL, not topical: "the requirement fails without it" is the test; "it is the same file" is adjacency, and adjacency is not a mandate. | Manual. |
| 1.17 | Apple's official answer comes first: before designing or implementing any behaviour, the answer to "how does Apple do this" is read from Apple's own source, not from a paraphrase of it (= the installed SDK for the symbol, the HIG article for the behaviour; = the HIG page URL is a JavaScript shell, so the articles are fetched as JSON: `https://developer.apple.com/tutorials/data/design/human-interface-guidelines/<slug>.json` for English and `https://developer.apple.com/tutorials/data/cn/design/human-interface-guidelines/<slug>.json` for Chinese (the `/cn/` segment sits between `/tutorials/data/` and `/design/`, not after the host name)). When Apple ships no answer, that IS the finding: the number is the app's own decision and is recorded as ours. A paraphrase of Apple is not a source. | apple-hig-lookup skill; OOB.md #2026-11-13. |
| 1.18 | The operator's screen is not the development loop's workspace: = a verification run renders OFF the screen (= a test process over an offscreen window, = or the real app whose window frame is moved to (-20000, -20000) in the preferences domain, = with the boss's preferences backed up and restored). = The screen is taken only when the boss asks to ACCEPT. = A run that pops a window (or a probe, or a helper app) on his screen while he works is a process defect. = ⚠ A run that changed the app's STATE (the open rows, = the selection) restores it, = or the next launch draws a different tree. = ⚠ An offscreen run that does not reproduce the defect is not a green light (= it is a measurement that says nothing): = it is reported as "not reproduced offscreen". | Manual. Recipe = the skill `wenshu-visual-measurement` (references/offscreen-verification.md). |

## §2 Stack baseline

> Lock these. New framework requires a boss ruling.

| #   | Fact | Reference |
| --- | ---- | --------- |
| 2.1 | Stack: Swift / SwiftUI / Observation (@Observable) / SwiftData / Swift Concurrency. | Apple stack exclusive. |
| 2.2 | NO CoreData. NO SQLite (SwiftData only). NO external AI platform SDK. NO monorepo. NO npm. NO Python in the app target. NO Rust. NO Tauri. NO Vue. | Package.swift (tools-version 6.4); Sources/ imports = Apple frameworks + 4 approved upstreams. |
| 2.3 | macOS-only app. iPad/iPhone = the client, in this repo. | Boss ruling 8/18, 10/28. |
| 2.4 | Swift 6 strict concurrency. @MainActor for UI. actor for background. Sendable for cross-isolation. | wenshu-swift-standards.md §4; ADR-0027 (each @unchecked Sendable justified; its count is its census at its date). |
| 2.5 | LLM connector: 14 slugs = 13 built-in + custom (anthropic / openai-codex / gemini / deepseek / ollama / openrouter / minimax / minimax-cn / nous / copilot / copilot-acp / xai-oauth / stepfun / custom). BYOK, no default. | Connector/BuiltInProviders.swift. |
| 2.6 | LLM key storage: macOS Keychain via ProviderKeychain, AND a plaintext mirror at `~/Library/Application Support/com.wenshu.app/provider-keys.json` (mode 0600, outside the .ws). Normally every write hits BOTH stores and the toggle picks the read primary; the debug no-keychain override writes the file only. NEVER inside the .ws. | MirroredKeychainStore.swift |
| 2.7 | Project format: .ws package (single-process, per-user local). | §3. |
| 2.8 | Tests: Swift Testing (`import Testing`). Legacy XCTest files stay; add none. | Tests/. |
| 2.9 | Version: three digits, middle = phase, third = hotfix. | Boss ruling. |
| 2.10 | Project root: /Volumes/ANAN/Engineering/wenshu/. | Canonical. |

## §3 .ws library model

> One user = one library. Default root = ~/Documents/wenshu.

| #   | Fact | Reference |
| --- | ---- | --------- |
| 3.1 | First launch opens a `.fileImporter` restricted to the .ws package type (NEVER a raw NSOpenPanel modal). A picked folder with no Info.plist is created as a .ws by that importer. | Sources/WenshuApp/Shared/UI/LibraryRootView.swift. |
| 3.2 | The choice is persisted as a bookmark (`url.bookmarkData`), with `.withSecurityScope` in sandboxed builds only. NOT a raw path string. NOT a UserDefaults string. | Sources/WenshuApp/Features/Library/Store/LibraryBookmark.swift (key `wenshu.libraryBookmark`). |
| 3.3 | CFBundlePackageType = WSPC for .ws packages. | Features/Library/Service/LibraryBootstrapper.swift; LibraryMigrator.swift. |
| 3.4 | The legacy UserDefaults key `wenshu.libraryPath` is dropped once at launch; the bookmark is the sole persistence and `ActiveLibrary.path` is the only accessor. | Sources/WenshuApp/App/WenshuAppDelegate.swift. |
| 3.5 | Switching library posts `com.wenshu.library.didChange`; the next read resolves the new library. | Sources/WenshuApp/App/AppNotifications.swift. |
| 3.6 | Per-book structure: shelves/<shelf-uuid>/books/<book-uuid>/ with 7 standard folders (world / characters / outlines / chapters / drafts / ideas / sessions). Per-book JSON at the book-dir root: book / chapters / entities / outlines / kanban / todo / drafts. shelf.json per shelf; reference-library/library.json. | BookFolderCatalog.swift |
| 3.7 | Reference-library: ONE instance per .ws at reference-library/, with 2 layers (raw / entities) plus library.json metadata. The user CAN rename and delete individual references (the library root is not user-deletable). | Features/Library/Model/Reference.swift; FileSystemReferenceStore.swift; AppleSidebarView.swift. |

## §4 Persistence (two tiers)

> Two tiers, one owner per fact. SwiftData holds the APP's own state; the FILE tier holds the USER's documents.

| #   | Fact | Reference |
| --- | ---- | --------- |
| 4.1 | Two accessors, one container: `WSPersistenceContainer.shared` (Application Support, lazily built) and `WSPersistenceContainer.current` (the warehouse container when one is active, else `shared`). New callers use `current`. | Sources/WenshuData/Sources/WenshuData/Container.swift. |
| 4.2 | 21 @Model classes in Schema([...]), grouped across WS*.swift files (not one class per file). | Sources/WenshuData/Sources/WenshuData/Container.swift. |
| 4.3 | 7 domain repositories (memory / chat / todo / kanban / link / providerKey / preference) wrap 10 of the 21 models. Each exposes a `.shared` singleton; WSRepositoryContainer bundles all 7. The other 11 are NOT read off the container in production: 3 (WSBook / WSBookShelf / WSCardCover) have no production constructor at all, and 4 (WSChapter / WSEntity / WSBody / WSReference) are constructed only inside a `guard let context = modelContext` branch, = = so 7 of the 21 schema classes are shell rows. | Sources/WenshuData/Sources/WenshuData/Repositories/WSRepositoryContainer.swift; docs/model-contract.md section 6. |
| 4.4 | Migration: ModelsSchemaV1 (VersionedSchema). Additive changes need no plan; a non-additive one (rename, type change, cardinality flip) requires a declared next version. | Sources/WenshuData/Sources/WenshuData/ModelsSchema.swift. |
| 4.5 | Cross-isolation Sendable: @Model classes Sendable by SwiftData inference. Background writes via ModelActor or @MainActor repos, never a detached task on the context. | wenshu-swift-standards.md §4. |
| 4.6 | Search: the app's own corpus answers (`ReferenceLibrarySearch.search` + `TokenOverlapRanking`), and the retrieval-quality harness measures those functions (it CALLS them, = it does not re-declare them). The system index is written, not read: its entry carries title + contentDescription + textContent + keywords, and the question reaches it as a question (`CSUserQuery`). NO GRDB / NO FTS5. | Features/Library/Service/CSSearchableIndexSearch.swift, Features/Library/Service/ReferenceLibrarySearch.swift. |
| 4.7 | TWO TIERS, one owner per fact. The app's own state (chat / memory / todo / kanban / link / preferences / provider keys / the layout tree) lives in SwiftData rows; the USER's documents (a book / its chapters / its entities / its references / their bodies) live in FILES under the .ws library. `docs/model-contract.md` names which fact has which owner and is the SSOT for that map; `docs/library-layout.md` is the SSOT for the paths. | docs/model-contract.md; docs/library-layout.md. |

## §5 Third-party library policy

> Default = Apple stack exclusive. Exceptions require a 4-gate pass.

| #   | Fact | Reference |
| --- | ---- | --------- |
| 5.1 | Default: Apple stack only. Sources/ imports only Apple frameworks, the 4 approved upstreams (5.4), and the local packages WenshuAgent / WenshuData. | Package.swift; manual review. |
| 5.2 | Third-party exceptions need ALL 4: (a) >=100 stars, (b) commit <=12 months, (c) MIT/Apache/BSD/PD, (d) macOS-supported. | Boss ruling 8/27 (OOB.md). |
| 5.3 | Icons = SF Symbols 6 (built-in, zero SPM). NEVER lucide-swift. SFIcon / IconColor / IconStyle live in the one icon factory. | Sources/WenshuApp/Shared/UI/IconStyles.swift. |
| 5.4 | Approved deps (= upstreams.json, regenerated by upstreams-scan.py): swift-markdown-engine 0.13.x (Apache-2.0, = VENDORED at `Vendor/MarkdownEngine` = upstream `d1421012`), HighlighterSwift 3.1.0 (MIT), EventSource 1.5.1 (MIT). Test-only: ViewInspector 0.10.3 (MIT). | upstreams.json; Tools/wenshu-devtool/upstreams-scan.py. |
| 5.5 | New dep: 1-page rationale + the 4 gates in 5.2 + a boss ruling. Then upstreams-scan.py regenerates upstreams.json. | OOB.md. |

## §6 Project structure (canonical target)

> One feature = one self-contained folder. Apple Backyard Birds template.

| #   | Fact | Reference |
| --- | ---- | --------- |
| 6.1 | Sources/ = 3 SwiftPM targets: WenshuApp/ (executable: App/ + Features/<Name>/ + Shared/), plus 2 local path packages WenshuData/ (store) and WenshuAgent/ (agent runtime). | Package.swift |
| 6.2 | A feature folder uses up to 4 slots: Model/ + Service/ + Store/ + View/. A feature carries only the slots it needs (Kanban = no Store/, Outline = no Service/ or Store/). The 5-slot form in the standards doc is DEFERRED (ADR-0025). | Sources/WenshuApp/Features |
| 6.3 | A migration arc (>=5 tickets) renames top-level dirs feature-by-feature, one feature + one commit per ticket. | universal-pocock-workflow. |
| 6.4 | Cross-feature code lives in Sources/WenshuApp/Shared/<Name>/ (inside the app package). The package boundary is the 3 local targets, not a Shared package. | Shared/. |
| 6.5 | File naming suffix by role: <Xxx>View / <Xxx>Ops / <Xxx>Service / <Xxx>State .swift. One concern per file. | wenshu-swift-standards.md §1.2. |
| 6.6 | File size cap: 600 LOC per .swift file (= `Vendor/` = upstream's tree, = the ONLY exemption, = so `Tests/` and the probes under `Tools/` are inside the cap). Exceed = split BY CONCERN (one subject per file; never a line-count slice = a `Part1`/`Part2` pair names no seam), and register the split in the NFI (1.7). Gated per change: `ci_change_gate.py --check loc-cap` (= a ratchet, = the gate's own count: a change that SHRINKS an over-cap file lands, = one that grows it does not). The 9 production files ADR-0025 deferred are all split (= 0 over the cap under `Sources/`); the files still over it are under `Tests/` and `Tools/wenshu-devtool/probes/`, = measured 2026-11-21, = and they are the backlog. | wenshu-swift-standards.md §1.2; `Tools/wenshu-devtool/ci_change_gate.py`. |
| 6.7 | One import block per file. Alphabetical. No unused imports. | wenshu-swift-standards.md §1.1. |
| 6.8 | Root tree: visible dirs (Board / Mobile / Scripts / Sources / Tests / Tools / Vendor / build / docs) + visible files (AGENTS.md / OOB.md / Package.swift / ...). .worktrees/ = card worktrees. | Measured 2026-10-29. |
| 6.9 | Single-purpose rule. Any dir with exactly 1 file and 0 dependents = deletion candidate (= .scratch/ specs; = docs/agents/ per-role docs; = docs/adr/ per-decision docs). The 3 hidden tooling dirs (.claude/ .git-hooks/ .hermes/) hold one entry each. | Boss OOB 2026-10-16. |
| 6.10 | Top-level purpose map. Board/ = the card-board client (= its own SwiftPM package, = consumes `Sources/WenshuData` as a local path package, = the desktop app is not a dependency of it). Sources/ = Swift targets (canonical). Vendor/ = the vendored markdown engine (= upstream's tree, = ours to change). Tests/ = Swift test target. Scripts/ = shell + python helpers. Tools/wenshu-devtool/ = gates + probes. build/ = swift build output (.gitignored). docs/ = adr/ + agents/. | Boss OOB 2026-10-16. |

## §7 Verification & quality gates

> Two classes. §7.1-§7.10 gate a landed diff. §7.11-§7.12 fire before the code exists.

### Merge-blocking gates (the diff must pass all ten)

| #   | Gate | Reference |
| --- | ---- | --------- |
| 7.1 | swift build exits 0. | Scripts/build-app.sh; CI |
| 7.2 | swift test exits 0. No skipped test without // TODO + tracker id. | CI (swift test). |
| 7.3 | 9-grep design sweep (the greps are listed in the reference). Each must return 0 on the changed view files. Enforced by 22 sweep suites in Tests/WenshuAppTests/UI/DesignSystem (swift test), never by the pre-commit hook. | wenshu-pocock-workflow/references/v3.0-design-system-rule.md |
| 7.4 | Dual-axis audit: Standards axis (code-review + codebase-design) + Spec axis (.scratch/<date>-<topic>/spec.md). Both read-only, parallel. **⇒ ⇒ ⇒ AND THE AUDIT IS CARRIED BY THE CARD AND THE BATTERY, = = NOT BY A SECOND READING OF THE TREE. = = = MEASURED (the review lane's and the implementer's own logs, = = all four rotations each, = = and the board's 1169 review cards): the two delegations NEVER RAN (= = 0 `delegate_task` calls, = = 0 `code-review` / `codebase-design` loads, = = on either lane); = = and 0 of the 1169 cards names both axes. = = So the axis this row names is not what the house measures today, = = and the rule that says a card MUST carry it is a rule nobody executes. = = = ⇒ ⇒ ⇒ THE EFFECT THE ROW INTENDS IS ALREADY PAID FOR, = = = twice over, = = = and by the two things that DO run: = = = (1) the SPEC axis = = = the card's own acceptance clauses (= = `## ACCEPTANCE` and the numbered claims under `## WHY`), = = = which the reviewer ticks against a named source; = = = (2) the STANDARDS axis = = = the house's gates, = = = which the battery runs on the tree under review (= = `gate.py card`). = = = ⇒ ⇒ ⇒ SO A NEW REVIEW CARD DOES NOT DISPATCH TWO READ-ONLY CHILDREN: = = = it carries its acceptance clauses (= = the spec axis) = = = and it names the battery command (= = the standards axis), = = = and the reviewer reads the diff against the card and reads the battery's verdicts. = = = ⇒ ⇒ ⇒ AND A REVIEWER WHO WANTS A SECOND PAIR OF EYES DISPATCHES ONE child, = = = with a lens the round has not used yet (= = the round-1 lens is the diff, = = the round-2 lens is the execution, = = the round-3+ lens is the contract); = = = two identical children produce correlated verdicts (= = the same finding twice) = = = and cost two sessions to say it once. | docs/agents/parallel-development.md; wenshu-parallel-dev; gate.py |
| 7.5 | CJK comment audit: zero new CJK in a comment or a commit message of a modified file (= the 1.1 data exemption applies = CJK that IS the data is not a violation). The comment-level gate SHIPS: `comment_lineage.py` is the ONE judge of the rule (= one reader, one window, one character class, one whitelist) and `pre_review_gate.py` calls it. The severity axis is the CJK axis (= `P0` = the row carries a CJK character, `P1` = it does not); the BLOCKING decision is a second, orthogonal axis (= authorship: this branch wrote the line, or it only carried it), so a line the author did not write is reported and does not block. | comment_lineage.py; pre_review_gate.py; arms in `tests/comment_lineage_arms.txt` |
| 7.6 | No dead code. | verify-dead.py. |
| 7.7 | UI-touching ticket: the boss looks at the running build in person. A screenshot is evidence only when asked. The worker's GUI drive = the `computer_use` tool in background delivery: never synthetic events, never the user's cursor or foreground. | wenshu_devtool.py. |
| 7.8 | Commit hygiene: 1 commit per ticket, conventional prefix, English subject, body explains WHY. | CI lint-commits job (prefix + no CJK in the subject); commit_filter.py commit-msg hook. |
| 7.9 | The verdict field: the REVIEWER ends with `kanban_complete(metadata={"review_outcome": "approved"})` = the field the gate reads, so a verdict in the summary alone is NO verdict. | review_gate.py. |
| 7.10 | Named narrow gate: a card's body names the filtered suite that owns each file it writes, as a `swift test --filter <Suite>` command (a card with no Swift code names its own gate command). A T1/T2 card never asks for the whole suite. Naming no gate is a defect. The card's gate is read by ONE reader (`card_gate_command.py`), so the width gate and the pre-review gate cannot answer differently about the same card (= a card that NAMES a gate is a card the pre-review gate can run; = = the width gate's third credit, = = a card that calls its gate narrow in WORDS, = = names no suite, = = and the pre-review gate does not run it). **AND THE HOUSE'S GATES RUN ONCE: a card names the house's gates ONCE (= `gate.py card`), and a card that lists a house instrument (= `ci_change_gate.py`, = = `comment_lineage.py`, = = `nfi-loc-check.py`, = = `verify-dead.py`, = = `pre_review_gate.py`) as its own gate asks for a SECOND run of a measurement the battery already made.** MEASURED (the board's last 1169 review cards, and the review lane's own tool calls over 270 review sessions): 68% of the cards named a house instrument the battery already runs (= 1887 duplicate invocations), and 963 of the lane's 4213 gate-bearing calls (= 22%) were EXACT duplicates, = = of which 297 sat on top of a battery run the same session had already done. = = The effect does not change (= the same twelve measurements, = = the same verdicts); = = the cost does (= a replay over those cards: 3829 separate gate invocations became 1014, = = 73% fewer, = = with zero measurements lost). = = The duplicate is REPORTED (= `gate_width_gate.py`), never blocked, = = because the cards already on the board wrote it that way. | gate_width_gate.py; card_gate_command.py; pre_review_gate.py; gate.py |

### Intake and dispatch gates (they fire before the code exists)

| #   | Gate | Reference |
| --- | ---- | --------- |
| 7.11 | Evidence budget: this gate checks rule 1.15's four lines AND the order shape (line-numbered seams, one writer per file) before a worker starts. A card that reads without a budget is a defect. | effort_budget_gate.py |
| 7.12 | Fan-out budget: a card that opens sub-agents names disjoint scopes, one writer per file, and the parent's total call ceiling. Duplicate scopes, duplicate goals and cold-cache children are reported: Hermes does not dedupe or set a parent budget, so the card must. | session_effort_audit |
| 7.13 | Host slots: `kanban.max_in_progress` counts running cards across EVERY board, so one busy board starves the others. An undispatched ready card is usually this cap, not a quota wall; a full host drains by itself, so never reclaim a live worker to make room. |
| 7.14 | Plan of record: a card that names a scope has a plan (= a spec with the four canonical sections + an `issues/` set of tickets + that set's index file whose blocking edges resolve AND whose every row names a ticket file that exists) in the SHARED checkout, and the plan is read from there. The card contract refuses a scope with no plan. A stale index row is a defect: the closeout gate reads the ROWS, so a row naming no ticket makes the scope wait forever for a ticket that can never land. | plan_gate.py. |
| 7.15 | One writer per file: two live cards that write one file are refused before dispatch (= a path with a merge driver is the driver's call). | ownership_gate.py; wave_gate.py. |
| 7.16 | The landing moves `main` and NOTHING else: the branch is merged in the card's OWN worktree, and `main` moves by compare-and-swap against the sha it rebased onto (= a `main` that moved under the landing makes the swap fail, not overwrite the other session's landing). | Scripts/land_card.sh. |
| 7.17 | The merge driver travels with the repo: a fresh clone wires it with `Scripts/install-merge-drivers.sh` (= git and python3 only), because `.gitattributes` names a driver and `.git/config` defines it, and git does NOT report the gap. | merge_drivers.py; Scripts/install-merge-drivers.sh. |
| 7.18 | The verdict is the hand-off: the review lane states the finding in its verdict and creates NO card addressed to an implementer (= such a card is never spawned, because the board's dispatcher spawns only the review profile). | review_handoff_gate.py. |
| 7.19 | The process data is on the data disk: every path this repo's flow writes is measured against the mount table (= a `/Users/...` path can be a symlink onto the data disk, so only the mount table says where a file is), and a path on the system disk is named. | process_data_gate.py. |
| 7.20 | A deliverable gets THREE review rounds: the third round's verdict ends the loop (= `approved` / `escalate` / `block(needs_input)`), and a fourth round on the same finding is refused. = A finding that survives the verification of its own fix once means the acceptance criterion is unachievable as written: = the clause gets named and the decision goes to a human. = The cap BINDS SURVIVORS, NOT NEW FACTS: = a later round that finds a defect the fix ITSELF introduced is a new fact, = and it is charged as one. = A ROUND IS A TIP (= the distinct shas), = = not a card (= one round can carry several cards), = = and the branch alone is not the key (= one branch carried 33 cards for several deliverables). = MEASURED (the board): 3 deliverables are over the cap (= 6, = 5 and 5 rounds), and the review lane's re-review cards carry 51.4% of its wall clock. = The cap used to live only in `sdlc-review`'s prose (= where a reader may read it and a machine cannot see it), = and the board shows what that is worth: = the worst deliverable reached 12 rounds. | review_round_gate.py. |

## §8 Workflow (universal PO methodology)

> One ticket = §8.1 -> §8.10 in order. Skip = fail. §8.1 prices the card before a worker reads; §8.6 prices the fan-out before it opens.

| #   | Step | Skill |
| --- | ---- | ----- |
| 8.1 | Evidence budget (the four lines + the write order). The research happens BEFORE the card, so the card is an order. | rule 1.15; effort_budget_gate.py. |
| 8.2 | Design card: the Apple canonical API, the target shape, the stop condition. One page. | wenshu-apple-api-first. |
| 8.3 | 4-section business-language spec (business / current state / Apple canonical / after-fix). The Apple-canonical section IS the design card from 8.2. | wenshu-pocock-workflow + universal-pocock-workflow. |
| 8.4 | Code + smoke test + reproduce in pocock's own worktree, NO board card (rule 1.12). Then ONE review card for the commit. | diagnosing-bugs; wenshu-parallel-dev. |
| 8.5 | Real violation inventory (read-only): the grep inventory of the affected area, by rule. | §7.3. |
| 8.6 | Fan-out budget (disjoint scopes, one writer per file, the call ceiling). | rule 7.12; session_effort_audit.py. |
| 8.7 | Dual-axis dispatch (Standards + Spec, 2 parallel read-only sub-agents). | code-review; codebase-design. |
| 8.8 | Fix P0. | universal-pocock-workflow step 5. |
| 8.9 | Verify round over the files the fix commit touched. | universal-pocock-workflow step 6. |
| 8.10 | Merge gate (boss verdict for UI; swift build for non-UI). The review card's verdict gates the landing: `review_gate.py --card <id>` reads approved, `merge-preflight.sh <branch>` reads CLEAN, then rebase, re-run the named gates, ff-merge, push. | merge-preflight.sh. |

## §9 Reference index (NOT duplicated here)

> Link, do not restate. SSOT = this-file-row. A bare tool name = that tool under `Tools/wenshu-devtool/`; a bare skill name = its skill dir; other paths are repo-relative.

| Topic | Link |
| ----- | ---- |
| Swift standards + AI self-check | wenshu-pocock-workflow/references/wenshu-swift-standards.md |
| PO methodology | universal-pocock-workflow/SKILL.md |
| Apple HIG canonical | wenshu-apple-api-first/SKILL.md |
| Design system rule (SFIcon, DesignTokens, 9-grep sweep) | wenshu-pocock-workflow/references/v3.0-design-system-rule.md |
| Iron rules audit (41 Apple HIG + Swift rules) | wenshu-iron-rules-audit/SKILL.md |
| Visual audit | wenshu-visual-audit/SKILL.md |
| Parallel dev convention (worktree board cards) | wenshu-parallel-dev/SKILL.md |
| Nervous file index (NFI) | docs/agents/nfi.md |
| Ticket difficulty tiers | docs/agents/ticket-tiers.md |
| Devtool gates + probes | Tools/wenshu-devtool/README.md |
| OOB index (boss directives, dev-time only) | OOB.md |
| Mobile client (this repo, at Mobile/) | Mobile/AGENTS.md = the client's SSOT |
| Mobile client SSOT | Mobile/AGENTS.md |
| Domain glossary | docs/agents/domain.md |
| ADRs (0000-0033) | docs/adr/ |
| Deferred standards (6.2 only; = 6.6 left the deferral when `ci_change_gate.py --check loc-cap` became a per-change ratchet) | docs/adr/0025-*.md |
| Unchecked-Sendable audit | docs/adr/0027-*.md |

## §10 Change protocol for THIS file

> AGENTS.md is SSOT. Touch with care.

| #   | Rule |
| --- | ---- |
| 10.1 | Edit trigger = boss OOB only. Never edit during a normal ticket. |
| 10.2 | New rule = add numbered row (§1.X / §2.X / etc.). Never insert between rows. |
| 10.3 | Remove rule = delete from this file. No history. Outdated = gone. |
| 10.4 | Pre-flight before committing this file: `python3 Tools/wenshu-devtool/agents_gate.py --file AGENTS.md` exits 0. It checks the frontmatter parses, the file fits the loader's context-file cap (= the whole file, frontmatter included), every named path and skill exists, the rule ids are contiguous, and no CJK hides outside 1.2-1.4. |

> First line fact: Wenshu is a Swift / SwiftUI / SwiftData macOS app, single-process, Apple-stack exclusive.
> Last line fact: This file is SSOT for wenshu; all detail lives in §9 reference index.
