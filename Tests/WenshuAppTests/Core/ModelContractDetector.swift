//
//  ModelContractDetector.swift · WenshuAppTests
//
//  The reader the model-contract sweep uses: = = it reads the
//  production tree and answers the two questions the contract's
//  tables are built on.
//
//  1. WHICH FILES WRITE A TRUTH PATH (= = the contract's writer table).
//     A file qualifies when its CODE calls a write API (= =
//     `AtomicFileWrite.write`, = = `.atomicWrite(`, = = `.write(to:`,
//     = = `.write(contentsOf:`), = = and its CODE carries a truth-path
//     literal (= = `chapters`, = = `entities`, = = `references`, = = =
//     the sidecars beside them).
//
//  2. WHICH @MODEL CLASSES SURVIVE (= = the contract's liveness table).
//     Four layers, = = each a question about the tree:
//     - declared: = = the class is in the schema's model list.
//     - constructed: = = production code calls `WSName(`.
//     - persisted: = = the function that constructs it also inserts it.
//     - reachable: = = that function is not in a `FileSystem*Store`,
//       = = the stores whose `modelContainer` production never supplies.
//
//  WHY TWO READERS AND NOT ONE: = = a write API is CODE, = = so the
//  house masker (= = which blanks comments and string bodies) is right
//  for it. = = A truth-path anchor is a STRING LITERAL, = = so a
//  reader that blanks string bodies would erase the anchor it is
//  looking for. = = So the anchor is read from the source with its
//  COMMENTS blanked, = = and the write API is read from the source
//  with its comments AND string bodies blanked.
//
//  ⇒ ⇒ AND THE ANCHOR READER IS ITS OWN: = = a reader that blanks
//  only comments is a second window over the same bytes, = = and a
//  second window is where a "the sweep reads the tree" claim goes
//  wrong. = = So it is written here, = = in the one file that needs
//  it, = = with its own arms.
//
//  ⇒ ⇒ AND THE FUNCTION RANGE IS BY INDENT: = = a function's body
//  runs to the next function at the same indent, = = so the reader
//  finds the body by the tree's own shape, = = and not by a name it
//  had to be told.
//

import Foundation

enum ModelContractDetector {
    // MARK: - The production roots

    /// The roots the sweep reads. = = `Sources/` (= = the app and its
    /// two local packages), = = `Board/Sources/` (= = the card-board
    /// client), = = `Mobile/Sources/` (= = the phone client). = = The
    /// board and the mobile client are READERS of a library, = = so
    /// the sweep reads them too: = = a truth writer there would be a
    /// second owner of a fact the desktop app owns.
    static let productionRoots = ["Sources", "Board/Sources", "Mobile/Sources"]

    /// A path under a test tree is not production. = = The tree
    /// carries three test trees, = = and a reader that walked them
    /// would count a probe's write call as a production writer.
    static func isProductionPath(_ relativePath: String) -> Bool {
        !relativePath.contains("/Tests/")
            && !relativePath.contains("/test/")
            && !relativePath.contains("/probes/")
            && !relativePath.contains("/.build/")
    }

    /// Every production `.swift` path, = = repo-root relative, = =
    /// sorted (= = so a set comparison is stable).
    static func productionSwiftFiles() throws -> [String] {
        var all: [String] = []
        for root in productionRoots {
            let rootURL = SourceLocator.url(root)
            guard let walker = FileManager.default.enumerator(
                at: rootURL,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }
            for case let entry as URL in walker where entry.pathExtension == "swift" {
                let relative = entry.path
                    .replacingOccurrences(of: SourceLocator.repoRoot.path + "/", with: "")
                if isProductionPath(relative) {
                    all.append(relative)
                }
            }
        }
        return all.sorted()
    }

    // MARK: - The two readers

    /// The source with its COMMENTS blanked and its string literals
    /// KEPT. = = This is the reader for a truth-path anchor, = = because
    /// an anchor IS a string literal.
    ///
    /// WHY ONE PASS: = = a `//` inside a string literal is not a
    /// comment, = = and a quote inside a comment is not a literal, = =
    /// so masking the two in two passes lets either one swallow the
    /// other. = = The house masker solves that for its own purpose
    /// (= = it blanks string bodies too); = = this one keeps the
    /// bodies, = = so it needs its own pass.
    static func sourceWithCommentsBlanked(_ source: String) -> String {
        var out = ""
        var index = source.startIndex
        var inBlockComment = false
        var inString = false
        var rawHashes = 0

        while index < source.endIndex {
            let character = source[index]
            let next = source.index(after: index)

            if inBlockComment {
                if character == "*", next < source.endIndex, source[next] == "/" {
                    out += "  "
                    index = source.index(index, offsetBy: 2)
                    inBlockComment = false
                    continue
                }
                out.append(character == "\n" ? "\n" : " ")
                index = next
                continue
            }

            if inString {
                if character == "\\" {
                    out.append(character)
                    index = next
                    if next < source.endIndex {
                        out.append(source[next])
                        index = source.index(after: next)
                    }
                    continue
                }
                if character == "\"" {
                    if rawHashes > 0 {
                        var closing = "\""
                        for _ in 0 ..< rawHashes {
                            closing += "#"
                        }
                        out += closing
                        index = source.index(index, offsetBy: rawHashes + 1)
                        rawHashes = 0
                        inString = false
                        continue
                    }
                    out.append(character)
                    index = next
                    inString = false
                    continue
                }
                out.append(character)
                index = next
                continue
            }

            if character == "/", next < source.endIndex, source[next] == "/" {
                while index < source.endIndex, source[index] != "\n" {
                    out += " "
                    index = source.index(after: index)
                }
                continue
            }
            if character == "/", next < source.endIndex, source[next] == "*" {
                out += "  "
                index = source.index(index, offsetBy: 2)
                inBlockComment = true
                continue
            }
            if character == "#" {
                var hashes = 0
                var look = index
                while look < source.endIndex, source[look] == "#" {
                    hashes += 1
                    look = source.index(after: look)
                }
                if look < source.endIndex, source[look] == "\"" {
                    out += String(repeating: "#", count: hashes)
                    index = source.index(index, offsetBy: hashes)
                    rawHashes = hashes
                    inString = true
                    out += "\""
                    index = source.index(after: index)
                    continue
                }
                out.append(character)
                index = next
                continue
            }
            if character == "\"" {
                out.append(character)
                index = next
                inString = true
                continue
            }
            out.append(character)
            index = next
        }
        return out
    }

    /// The source's CODE: = = every comment and every string literal's
    /// contents blanked. = = This is the house masker, = = and the
    /// reader for a write API (= = a call in a string is not a call).
    static func maskedCode(of source: String) -> String {
        SourceCodeMask.code(of: source)
    }

    // MARK: - The truth-path anchors

    /// The literals that name a truth path. = = A file that WRITES and
    /// carries one of these is a candidate owner of a fact, = = and the
    /// contract's writer table names every candidate the tree shows.
    static let truthPathAnchors = [
        "chapters.json", "chapters",
        "entities.json", "entities",
        "outlines.json", "outlines",
        "references", "reference-library", ".write-records",
        "shelf.json", "book.json", "library.json", "covers",
    ]

    /// The write APIs. = = `AtomicFileWrite.write` is the app's own
    /// atomic writer; = = `.atomicWrite(` is its sibling; = =
    /// `.write(to:` is `Data.write` / `String.write`; = =
    /// `.write(contentsOf:` is the collection writer.
    ///
    /// WHY `.write(` IS NOT A WRITE ON ITS OWN: = = the label decides,
    /// = = and SwiftFormat puts the label on the next line when the
    /// call is long (= = `Data(body.utf8).write(\n    to: destinationURL\n)`),
    /// = = so the matcher looks AHEAD past the whitespace for the
    /// label. = = A `.write(` with no `to:` and no `contentsOf:` is
    /// not one of the four.
    static let writeAPIs = [
        "AtomicFileWrite.write(",
        ".atomicWrite(",
    ]

    /// The labels a `.write(` carries when it is one of the four.
    static let writeLabels = ["to:", "contentsOf:"]

    /// The read shapes that must not be counted as a write. = =
    /// `Data(contentsOf:` reads a file; = = `String(contentsOf:` reads
    /// one; = = `contentsOfFile` reads one.
    static let readShapes = [
        "Data(contentsOf:",
        "String(contentsOf:",
        "contentsOfFile",
    ]

    /// The truth-path anchors a source carries, = = as QUOTED literals
    /// (= = so a word that merely appears in an identifier is not one).
    static func anchors(in source: String) -> Set<String> {
        var found: Set<String> = []
        for anchor in truthPathAnchors {
            if source.contains("\"\(anchor)\"") || source.contains("'\(anchor)'") {
                found.insert(anchor)
            }
        }
        return found
    }

    /// Whether the CODE calls a write API. = = A read-shaped call on
    /// the same line is not a write, = = so `Data(contentsOf: path)`
    /// never counts.
    ///
    /// ⇒ ⇒ AND THE LABEL MAY BE ON THE NEXT LINE: = = SwiftFormat
    /// breaks a long call's arguments onto their own lines, = = so
    /// `.write(` and its `to:` label can be separated by a newline.
    static func callsAWriteAPI(_ code: String) -> Bool {
        for api in writeAPIs where code.contains(api) {
            return true
        }
        // `.write(` with a write label ahead of it (= = past whitespace)
        var searchRange = code.startIndex ..< code.endIndex
        while let found = code.range(of: ".write(", range: searchRange) {
            let ahead = code[found.upperBound...].prefix(80)
            let label = ahead.drop(while: { $0.isWhitespace }).prefix(20)
            if writeLabels.contains(where: { label.hasPrefix($0) }) {
                let lineStart = code[..<found.lowerBound].lastIndex(of: "\n")
                let lineBegin = lineStart.map { code.index(after: $0) } ?? code.startIndex
                let lineText = String(code[lineBegin ..< found.lowerBound])
                if !readShapes.contains(where: { lineText.contains($0) }) {
                    return true
                }
            }
            searchRange = found.upperBound ..< code.endIndex
        }
        return false
    }

    /// The files that write a truth path, = = sorted, = = with the
    /// anchors each one carries.
    static func truthWriters() throws -> [(file: String, anchors: Set<String>)] {
        var found: [(file: String, anchors: Set<String>)] = []
        for path in try productionSwiftFiles() {
            let source = try SourceLocator.read(path)
            let masked = maskedCode(of: source)
            guard callsAWriteAPI(masked) else { continue }
            let present = anchors(in: sourceWithCommentsBlanked(source))
            guard !present.isEmpty else { continue }
            found.append((path, present))
        }
        return found.sorted { $0.file < $1.file }
    }

    // MARK: - The function ranges

    /// One function's line range, = = half-open.
    struct FunctionRange {
        let start: Int
        let end: Int
    }

    /// A line that opens a function.
    static func isFunctionHead(_ trimmedLine: String) -> Bool {
        let heads = [
            "func ", "init(", "init ", "static func ", "private static func ",
            "nonisolated static func ", "public static func ", "internal static func ",
            "mutating func ", "override func ", "public func ", "private func ",
            "fileprivate func ", "internal func ", "nonisolated func ",
        ]
        return heads.contains { trimmedLine.hasPrefix($0) }
    }

    /// The indent of a line, = = its leading spaces.
    static func indent(of line: String) -> Int {
        line.prefix { $0 == " " }.count
    }

    /// The function ranges in a masked source, = = by the tree's own
    /// shape: = = a function's body runs to the next function head at
    /// the same indent.
    static func functionRanges(in masked: String) -> [FunctionRange] {
        let lines = masked.components(separatedBy: "\n")
        var heads: [(index: Int, indent: Int)] = []
        for (index, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if isFunctionHead(trimmed) {
                heads.append((index, indent(of: line)))
            }
        }
        var ranges: [FunctionRange] = []
        for (position, head) in heads.enumerated() {
            var end = lines.count
            for later in heads[(position + 1)...] where later.indent <= head.indent {
                end = later.index
                break
            }
            ranges.append(FunctionRange(start: head.index, end: end))
        }
        return ranges
    }

    /// The text of the function containing `line`, = = or the empty
    /// string when the line is outside every function.
    static func functionText(in masked: String, atLine line: Int) -> String {
        let lines = masked.components(separatedBy: "\n")
        for range in functionRanges(in: masked) where line >= range.start && line < range.end {
            return lines[range.start ..< range.end].joined(separator: "\n")
        }
        return ""
    }

    // MARK: - The model liveness

    /// The schema's model list, = = the classes it declares.
    static func declaredClasses() throws -> [String] {
        let source = try SourceLocator.read(
            "Sources/WenshuData/Sources/WenshuData/ModelsSchema.swift"
        )
        // The file declares every snapshot the plan carries; = = the set
        // the app OPENS is the current one, = = and the current snapshot
        // is the last enum the file declares.
        let current = source.components(separatedBy: "public enum ModelsSchema").last ?? source
        var classes: [String] = []
        for line in current.components(separatedBy: "\n") where line.contains(".self") {
            for word in line.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
                let name = String(word)
                if name.hasPrefix("WS"), !classes.contains(name) {
                    classes.append(name)
                }
            }
        }
        return classes
    }

    /// The stores whose `modelContainer` production never supplies.
    /// = = The SwiftData branch inside them is unreachable, = = so a
    /// class only those stores persist is declared and not live.
    static let gatedStores = [
        "FileSystemChapterStore",
        "FileSystemEntityStore",
        "FileSystemReferenceStore",
        "FileSystemLibraryStore",
        "FileSystemOutlineStore",
    ]

    /// One construction site of a class.
    struct ConstructionSite {
        let file: String
        /// The function's text, = = the body the construction sits in.
        let function: String
        /// The file declares a `FileSystem*Store`.
        let inGatedStore: Bool
    }

    /// The construction sites of a class in production.
    static func constructionSites(of className: String) throws -> [ConstructionSite] {
        var sites: [ConstructionSite] = []
        let needle = className + "("
        for path in try productionSwiftFiles() {
            let source = try SourceLocator.read(path)
            let masked = maskedCode(of: source)
            let lines = masked.components(separatedBy: "\n")
            for (index, line) in lines.enumerated() {
                var searchRange = line.startIndex ..< line.endIndex
                while let found = line.range(of: needle, range: searchRange) {
                    // a construction is a name at the start of an
                    // expression: = = the character before it is not a
                    // word character, = = a dot, = = or a colon
                    let before = found.lowerBound > line.startIndex
                        ? line[line.index(before: found.lowerBound)]
                        : " "
                    let isWordish = before.isLetter || before.isNumber || before == "_" || before == "."
                    if !isWordish {
                        let fileName = (path as NSString).lastPathComponent
                        let stem = (fileName as NSString).deletingPathExtension
                        sites.append(
                            ConstructionSite(
                                file: path,
                                function: functionText(in: masked, atLine: index),
                                inGatedStore: gatedStores.contains(stem)
                            )
                        )
                    }
                    searchRange = found.upperBound ..< line.endIndex
                }
            }
        }
        return sites
    }

    /// One class's liveness, = = the four layers.
    struct Liveness {
        let declared: Bool
        let constructed: Bool
        let persisted: Bool
        let reachable: Bool
    }

    /// The insert calls that make a class live.
    static func insertsIn(_ function: String) -> Bool {
        function.contains(".insert(") || function.contains(".insertAndSave(")
    }

    /// The liveness of a class, = = measured from the tree.
    static func liveness(of className: String, declared: [String]) throws -> Liveness {
        let sites = try constructionSites(of: className)
        return Liveness(
            declared: declared.contains(className),
            constructed: !sites.isEmpty,
            persisted: sites.contains { insertsIn($0.function) },
            reachable: sites.contains { insertsIn($0.function) && !$0.inGatedStore }
        )
    }
}
