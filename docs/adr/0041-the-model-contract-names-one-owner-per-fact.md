# ADR-0041: The model contract names one owner per fact

## Status

Accepted (2026-12-05).

## Context

The project holds its state in two persistence systems: = a file tier (= the user's
documents under the `.ws` library) = and a SwiftData store (= the app's own state). =
`AGENTS.md` section 4's heading reads "Persistence (SwiftData canonical)", = and
nothing in the tree says which of the two owns which fact.

The measurements say the heading is half true. = No production code passes a
`modelContainer:` to any `FileSystem*Store`, = so every `guard let context =
modelContext` branch inside those stores is unreachable, = and the four `@Model`
classes they would have written hold no rows. = On the operator's own library the
warehouse store holds rows in 4 tables and 0 rows in the other 17, = including every
table a book document would live in.

So the truth about a book is in files, = and the truth about a conversation is in rows,
= and no document says so. = Three further defects share that root:

1. The comments in the tree still describe the SwiftData arrangement
   (`FileSystemChapterStore.swift:14-15` says the chapter path was REMOVED into
   `WSChapter.body`, = and the same file writes that path at `:461` and `:493`; =
   `WSBody.swift:21-23` says `WSBody` is the on-disk SSOT; = `WSReference.swift:11-13`
   says the body "replaces the per-layer .md file on disk").
2. A file that contradicts itself cannot be checked by a reader, = because a reader
   has to decide what a file "means" before it can check anything.
3. The chapter family has no arbitration at all. = Four writers reach the chapter
   body, = and they land on THREE paths: = the `book_edit_chapter` tool and the store
   write `<book>/chapters/<uuid>.md`, = the `book_chapter` tool writes
   `<book>/drafts/<uuid>.md` (= it always drafts, = and it refuses a chapter that
   already lives in `chapters/`), = and the user's own editor save lands on a THIRD
   path (= the editor's proposed path drops the `books/<bookId>` segment). = So the
   `drafts/` tier is its own fact, = with its own body and index, = and a reader who
   follows only `chapters/` misses every body the agent wrote.

The reference family already has the right shape (= a truth file, = a same-layer
mirror, = an owner-and-hash sidecar, = and a guard that reads the sidecar before
writing), = and `docs/agents/2026-11-07-the-second-writer-rule.md` records why it
exists. = The other families do not, = and the reference family's rule cannot be
applied to them by reading their comments, = because their comments describe a
different arrangement than the one that runs.

## Decision

**The model contract is one document, = and it is the project's own answer to seven
questions: = who owns a fact, = where the truth is, = what names a fact, = what the
user and the agents may each do, = who arbitrates a conflict, = which layers are
projections, = and which model declarations survive in production.**

### The contract lives in its own file, = and it carries measurements

`docs/model-contract.md` is the SSOT for the model's semantics. = Every cell in it was
measured on a named tree, = and the four layers it uses for model liveness (= declared,
= constructed, = reachable, = populated) exist because a single label cannot tell those
apart: = a class can be in the schema, = have a constructor, = and hold no rows on the
user's disk, = and each of those is a different claim.

### A sweep holds the contract against the tree

`Tests/WenshuAppTests/Core/ModelContractTests.swift` reads the tree and fails when:

1. the truth-writer candidate set (= the 22 files the contract's writer table names)
   differs from what the tree shows.
2. a retired phrase appears in any production source.
3. a class's declared liveness layer differs from what the tree shows.

**The sweep reads the TREE, = not a copy of itself.** = A sweep that compares the
contract's own table to itself is a green light that measures nothing.

### The detector is about WRITE CALLS, = not about path literals

A file qualifies as a truth writer when its comment-masked source calls a write API
and carries a truth-path literal. = The anchor is deliberately coarse (= a file-level
literal), = and the contract's role column makes that coarseness visible: = a
designated writer, = a user writer, = an agent writer, = an import writer, = a
migration writer, = a bootstrap writer, = or an export writer.

**A path-literal sweep would be the wrong gate.** = It would charge every reader and
every helper that names a truth path, = and it would miss a writer that receives its
path as a parameter. = The defect this contract fixes is not spelling; = it is that
nobody could say who owns a fact.

### The retired claims are retracted, = and the conflict with `AGENTS.md` is reported

The false comments are corrected in place, = each replacement naming the file tier and
where the bytes live. = `AGENTS.md` section 4's heading is NOT edited (= section 10.1 =
boss OOB only), = so the conflict is reported to the boss instead.

### The four remaining defects get their own tickets

The contract names them, = and the tickets carry the fixes:

| defect | ticket |
| --- | --- |
| the writer's role does not reach the write path | issue 002 |
| the chapter family has no owner-and-hash guard | issue 003 |
| the schema over-declares 7 classes that hold no rows | issue 004 |
| the editor's chapter save lands beside the shelf, = not in the book | reported to the boss (= it is a path divergence, = not a write-authority gap) |

## Consequences

- **The tree can now be checked against its own model.** = A new writer shows up in
  the sweep; = a retired claim shows up in the sweep; = a schema class that gains a
  reachable constructor shows up in the sweep.
- **The two persistence systems are named, = not implied.** = A reader who asks
  "where does this live" gets a table, = and the table says which tier owns it.
- **The reference family's rule is now the template, = and not an accident.** = The
  contract says why it works (= an owner and a hash beside the fact, = and no clock),
  = and issue 003 copies that shape onto the chapter family.
- **The contract is a document, = and a document can be wrong.** = So it carries
  measurements with their method, = and the sweep holds the parts of it that the tree
  can decide. = The parts the tree cannot decide (= the arbitration gaps) are marked
  as gaps, = and they are the tickets.
- **`AGENTS.md` stays as it is until the boss says otherwise.** = The contract is the
  authority its section 4 heading is read against, = and the conflict is on the table.

## Alternatives considered

- **Rewrite `AGENTS.md` section 4's heading.** = Rejected: = section 10.1 makes
  `AGENTS.md` editable only by boss OOB, = and this ticket has no such ruling. = The
  conflict is reported instead.
- **Put the contract in `AGENTS.md`.** = Rejected: = `AGENTS.md` is a rules file (= one
  to three lines per rule), = and this is a measurement-bearing table document. =
  `docs/agents/domain.md` gives the domain glossary and the ADRs distinct jobs.
- **Delete the seven shell classes first.** = Rejected as the first move: = the
  contract's own table has to name what is live before anything is deleted, = or the
  deletion has no baseline. = Issue 004 carries it, = after this one.
- **Make the sweep a path-literal check.** = Rejected: = it charges readers and
  helpers, = and it misses a writer whose path arrives as a parameter.
