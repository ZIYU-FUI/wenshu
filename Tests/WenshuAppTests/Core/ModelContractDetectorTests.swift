//
//  ModelContractDetectorTests.swift · WenshuAppTests
//
//  The arms of the model-contract sweep's reader.
//
//  WHY THE READER HAS ITS OWN ARMS: = = the sweep compares the tree
//  with the contract, = = so a reader that CANNOT SEE a change reads
//  green whatever the tree does. = = A detector that never fails is
//  not a detector. = = So each arm feeds the reader a source that
//  must (= = or must not) qualify, = = and the reader answers.
//
//  ⇒ ⇒ AND EVERY ARM IS A SOURCE, = = not a file: = = so the arm
//  does not depend on the tree, = = and it pins the reader's rule
//  rather than the tree's shape.
//
//  ⇒ ⇒ AND THE ARMS COVER BOTH DIRECTIONS: = = a source that must
//  qualify, = = and a source that must NOT (= = = a reader that
//  qualifies everything is as wrong as one that qualifies nothing).
//

import Foundation
import Testing

@Suite("the model-contract detector")
struct ModelContractDetectorTests {
    /// A source that writes a truth path, = = so it qualifies.
    static let qualifies = """
    import Foundation

    func save(body: String, to url: URL) throws {
        try AtomicFileWrite.write(body.data(using: .utf8) ?? Data(), to: url)
    }

    let chapters = url.appendingPathComponent("chapters", isDirectory: true)
    """

    /// A source that writes, = = but at no truth path.
    static let writesSomethingElse = """
    import Foundation

    func save(body: String, to url: URL) throws {
        try AtomicFileWrite.write(body.data(using: .utf8) ?? Data(), to: url)
    }

    let scratch = url.appendingPathComponent("scratch", isDirectory: true)
    """

    /// A source that names a truth path, = = but only READS it.
    static let readsOnly = """
    import Foundation

    func load(from url: URL) throws -> String {
        let chapters = url.appendingPathComponent("chapters", isDirectory: true)
        return try String(contentsOf: chapters, encoding: .utf8)
    }
    """

    /// A source that writes a truth path, = = but only in a COMMENT.
    static let writesInACommentOnly = """
    import Foundation

    // The old layout wrote "chapters" here (= now the store owns it).
    func save(body: String, to url: URL) throws {
        try AtomicFileWrite.write(body.data(using: .utf8) ?? Data(), to: url)
    }
    """

    /// A source that names a truth path, = = but only in a COMMENT.
    static let namesInACommentOnly = """
    import Foundation

    // The body lived at "chapters/<uuid>.md" in the old layout.
    func save(body: String, to url: URL) throws {
        try AtomicFileWrite.write(body.data(using: .utf8) ?? Data(), to: url)
    }
    """

    /// ⇒ A SOURCE THAT WRITES A TRUTH PATH QUALIFIES.
    @Test("A source that writes a truth path qualifies")
    func aTruthWriterQualifies() {
        let code = ModelContractDetector.maskedCode(of: Self.qualifies)
        #expect(ModelContractDetector.callsAWriteAPI(code))
        let anchors = ModelContractDetector.anchors(
            in: ModelContractDetector.sourceWithCommentsBlanked(Self.qualifies)
        )
        #expect(anchors.contains("chapters"))
    }

    /// ⇒ AND A SOURCE THAT WRITES ELSEWHERE DOES NOT.
    @Test("A source that writes at no truth path does not qualify")
    func aNonTruthWriterDoesNotQualify() {
        let code = ModelContractDetector.maskedCode(of: Self.writesSomethingElse)
        #expect(ModelContractDetector.callsAWriteAPI(code))
        let anchors = ModelContractDetector.anchors(
            in: ModelContractDetector.sourceWithCommentsBlanked(Self.writesSomethingElse)
        )
        #expect(anchors.isEmpty)
    }

    /// ⇒ AND A SOURCE THAT ONLY READS DOES NOT COUNT AS A WRITE.
    @Test("A source that reads a truth path is not a writer")
    func aReaderIsNotAWriter() {
        let code = ModelContractDetector.maskedCode(of: Self.readsOnly)
        #expect(!ModelContractDetector.callsAWriteAPI(code))
    }

    /// ⇒ AND A COMMENT CANNOT CARRY THE WRITE.
    @Test("A write named in a comment is not a write")
    func aCommentIsNotAWrite() {
        let code = ModelContractDetector.maskedCode(of: Self.writesInACommentOnly)
        #expect(ModelContractDetector.callsAWriteAPI(code))
        let anchors = ModelContractDetector.anchors(
            in: ModelContractDetector.sourceWithCommentsBlanked(Self.writesInACommentOnly)
        )
        #expect(anchors.isEmpty, "a comment carried the anchor: \(anchors)")
    }

    /// ⇒ AND A COMMENT CANNOT CARRY THE ANCHOR EITHER.
    @Test("A truth path named in a comment is not an anchor")
    func aCommentIsNotAnAnchor() {
        let anchors = ModelContractDetector.anchors(
            in: ModelContractDetector.sourceWithCommentsBlanked(Self.namesInACommentOnly)
        )
        #expect(anchors.isEmpty, "a comment carried the anchor: \(anchors)")
    }

    /// ⇒ AND THE LABEL MAY SIT ON THE NEXT LINE.
    @Test("A write whose label is on the next line is a write")
    func aWriteWithALabelOnTheNextLineIsAWrite() {
        let source = """
        import Foundation

        func save(body: String, to destination: URL) throws {
            try Data(body.utf8).write(
                to: destination
            )
        }
        """
        #expect(ModelContractDetector.callsAWriteAPI(ModelContractDetector.maskedCode(of: source)))
    }

    /// ⇒ AND A STRING LITERAL'S BODY IS NOT CODE.
    @Test("A write inside a string literal is not a write")
    func aWriteInsideAStringIsNotAWrite() {
        let source = """
        import Foundation

        let message = "try AtomicFileWrite.write(data, to: url)"
        """
        #expect(!ModelContractDetector.callsAWriteAPI(ModelContractDetector.maskedCode(of: source)))
    }

    /// ⇒ AND THE COMMENT-ONLY READER KEEPS THE STRING LITERALS.
    @Test("The comment-only reader keeps a string literal and drops a comment")
    func theCommentOnlyReaderKeepsLiterals() {
        let source = """
        let kept = "chapters"
        // dropped = "chapters"
        """
        let blanked = ModelContractDetector.sourceWithCommentsBlanked(source)
        #expect(blanked.contains("\"chapters\""))
        #expect(!blanked.contains("dropped"))
    }

    /// ⇒ AND THE FUNCTION RANGE IS BY INDENT.
    @Test("A function's body runs to the next function at the same indent")
    func aFunctionBodyRunsToTheNextFunction() {
        let source = """
        struct Holder {
            func first() {
                let a = 1
            }

            func second() {
                let b = 2
            }
        }
        """
        let lines = source.components(separatedBy: "\n")
        let firstText = ModelContractDetector.functionText(in: source, atLine: 2)
        #expect(firstText.contains("let a = 1"))
        #expect(!firstText.contains("let b = 2"))
        let secondText = ModelContractDetector.functionText(in: source, atLine: 6)
        #expect(secondText.contains("let b = 2"))
        #expect(!secondText.contains("let a = 1"))
        #expect(lines.count == 9)
    }
}
