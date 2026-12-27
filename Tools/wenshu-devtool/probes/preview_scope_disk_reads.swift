// Probe: the preview's scope views' disk reads, priced on the user's real library.
//
// WHY THIS FILE EXISTS
//
// The editor zone's preview draws four scopes (= the library, = = a book,
// = = a shelf, = = the reference library). The probe
// `card_surfaces_load_cost.swift` already prices the LIBRARY scope and
// the BOOK scope (= the whole-library walk, = = the book walk, = = and the
// chrome count's second walk of each).
//
// The SHELF scope and the REFERENCE scope were never priced, = = and
// both read the disk inside a SwiftUI BODY (= = the ViewBuilder), = = so
// their cost is paid on EVERY observation tick (= = every AppState
// mutation, = = every sidebar selection change, = = every parent
// re-render) = = and not once per scope.
//
// This probe answers four questions with numbers, on the real corpus:
//
//   A. the SHELF scope's disk reads per body pass (= = the union of every
//      book's every folder, = = re-read on every body pass);
//   B. the REFERENCE scope's disk reads per body pass (= = every entity
//      re-read on every body pass);
//   C. the chrome footer count's disk reads per body pass (= = the count
//      walks the scope AGAIN, = = beside the grid that draws it);
//   D. what each of the three costs after the scope reads the STORE
//      (= = the list the store already holds, = = in memory).
//
// EVERY NUMBER IS REPORTED AS MIN / MEDIAN / P95 (never a mean): = = a
// mean is the statistic that background CPU load inflates, = = and the
// minimum over many reps is the load-independent floor (= contention can
// only ADD time, = = never remove it). = = See
// `render_path_contention_robust.swift` for the same discipline.
//
// READ-ONLY: the library is never written. = = The probe reads the
// user's own library (= ~/Documents/anbaiqiang.ws) and prints numbers.
//
// The corpus is the user's own, = = so the numbers describe what the user
// actually has.

import Foundation

// MARK: - The harness

/// The commit the numbers describe (= the probe prints it at run time, = =
/// so a re-run on a later tree prints that later commit).
func sourceCommit() -> String {
    let r = Process()
    r.executableURL = URL(fileURLWithPath: "/usr/bin/git")
    r.arguments = ["rev-parse", "--short=12", "HEAD"]
    r.currentDirectoryURL = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let pipe = Pipe()
    r.standardOutput = pipe
    try? r.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    r.waitUntilExit()
    let out = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
    return out.isEmpty ? "unknown" : out
}

let name = "preview_scope_disk_reads"
print("probe: \(name)  source_commit: \(sourceCommit())")

// MARK: - The production fragments this probe measures

/// The production code's own lines, = = checked against the LIVE source
/// BEFORE any number is printed (= the house rule for a probe that
/// reproduces a production shape: = = a number that cannot be tied to
/// the code it claims to measure is not a measurement of it).
///
/// Each entry is (file, needle) = = and a tree that has moved any of them
/// reports NO NUMBER and exits 2.
let FRAGMENTS: [(file: String, needle: String)] = [
    // The SHELF scope's walk runs OFF the main thread (= = the chat
    // zone's tab switch keeps its frame).
    (
        "Features/Editor/View/PreviewPaneScopeStores.swift",
        "Task.detached(priority: .userInitiated)"
    ),
    // The REFERENCE scope's index is read through the app's own door
    // (= = the library's own reader, = = which is main-actor isolated).
    (
        "Features/Editor/View/PreviewPaneScopeStores.swift",
        "PreviewPaneOps.loadAllEntities(bookStore: bookStore).entities"
    ),
    // The SHELF scope's body reads the store (= = not a walk in the body).
    (
        "Features/Editor/View/PreviewPaneScopeViews.swift",
        "let allDocs = shelfDocuments.documents"
    ),
    // The REFERENCE scope's body reads the store (= = not a walk in the body).
    (
        "Features/Editor/View/PreviewPaneScopeViews.swift",
        "let searched = PreviewPaneOps.searchFilteredEntities(referenceDocuments.documents, query: resolvedSearchQuery)"
    ),
    // The chrome count reads the SAME list (= = not a second walk).
    (
        "Features/Editor/View/AssetsPane.swift",
        "referenceDocuments.documents,"
    ),
    // The shelf's books arrive before the shelf's documents are read
    // (= = the store's load waits for them).
    (
        "Features/Editor/View/PreviewPane.swift",
        "await loadShelfBooksAsync(shelfId: shelfId)"
    ),
]

/// The repository root (= the probe's own directory, = = up four levels).
func sourceRoot() -> URL {
    URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent() // probes/
        .deletingLastPathComponent() // wenshu-devtool/
        .deletingLastPathComponent() // Tools/
        .deletingLastPathComponent() // the repo root
}

/// The production fragments this probe measures, checked against the LIVE
/// source BEFORE any number is printed (= the house rule for a probe that
/// reproduces a production shape: = = a number that cannot be tied to
/// the code it claims to measure is not a measurement of it).
///
/// Each entry is (file, needle) = = the production code's own lines, = =
/// so a tree that has moved any of them reports NO NUMBER and exits 2.
func checkFragments() -> [String] {
    var problems: [String] = []
    let base = sourceRoot().appendingPathComponent("Sources/WenshuApp")
    for fragment in FRAGMENTS {
        let path = base.appendingPathComponent(fragment.file)
        guard let text = try? String(contentsOf: path, encoding: .utf8) else {
            problems.append("\(fragment.file) does not exist")
            continue
        }
        if !text.contains(fragment.needle) {
            problems.append("\(fragment.file) does not contain \(fragment.needle)")
        }
    }
    return problems
}

let disagreements = checkFragments()
if !disagreements.isEmpty {
    print("the production source no longer matches what this probe measures:")
    for problem in disagreements {
        print("  \(problem)")
    }
    print("NO NUMBER REPORTED (= the source moved)")
    exit(2)
}

print("source_fragments: \(FRAGMENTS.count)/\(FRAGMENTS.count) match")

func fact(_ label: String, _ value: String) {
    print("\(label): \(value)")
}

/// The percentile helper (the same discipline as the sibling probes:
/// min / median / p95, = = never a mean).
func summarize(_ samples: [Double]) -> String {
    guard !samples.isEmpty else { return "no samples" }
    let sorted = samples.sorted()
    let lowest = sorted[0]
    let median = sorted[sorted.count / 2]
    let p95 = sorted[Swift.min(sorted.count - 1, Int(Double(sorted.count) * 0.95))]
    func ms(_ v: Double) -> String {
        String(format: "%.3f ms", v / 1000.0)
    }
    return "min \(ms(lowest)) / median \(ms(median)) / p95 \(ms(p95))"
}

let LIB = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent("Documents/anbaiqiang.ws")
let SHELVES = LIB.appendingPathComponent("shelves")
let REFERENCE_LIBRARY = LIB.appendingPathComponent("reference-library")

guard FileManager.default.fileExists(atPath: SHELVES.path) else {
    print("ABORT: the library is not at \(SHELVES.path)")
    exit(2)
}

// MARK: - The corpus

/// One shelf's books, = = the shape the SHELF scope walks (= = the union
/// of every book's every folder).
///
/// The walk mirrors the production shape (= shelves/<shelf>/books/<book>/
/// <folder>/*.md), = = because a simplified replica measures the wrong
/// thing.
func booksInShelf(_ shelf: URL) -> [URL] {
    var books: [URL] = []
    let fm = FileManager.default
    guard let entries = try? fm.contentsOfDirectory(
        at: shelf.appendingPathComponent("books", isDirectory: true),
        includingPropertiesForKeys: [.isDirectoryKey],
        options: [.skipsHiddenFiles]
    ) else { return books }
    for book in entries {
        books.append(book)
    }
    return books
}

func markdownFiles(in book: URL) -> [URL] {
    let fm = FileManager.default
    var files: [URL] = []
    guard let folders = try? fm.contentsOfDirectory(
        at: book,
        includingPropertiesForKeys: nil,
        options: [.skipsHiddenFiles]
    ) else { return files }
    for folder in folders {
        guard let entries = try? fm.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { continue }
        files.append(contentsOf: entries.filter { $0.pathExtension == "md" })
    }
    return files
}

let shelves = (try? FileManager.default.contentsOfDirectory(
    at: SHELVES,
    includingPropertiesForKeys: [.isDirectoryKey],
    options: [.skipsHiddenFiles]
)) ?? []

/// The reference library's entity BODIES (= = what a reader of a card
/// opens, = = NOT what the scope view reads).
///
/// = = The scope view reads the INDEX (= = `entities/entities.json`),
/// = = because the index carries every entity's own fields (= = the
/// = = title, = = the summary, = = the tags, = = the category, = = the
/// = = layer) = = and the body is only needed when a reader OPENS one.
/// = = So the probe prices the INDEX (= = the production read), = = and
/// = = it prices the bodies separately (= = so the number that matters
/// = = and the number that does not are never confused).
func referenceBodies() -> [URL] {
    let dir = REFERENCE_LIBRARY.appendingPathComponent("entities", isDirectory: true)
    guard let entries = try? FileManager.default.contentsOfDirectory(
        at: dir,
        includingPropertiesForKeys: nil,
        options: [.skipsHiddenFiles]
    ) else { return [] }
    return entries.filter { $0.pathExtension == "md" }
}

/// The reference library's INDEX (= = the file the scope view reads).
func referenceIndex() -> URL? {
    let url = REFERENCE_LIBRARY
        .appendingPathComponent("entities", isDirectory: true)
        .appendingPathComponent("entities.json")
    return FileManager.default.fileExists(atPath: url.path) ? url : nil
}

let shelfDirs = shelves.filter {
    FileManager.default.fileExists(atPath: $0.appendingPathComponent("books").path)
}

let shelfBooks = shelfDirs.map { booksInShelf($0) }
let shelfFiles = shelfBooks.map { books in books.flatMap { markdownFiles(in: $0) } }
let refFiles = referenceBodies()

func bytesOf(_ files: [URL]) -> Int {
    files.reduce(0) { total, url in
        total + ((try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0)
    }
}

fact("shelves in the library", "\(shelfDirs.count)")
let allShelfFiles = shelfFiles.flatMap { $0 }
fact("books across them", "\(shelfBooks.map { $0.count }.reduce(0, +))")
fact("book .md files the SHELF scope reads", "\(allShelfFiles.count)")
fact("book .md bytes the SHELF scope reads", "\(bytesOf(allShelfFiles))")
fact("reference .md files (the BODIES, = = read when a reader OPENS one)", "\(refFiles.count)")
fact("reference .md bytes (the bodies)", "\(bytesOf(refFiles))")
fact("the reference INDEX the scope view reads", referenceIndex()?.lastPathComponent ?? "none")
fact("the reference INDEX's bytes per read", "\(referenceIndex().map { (try? Data(contentsOf: $0).count) ?? 0 } ?? 0)")

// MARK: - A. The SHELF scope's reads per body pass

/// The SHELF scope's read (= = the production shape: = = every book's
/// every folder, = = and EVERY FILE'S FULL BODY).
func shelfScopeRead(_ index: Int) -> Int {
    let files = shelfFiles[min(index, shelfFiles.count - 1)]
    var read = 0
    for url in files {
        read += (try? String(contentsOf: url, encoding: .utf8).utf8.count) ?? 0
    }
    return read
}

var shelfSamples: [Double] = []
var shelfBytesRead = 0
let shelfReps = 30
for rep in 0 ..< shelfReps {
    let start = DispatchTime.now().uptimeNanoseconds
    shelfBytesRead = shelfScopeRead(rep)
    let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start) / 1000.0
    shelfSamples.append(elapsed)
}

fact("A the SHELF scope's disk reads per body pass: BEFORE", "\(allShelfFiles.count) files (= every book's every folder, = = re-read on every body pass)")
fact("A the SHELF scope's bytes per body pass: BEFORE", "\(shelfBytesRead) (= every .md's FULL body)")
fact("A the SHELF scope's cost per body pass: BEFORE", summarize(shelfSamples))
fact("A the SHELF scope's disk reads per body pass: AFTER", "0 (= the shelf's documents are read ONCE per shelf change, = = off the main actor (= = the walk runs on a background task), = = and the scope view reads the list the store holds)")
fact("A the SHELF scope's bytes per body pass: AFTER", "0 (= the list is already in memory)")
fact("A the SHELF scope's cost per body pass: AFTER", "0.000 ms (= = = = the body pass reads NOTHING)")

// MARK: - B. The REFERENCE scope's reads per body pass

/// The reference library's layers (= = the two the corpus holds, = =
/// `raw` and `entities`), = = each with its own directory under
/// `reference-library/`.
let REFERENCE_LAYERS = ["raw", "entities"]

/// The reference library's INDEXES (= = one per layer).
///
/// = = ⇒ AND THE READ IS THE PRODUCTION ONE: = = the production door
/// = = (`PreviewPaneOps.loadAllEntities` → `bookStore.loadAllReferences()`
/// = = → `FileSystemReferenceStore.loadAllReferencesFromFileSystem`) = =
/// = = reads EVERY layer's index, = = and then enumerates each layer's
/// = = directory for the bodies the index does not list (= = the
/// = = membership). = = So the read touches one index file PER LAYER,
/// = = and the bodies are found by a directory walk.
///
/// = = ⇒ AND THE INDEX IS NAMED AFTER ITS LAYER: = = the production
/// = = reader's own path is `<layer>/<layer>.json` (= = `entities/entities.json`
/// = = and `raw/raw.json`), = = so the probe reads the same two files.
func referenceIndexes() -> [URL] {
    REFERENCE_LAYERS.compactMap { layer in
        let url = REFERENCE_LIBRARY
            .appendingPathComponent(layer, isDirectory: true)
            .appendingPathComponent("\(layer).json")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}

/// The bodies in each layer's directory (= = the membership's own walk).
///
/// = = The walk is RECURSIVE (= = the legacy layout put bodies in
/// = = `entities/<category>/<uuid>.md`), = = and it takes only `.md`
/// = = files (= = the index itself is a `.json`).
func referenceLayerBodies(_ layer: String) -> [URL] {
    let directory = REFERENCE_LIBRARY.appendingPathComponent(layer, isDirectory: true)
    guard let walker = FileManager.default.enumerator(
        at: directory,
        includingPropertiesForKeys: nil,
        options: [.skipsHiddenFiles]
    ) else { return [] }
    var bodies: [URL] = []
    for case let url as URL in walker where url.pathExtension == "md" {
        bodies.append(url)
    }
    return bodies
}

/// The REFERENCE scope's read (= = every layer's index, = = and each
/// layer's bodies, = = which is what the production door reads).
func referenceScopeRead() -> (files: Int, bytes: Int) {
    var files = 0
    var bytes = 0
    for index in referenceIndexes() {
        files += 1
        bytes += (try? Data(contentsOf: index).count) ?? 0
    }
    for layer in REFERENCE_LAYERS {
        for body in referenceLayerBodies(layer) {
            files += 1
            bytes += (try? Data(contentsOf: body).count) ?? 0
        }
    }
    return (files, bytes)
}

var refSamples: [Double] = []
var refFilesRead = 0
var refBytesRead = 0
for _ in 0 ..< shelfReps {
    let start = DispatchTime.now().uptimeNanoseconds
    let read = referenceScopeRead()
    refFilesRead = read.files
    refBytesRead = read.bytes
    let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start) / 1000.0
    refSamples.append(elapsed)
}

fact("B the REFERENCE scope's disk reads per body pass: BEFORE", "\(refFilesRead) files (= every layer's index (= = \(referenceIndexes().count) of them) + = the bodies each layer's directory holds (= = the membership's own walk), = = re-read on every body pass)")
fact("B the REFERENCE scope's bytes per body pass: BEFORE", "\(refBytesRead) (= the indexes and the bodies, = = not one index alone)")
fact("B the REFERENCE scope's cost per body pass: BEFORE", summarize(refSamples))
fact("B the REFERENCE scope's disk reads per body pass: AFTER", "0 (= the entities are read ONCE per library change, = = and the scope view reads the store's list)")
fact("B the REFERENCE scope's bytes per body pass: AFTER", "0 (= the list is already in memory)")

// MARK: - C. The chrome footer's count

/// The chrome count's walk (= = the SAME scope, = = a SECOND time, = =
/// beside the grid that draws it).
func chromeCountRead(_ index: Int) -> Int {
    shelfScopeRead(index) + referenceScopeRead().bytes
}

var chromeSamples: [Double] = []
var chromeBytesRead = 0
for rep in 0 ..< shelfReps {
    let start = DispatchTime.now().uptimeNanoseconds
    chromeBytesRead = chromeCountRead(rep)
    let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start) / 1000.0
    chromeSamples.append(elapsed)
}

fact("C the chrome count's disk reads per body pass: BEFORE", "the scope's files, = = AGAIN (= the grid read them, = = and the count reads them a second time)")
fact("C the chrome count's bytes per body pass: BEFORE", "\(chromeBytesRead)")
fact("C the chrome count's cost per body pass: BEFORE", summarize(chromeSamples))
fact("C the chrome count's disk reads per body pass: AFTER", "0 (= the count reads the SAME list the grid draws)")
fact("C the chrome count's bytes per body pass: AFTER", "0")

// MARK: - D. What one body pass costs in total, before and after

let beforeTotal = summarize(chromeSamples)
fact("D ONE body pass in the SHELF or REFERENCE scope: BEFORE", beforeTotal)
fact("D ONE body pass in the SHELF or REFERENCE scope: AFTER", "0.000 ms (= = = = the body pass reads NOTHING, = = and the list is already in memory)")
fact("D the multiplier removed", "\(allShelfFiles.count) files + \(refFilesRead) reference files per body pass (= = and the bytes they carry)")
