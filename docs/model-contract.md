# The model contract

> The project's own answer to seven questions: who owns a fact, where the truth is,
> what names a fact, what the user and the agents may each do, who arbitrates a
> conflict, which layers are projections, and which model declarations survive.
>
> Every cell was MEASURED on the tree at `869f781279`. = A cell that names a
> measurement names the method, = so a later reader can re-run it. = A cell that
> names a GAP says so.
>
> Companions: `docs/library-layout.md` (where things live),
> `docs/adr/0041-the-model-contract-names-one-owner-per-fact.md` (why this exists),
> `docs/adr/0004-library-domain-model.md` (the store that owns the library),
> `docs/agents/2026-11-07-the-second-writer-rule.md` (the rule the reference
> family already obeys).

## 1. The two tiers

The project has TWO persistence systems. = Neither is a fallback for the other.

| tier | what it holds | how it is written |
| --- | --- | --- |
| the FILE tier | the user's documents (= chapters, entities, outlines, references, shelf and book metadata, cover art) | `.md` and `.json` files under the library |
| the STORE tier | the app's own state (= conversations, messages, summaries, sub-agent runs, todos, memories, links, preferences, provider keys, layout, tab specs) | SwiftData, in one `ModelContainer` |

**The file tier is the book's truth. = The store tier is the app's own state.** = A
book document is a file. = A conversation is a row.

MEASURED: no production code passes a `modelContainer:` to any `FileSystem*Store`
(= the stores that own the file tier), = so every `guard let context = modelContext`
branch inside those stores is UNREACHABLE, = and the four `@Model` classes they would
have written (`WSChapter`, `WSEntity`, `WSBody`, `WSReference`) hold no rows.

MEASURED on the operator's own library: the warehouse store holds rows in 4 tables
(`ZWSCHATMESSAGE` 16, `ZWSMEMORY` 7, `ZWSTODO` 8, `ZWSSESSION` 2) and 0 rows in the
other 17, = including every table a book document would live in (`ZWSCHAPTER`,
`ZWSENTITY`, `ZWSBODY`, `ZWSREFERENCE`, `ZWSBOOK`, `ZWSBOOKSHELF`, `ZWSCARDCOVER`).

**So the heading in `AGENTS.md` section 4 that reads "Persistence (SwiftData
canonical)" is true for the conversation, the todo list, the memory, and the session
list, = and FALSE for the book, = whose bytes live in files.** = That heading is NOT
edited here (`AGENTS.md` section 10.1 = boss OOB only), = so the conflict is
REPORTED, = and this contract is the authority the heading is read against.

## 2. One owner per fact

A fact has exactly ONE owner: = the function that writes its bytes. = Every other
writer of the same bytes is a second owner, = and the tree has second owners.

| fact | canonical identity | truth path | owner (= the write) | arbitration |
| --- | --- | --- | --- | --- |
| chapter body | chapter uuid | `<book>/chapters/<uuid>.md` | `FileSystemChapterStore.writeChapterToFileSystem` (+ `saveChapterToFileSystem`) | `ChapterWriteGuard` |
| chapter index | chapter uuid | `<book>/chapters.json` | `FileSystemChapterStore.writeFileSystemIndex` | last writer wins |
| draft body | chapter uuid | `<book>/drafts/<uuid>.md` | `BookChapterActor.writeFileSystemChapter` (= the agent's `book_chapter` tool) | `ChapterWriteGuard` |
| draft index | chapter uuid | `<book>/drafts.json` | `BookChapterActor.writeFileSystemChapter` (= the agent's `book_chapter` tool) | last writer wins |
| entity body | entity raw value | `<book>/entities/<rawValue>.md` | `FileSystemEntityStore.saveEntityToFileSystem` (+ `replaceEntityToFileSystem`) | NONE = GAP |
| entity index | entity raw value | `<book>/entities.json` | `FileSystemEntityStore.writeIndexToFileSystem` | last writer wins |
| outline body | outline uuid | `<book>/outlines/<uuid>.md` | `FileSystemOutlineStore.saveOutlineToFileSystem` (+ `replaceOutlineToFileSystem`) | NONE = GAP |
| outline index | outline uuid | `<book>/outlines.json` | `FileSystemOutlineStore.writeIndexToFileSystem` | last writer wins |
| reference truth | reference uuid | `<ws>/references/<uuid>.md` | `ReferenceBodyStore.write` | `ReferenceWriteGuard` |
| reference mirror | reference uuid | `<ws>/reference-library/<layer>/<uuid>.md` | `ReferenceBodyStore.writeMirror` | the guard (= it is a projection) |
| write record | reference uuid | `<ws>/reference-library/.write-records/<uuid>.json` | `ReferenceWriteGuard.writeRecord` | the guard's own record |
| chapter write record | body file stem | `<book>/<tier>/.write-records/<stem>.json` | `ChapterWriteGuard.writeRecord` | the guard's own record |
| shelf metadata | shelf uuid | `<ws>/shelves/<shelf>/shelf.json` | `SidebarServiceMutation` (+ `BookStore+SidebarInline`, `FileSystemLibraryStore.saveShelf`) | last writer wins |
| book metadata | book uuid | `<ws>/shelves/<shelf>/books/<book>/book.json` | the shelf writers (+ `FileSystemLibraryStore.saveBook`) | last writer wins |
| library index | library | `<ws>/reference-library/library.json` | `FileSystemReferenceStore.saveMetadataToFileSystem` | last writer wins |
| cover art | card key | `<library>/assets/covers/<card-key>/cover.{heic,mp4,json}` | `CardCoverService.saveImage` (+ `saveVideo`, `writeRecord`) | last writer wins |

The reference family and the chapter family get it right: = a truth file, = a writer
sidecar, = and a guard that reads the sidecar before writing. = The entity and
outline families have none of that, = and their gap is the contract's answer to
question 5.

### The writers of the chapter body

MEASURED: the agent's write and the user's write CAN land on the same file.

| writer | path it writes | who calls it |
| --- | --- | --- |
| `EditChapterActor.writeFileSystemChapter` | `<book>/chapters/<uuid>.md` | the agent's `book_edit_chapter` tool |
| `BookChapterActor.writeFileSystemChapter` | `<book>/drafts/<uuid>.md` | the agent's `book_chapter` tool |
| `FileSystemChapterStore.writeChapterToFileSystem` | `<book>/chapters/<uuid>.md` | the store |
| `DraftPersistence.proposedPath` + `EditorActions.persist` | `<shelvesRoot>/chapters/<tab-id>.md` | the user's editor save (= a NEW document) |
| `EditorPersistence.save` | the tab's OWN document path (= `<book>/chapters/<uuid>.md` when the user opens a chapter) | the user's editor save (= an OPENED document) |

TWO file paths, one fact name (= the chapter body), and the user's write lands on
the SAME path as the agent's when the user opens the chapter in the editor. = The
`drafts/` TIER is its own fact: = a draft body is `<book>/drafts/<uuid>.md` and
its index is `<book>/drafts.json`; = the agent's `book_chapter` tool owns both,
and nothing arbitrates a draft against a promoted chapter. = A reader who follows
only `chapters/` misses every body the agent wrote.

⇒ AND THE INDEX IS A PROJECTION OF THE BODY: = the index row is written only
when the record landed, = so a row never claims a write the record does not name.
= And a body no index row describes (= an imported chapter) is arbitrated by the
same record as an indexed one, = because the record is keyed by the body's FILE.

**The contract names ONE owner per fact, = and the tree must be brought to it.** =
Issue 002 gives the reference path a writer role; = issue 003 gives the chapter family
the guard the reference family already has; = issue 004 removes the shell rows that
pretend to be a third owner.

## 3. What the user, the main agent, and a sub-agent may each do

| actor | what it may write | how it reaches the write |
| --- | --- | --- |
| the user | the chapter body and the reference truth (= through the editor), = shelf and book metadata (= through the sidebar) | the editor's own save path; = the sidebar's mutation path |
| the main agent | the chapter body (`edit_chapter`, `book_chapter`), = the entity and outline bodies (`book_entity`, `book_outline`), = the reference truth and mirror (`reference_library`), = the entity body on import | the agent's tools |
| a sub-agent | exactly the tools its role carries (= the six roles below) | the same tools, = bound by the role |

The six roles and their tools (`Sources/WenshuApp/Features/Agent/Store/SubAgentIdentity.swift`):

| role | tools |
| --- | --- |
| `researcher` | `web_search`, `reference_library` |
| `writer` | `book_chapter` |
| `analyst` | `book_outline`, `book_entity` |
| `librarian` | `reference_library`, `book_outline`, `book_entity`, `ReadFile` |
| `archivist` | none |
| `auditor` | none |

### What the tree does NOT yet carry

MEASURED, = and these are the three gaps the later issues close.

1. **The writer's role does not reach the write path.** = `TurnScope` carries a session
   id and a book id and nothing else
   (`Sources/WenshuAgent/Sources/WenshuAgent/Turn/TurnScope.swift`); = `AgentScope`
   carries the same two (`Sources/WenshuData/Sources/WenshuData/AgentScope.swift`). =
   The reference write path records an owner as `agent` or `user`
   (`ReferenceWriteRecord.Owner`), = and no role, = so two different agents writing the
   same reference are indistinguishable to the guard.
2. **A sub-agent inherits nothing.** = `SubAgentRunner.runRealSubAgent` calls
   `loop.runTurn` without binding a `TurnScope`
   (`Sources/WenshuApp/Features/Agent/Store/SubAgentRunner.swift`), = so a sub-agent's
   tool call carries neither the session nor the book.
3. **The reference tool is a shared singleton with no caller identity.** =
   `ReferenceLibraryTool.shared` and `ReferenceLibraryActor` know nothing about who
   asked, = so a write through them cannot name its writer even if a role existed.

**So today the USER and the MAIN AGENT and every SUB-AGENT are one actor to the write
path (= "an agent").** = Issue 002 gives that actor a role, = and the guard a
vocabulary that can tell two of them apart.

### What issue 002 closed (= the three gaps above)

1. **The role reaches the write path.** = `TurnScope` carries a writer's role beside
   the session and the book (`TurnScope.currentWriterRole`), = and the reference write
   path reads it at the one chokepoint every agent write passes
   (`ReferenceBodyStore.write`). = The record names it beside the owner
   (`ReferenceWriteRecord.writerRole`), = and an old record (= no role) still reads as
   it did.
2. **A sub-agent inherits the scope.** = `SubAgentRunner.runRealSubAgent` binds the
   scope around its turn (= the delegation's own session and book, = = plus its role
   slug), = so a sub-agent's tool call carries all three.
3. **The shared singleton needs no caller identity.** = The role travels on the turn's
   scope, = = and the tool executor dispatches inside the bound task (= a task group
   inherits it), = = so the actor's own object stays a singleton.

**⇒ AND THE GUARD NOW TELLS TWO AGENTS APART.** = The reference family's rule gained
one case: = a sub-agent's write that would REPLACE another agent's text is refused
(= `ReferenceStoreError.anotherAgentOwnsTheTruth`), = = and the main agent is not
refused (= it dispatched the sub-agent, = = so the sub-agent's text is its own work in
progress). = The user's write still wins over every agent, = and an ADDITIVE write
still lands (= so a second agent can extend what the first wrote).

## 4. Who arbitrates a write conflict

One family arbitrates, = and it does so with a sidecar beside the fact.

**The reference family's rule** (`Sources/WenshuApp/Features/Library/Service/ReferenceWriteGuard.swift`):

1. A write record sits beside the reference, = at
   `<ws>/reference-library/.write-records/<uuid>.json`, = and carries the owner
   (`agent` or `user`) and a hash of the body.
2. With no record, ownership is inferred: = a mirror whose NORMALIZED text equals
   the current body's normalized text reads as `agent`, = a mirror that differs reads
   as `user`, = and a missing mirror reads as `user`. = (= "normalized" = = the
   surrounding whitespace aside, = = because 5 of the library's 6 divergent pairs
   differ by a leading newline alone.)
3. An agent may write when the record says `agent` and the hash matches the current
   body, = or when the proposed body EXTENDS the current body
   (`addsTo(current:proposed:)` = = `proposed.hasPrefix(current)`).
4. The write order is guard, = then truth, = then record, = then mirror
   (`ReferenceBodyStore.write`).
5. A user write records the user and writes the mirror only when the write was
   recorded (`FileSystemReferenceStore.replaceReferenceByID`).

**Every other family has no arbitration.** = A second write wins, silently. = That is
the gap: = for the entity and outline families the contract names the owner
and the arbitration reads `NONE = GAP`.

**The chapter family's rule** (`Sources/WenshuApp/Features/Library/Service/ChapterWriteGuard.swift`):

1. A write record sits beside the chapter, = at
   `<book>/<tier>/.write-records/<body-file-stem>.json`, = and carries the owner
   (`agent` or `user`), = the agent's role, = and a hash of the body.
2. With no record, the body reads as the user's. = (= A chapter written before
   the rule existed = = no witness says otherwise, = and the user's text is the
   safe answer.)
3. An agent may write when the record says `agent` and the hash matches the
   body on disk, = or when the proposed body EXTENDS the current body
   (`addsTo(current:proposed:)` = = `proposed.hasPrefix(current)`).
4. The write order is guard, = then body, = then record, = then index. = The
   index row is written only when the record landed, = so a row never claims a
   write the record does not name.
5. A user write records the user, = and is never blocked.
6. A second agent's write is refused (= `ChapterWriteError.anotherAgentOwnsTheBody`),
   = and the main agent is not refused (= it dispatched the sub-agent).
7. A span write (= the edit tool's 1:1 patch) is refused when the body holds
   the user's text (= `ChapterWriteError.userOwnsTheBody`), = = and the
   whole-body write's additive escape does not carry over: = = a span write
   proposes one substitution inside the body, = = so it cannot say "I only
   added". = = It is also refused when the body changed under it (= `ChapterWriteError.bodyChangedUnderTheWrite`),
   = = because the write would drop what changed, = = and the body it is
   measured against is the one the RECORD names (= the last write's body), = =
   and not a caller's re-read (= a re-read taken microseconds before the write
   IS the body on the disk, = = so comparing it with the disk can never fire).
   = = A span write that lands records the AGENT (= the writer's role), = = so
   the record never claims the user owns a body that holds only an agent's
   text.

**⇒ AND THE CHAPTER FAMILY HAS NO MIRROR.** = A chapter body has one copy, =
so the record is the only witness. = The reference family has a corpus copy to
fall back on; = the chapter family reads as the user's when the record is
missing.

**And the guard's rule is about the WRITE AUTHORITY, = not the directory.** = A
chapter's directory says "published" or "staged"; = it does not say who may write. =
The reference family's owner-and-hash sidecar says exactly that, = and the chapter
family needs the same shape (= issue 003).

## 5. Which layers are projections

A projection reads the truth and may be rebuilt from it. = It is never the truth.

| layer | what it projects | how far it may drift |
| --- | --- | --- |
| the reference layer mirror (`reference-library/<layer>/<uuid>.md`) | the reference truth | it DOES drift today: = 6 of 6 reference pairs on the operator's library differ byte-wise, = and 5 of the 6 differ by a leading newline only |
| the reference layer index (`reference-library/<layer>/<layer>.json`) | the reference set | rebuilt by the store |
| `library.json` | the library's reference metadata | rebuilt by the store |
| `chapters.json`, `entities.json`, `outlines.json` | the book's document set | rebuilt by the store's index writer |
| `book.json`, `shelf.json` | the book's and the shelf's metadata | the sidebar's own state |
| the Board client | the desktop app's library | it reads the files; = it writes nothing (= its one production write is a PNG render proof) |
| the Mobile client | the desktop app's library | it reads the projection; = it writes no file |

MEASURED: the Board's only production file write is
`Board/Sources/WenshuBoardApp/RenderProof.swift` (= a render proof), = and the Mobile
client writes no file. = The desktop app is the only writer of a library, = which is
the decision `Board/docs/adr/0035-one-library-one-writer.md` records.

**And the mirror's drift is not a reader-visible defect yet:** = the read path prefers
the truth and falls back to the mirror only when the truth is ABSENT
(`ReferenceBodyStore.read`), = so a stale mirror is invisible to a reader. = **It is
still a drift**, = because the contract says the mirror projects the truth, = and a
projection that disagrees with its source has stopped projecting. = Reconciling the
five whitespace-only pairs on the operator's disk is the USER's call (= it rewrites
their documents), = so this change writes nothing there.

## 6. Which model declarations survive in production

The schema declares 14 `@Model` classes (`ModelsSchemaV2.models`). = Four layers say
whether each one lives:

| layer | the question |
| --- | --- |
| declared | is the class in the schema's model list? |
| constructed | does production code have a syntactic constructor call for it? |
| reachable | is that constructor reachable in production? |
| populated | does a real library's store hold rows for it? |

MEASURED over 652 production Swift files (= the roots `Sources/`, `Board/Sources/`,
`Mobile/Sources/`, = comment-masked, = constructor = a whole-word call `WSName(`):

| class | declared | constructed | reachable | populated |
| --- | --- | --- | --- | --- |
| `WSMemory` | yes | yes | yes | yes (= 7) |
| `WSTodo` | yes | yes | yes | yes (= 8) |
| `WSLink` | yes | yes | yes | no (= 0) |
| `WSPreference` | yes | yes | yes | no (= 0) |
| `WSProviderKey` | yes | yes | yes | no (= 0) |
| `WSSession` | yes | yes | yes | yes (= 2) |
| `WSChatMessage` | yes | yes | yes | yes (= 16) |
| `WSSummary` | yes | yes | yes | no (= 0) |
| `WSSubAgentRun` | yes | yes | yes | no (= 0) |
| `WSBook` | no (= removed in v2) | NO | no | no (= 0) |
| `WSBookShelf` | no (= removed in v2) | NO | no | no (= 0) |
| `WSChapter` | no (= removed in v2) | yes | NO | no (= 0) |
| `WSKanbanTask` | yes | yes | yes | no (= 0) |
| `WSEntity` | no (= removed in v2) | yes | NO | no (= 0) |
| `WSBody` | no (= removed in v2) | yes | NO | no (= 0) |
| `WSReference` | no (= removed in v2) | yes | NO | no (= 0) |
| `WSCardCover` | no (= removed in v2) | NO | no | no (= 0) |
| `WSLayoutTreeState` | yes | yes | yes | no (= 0) |
| `WSLayoutNode` | yes | yes | yes | no (= 0) |
| `WSPaneNode` | yes | yes | yes | no (= 0) |
| `WSTabSpec` | yes | yes | yes | no (= 0) |

The four "reachable = NO" classes are the ones whose only constructor sits inside a
`guard let context = modelContext` branch of a `FileSystem*Store`
(`FileSystemChapterStore.swift:246`, `FileSystemEntityStore.swift:143` and `:259`,
`FileSystemReferenceStore.swift:92` and `:493`). = The three "constructed = NO"
classes have no production constructor at all. = So the schema declares exactly the
classes that hold rows, = and the store tier really holds 14.

**The count a single label would have hidden:** = a "live" label cannot distinguish
"the schema names it" from "production constructs it" from "a real disk holds rows",
= and only the last one is a claim about the user's data. = Four layers, = four
answers, = and the table is the contract.

## 7. The writer table (= what the sweep holds)

The 23 production files that write a truth path, = each signed with the role it
plays. = A file that is NOT in this table does not write a truth path, = and the
sweep fails if one appears.

| file | facts it writes | role |
| --- | --- | --- |
| `Sources/WenshuApp/Features/Library/Service/FileSystemChapterStore.swift` | chapterBody, chapterIndex | designated writer |
| `Sources/WenshuApp/Features/Library/Service/FileSystemEntityStore.swift` | entityBody, entityIndex | designated writer |
| `Sources/WenshuApp/Features/Library/Service/FileSystemOutlineStore.swift` | outlineBody, outlineIndex | designated writer |
| `Sources/WenshuApp/Features/Library/Service/ReferenceBodyStore.swift` | referenceTruth, referenceMirror | designated writer |
| `Sources/WenshuApp/Features/Library/Service/ReferenceWriteGuard.swift` | writeRecord | designated writer |
| `Sources/WenshuApp/Features/Library/Service/ChapterWriteGuard.swift` | chapterWriteRecord | designated writer |
| `Sources/WenshuApp/Features/Library/Service/FileSystemLibraryStore.swift` | shelfMeta, bookMeta | designated writer |
| `Sources/WenshuApp/Features/Library/View/SidebarServiceMutation.swift` | shelfMeta, bookMeta | user writer (= the sidebar) |
| `Sources/WenshuApp/Features/Library/Store/BookStore+SidebarInline.swift` | shelfMeta, bookMeta | user writer (= the sidebar) |
| `Sources/WenshuApp/Features/Editor/Service/EditorActions.swift` | chapterBody | user writer (= the editor) |
| `Sources/WenshuApp/Features/Editor/Store/EditorPersistence.swift` | referenceTruth | user writer (= the editor) |
| `Sources/WenshuApp/Features/Agent/Service/EditChapterActor.swift` | chapterBody, chapterIndex | agent writer |
| `Sources/WenshuApp/Features/Agent/Service/ImportServiceWriters.swift` | entityBody, referenceMirror | import writer |
| `Sources/WenshuApp/Features/Agent/Service/ImportServiceCancellation.swift` | entityBody, entityIndex, referenceMirror | import rollback writer |
| `Sources/WenshuApp/Features/Library/Service/EntityMigration.swift` | entityBody | migration writer |
| `Sources/WenshuApp/Features/Library/Service/LibraryMigrator.swift` | shelfMeta, bookMeta | migration writer |
| `Sources/WenshuApp/Features/Library/Service/LibraryMigrator+HelpDoc.swift` | chapterBody, chapterIndex, outlineBody, bookMeta | migration-seed writer |
| `Sources/WenshuApp/Features/Library/Service/LibraryBootstrapper.swift` | (workspace scaffold) | bootstrap writer |
| `Sources/WenshuApp/Features/Library/Service/BookExportEngine.swift` | (export destination) | export writer |
| `Sources/WenshuApp/Features/Library/Service/ChapterExportEngine.swift` | (export destination) | export writer |
| `Sources/WenshuApp/Features/Cover/Model/CardCoverService.swift` | covers | designated writer |
| `Sources/WenshuApp/Features/Library/Service/FileSystemReferenceStore+FileSystem.swift` | libraryIndex | designated writer |
| `Sources/WenshuApp/Shared/UI/LibraryRootView.swift` | (workspace scaffold) | bootstrap writer |

**The rule the sweep applies** (= the one this table encodes):

- A file qualifies when its comment-masked source calls a write API (`AtomicFileWrite.write`,
  `.atomicWrite(`, `.write(to:`, `.write(contentsOf:`) = = and carries a truth-path
  literal (= `chapters`, `chapters.json`, `entities`, `entities.json`, `outlines`,
  `outlines.json`, `references`, `reference-library`, `.write-records`, `shelf.json`,
  `book.json`, `library.json`, `covers`).
- The detector is COARSE on purpose: = the anchor is a FILE-level literal, = so a file
  qualifies when it writes truth and mentions a truth path, = even when the two are
  unrelated facts in that file. = The role column is what makes that coarseness
  visible instead of hidden.
- A path that only READS a truth, = or a path that only appears in a comment, = does
  not qualify. = A read-shaped call (`Data(contentsOf:)`) is not a write.

**Why the tree needs this at all:** = without it, = "who owns this fact" is answered
by reading every file that mentions the path, = and the answer changes when a file is
renamed. = With it, = the owner set is a property the tree can be checked against.

## 8. The retired claims

These phrases are false, = and the sweep fails if any of them appears in a production
source.

| the false claim | the file that carries it |
| --- | --- |
| "backed by SwiftData", "Storage path (= removed)" | `Sources/WenshuApp/Features/Library/Service/FileSystemChapterStore.swift:1-15` |
| "backed by SwiftData (WSEntity + WSBody @Model classes)" | `Sources/WenshuApp/Features/Library/Service/FileSystemEntityStore.swift:1-13` |
| "backed by SwiftData" | `Sources/WenshuApp/Features/Library/Service/FileSystemReferenceStore.swift:1-7` |
| "SwiftData introduces explicit representation" | `Sources/WenshuData/Sources/WenshuData/WSChapter.swift:5-7` |
| "On-disk: WSBody is the SSOT for body content" | `Sources/WenshuData/Sources/WenshuData/WSBody.swift:19-26` |
| "body is stored in a separate WSBody row" | `Sources/WenshuData/Sources/WenshuData/WSEntity.swift:17-23` |
| "lives inline in the WSReference.body field (= replaces the per-layer .md file on disk)" | `Sources/WenshuData/Sources/WenshuData/WSReference.swift:9-13` |
| "Mirrors `books` table from WenshuWorkspace.swift" | `Sources/WenshuData/Sources/WenshuData/WSBook.swift:5` |
| "SwiftData benefits from explicit representation" | `Sources/WenshuData/Sources/WenshuData/WSBookShelf.swift:5-7` |
| "the LEGACY cover row" | `Sources/WenshuData/Sources/WenshuData/WSCardCover.swift:5-6` |
| "Persistence (SwiftData canonical)" | `AGENTS.md` section 4 heading = = **RETIRED** (the heading now reads "Persistence (two tiers)", = = and rule 4.7 names the split; = = the boss approved the edit, = = and section 10.1 makes that file the boss's alone) |

Each replacement comment states what the file tier is and where the bytes live. = No
comment may name a ticket, = a round, = a boss, = a date, = or a version.
