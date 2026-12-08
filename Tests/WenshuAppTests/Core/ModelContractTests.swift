//
//  ModelContractTests.swift · WenshuAppTests
//
//  The sweep that holds `docs/model-contract.md` against the tree.
//
//  THE CONTRACT MAKES THREE CLAIMS THE TREE CAN DECIDE, = = and this
//  suite checks each of them:
//
//  1. THE WRITER TABLE: = = the files that write a truth path are
//     the 23 the contract names, = = and no others. = = A file that
//     starts writing a truth path without a contract row is a second
//     owner of a fact, = = and a second owner is the defect this
//     contract exists to prevent.
//
//  2. THE RETIRED CLAIMS: = = no production source carries a phrase
//     the contract retracted. = = A retraction that can come back is
//     not a retraction.
//
//  3. THE LIVENESS TABLE: = = each of the 21 declared classes reaches
//     the layers the contract says it reaches. = = A class that gains
//     a production constructor, = = or loses its insert, = = moves a
//     row of that table.
//
//  ⇒ ⇒ AND EVERY CLAIM IS READ FROM THE TREE: = = the detector walks
//  the production sources, = = the board's, = = and the phone client's,
//  = = so the answer is a fact about the tree, = = not a copy of the
//  contract compared with itself.
//
//  ⇒ ⇒ AND THE DECLARED SETS ARE WRITTEN HERE, = = not parsed out of
//  the contract document: = = a suite that reads its own expectations
//  out of the file it is checking cannot fail when that file changes,
//  = = and a document is prose, = = not a source of truth for a
//  machine.
//

import Foundation
import Testing

@Suite("the model contract")
struct ModelContractTests {
    /// The files the contract's writer table names. = = Each is a
    /// truth writer, = = and each carries the role the contract gives
    /// it.
    static let declaredTruthWriters: Set<String> = [
        "Sources/WenshuApp/Features/Agent/Service/EditChapterActor.swift",
        "Sources/WenshuApp/Features/Agent/Service/ImportServiceCancellation.swift",
        "Sources/WenshuApp/Features/Agent/Service/ImportServiceWriters.swift",
        "Sources/WenshuApp/Features/Cover/Model/CardCoverService.swift",
        "Sources/WenshuApp/Features/Editor/Service/EditorActions.swift",
        "Sources/WenshuApp/Features/Editor/Store/EditorPersistence.swift",
        "Sources/WenshuApp/Features/Library/Service/BookExportEngine.swift",
        "Sources/WenshuApp/Features/Library/Service/ChapterExportEngine.swift",
        "Sources/WenshuApp/Features/Library/Service/ChapterWriteGuard.swift",
        "Sources/WenshuApp/Features/Library/Service/EntityMigration.swift",
        "Sources/WenshuApp/Features/Library/Service/FileSystemChapterStore.swift",
        "Sources/WenshuApp/Features/Library/Service/FileSystemEntityStore.swift",
        "Sources/WenshuApp/Features/Library/Service/FileSystemLibraryStore.swift",
        "Sources/WenshuApp/Features/Library/Service/FileSystemOutlineStore.swift",
        "Sources/WenshuApp/Features/Library/Service/FileSystemReferenceStore+FileSystem.swift",
        "Sources/WenshuApp/Features/Library/Service/LibraryBootstrapper.swift",
        "Sources/WenshuApp/Features/Library/Service/LibraryMigrator+HelpDoc.swift",
        "Sources/WenshuApp/Features/Library/Service/LibraryMigrator.swift",
        "Sources/WenshuApp/Features/Library/Service/ReferenceBodyStore.swift",
        "Sources/WenshuApp/Features/Library/Service/ReferenceWriteGuard.swift",
        "Sources/WenshuApp/Features/Library/Store/BookStore+SidebarInline.swift",
        "Sources/WenshuApp/Features/Library/View/SidebarServiceMutation.swift",
        "Sources/WenshuApp/Shared/UI/LibraryRootView.swift",
    ]

    /// The phrases the contract retracted, = = and the file each one
    /// lived in. = = The file is named because a phrase that is
    /// legitimate elsewhere is still false in the place it was used.
    static let retiredClaims: [(phrase: String, file: String)] = [
        ("backed by SwiftData", "Sources/WenshuApp/Features/Library/Service/FileSystemChapterStore.swift"),
        ("Storage path (= removed)", "Sources/WenshuApp/Features/Library/Service/FileSystemChapterStore.swift"),
        ("backed by SwiftData", "Sources/WenshuApp/Features/Library/Service/FileSystemEntityStore.swift"),
        ("backed by SwiftData", "Sources/WenshuApp/Features/Library/Service/FileSystemReferenceStore.swift"),
        ("SwiftData introduces explicit representation", "Sources/WenshuData/Sources/WenshuData/WSChapter.swift"),
        ("WSBody is the SSOT for body content", "Sources/WenshuData/Sources/WenshuData/WSBody.swift"),
        ("body is stored in a separate WSBody row", "Sources/WenshuData/Sources/WenshuData/WSEntity.swift"),
        ("lives inline in the WSReference.body field", "Sources/WenshuData/Sources/WenshuData/WSReference.swift"),
        ("Mirrors `books` table from WenshuWorkspace.swift", "Sources/WenshuData/Sources/WenshuData/WSBook.swift"),
        ("SwiftData benefits from explicit representation", "Sources/WenshuData/Sources/WenshuData/WSBookShelf.swift"),
        ("The LEGACY cover row", "Sources/WenshuData/Sources/WenshuData/WSCardCover.swift"),
    ]

    /// The liveness the contract declares for each class. = =
    /// `nil` = the class is not declared at all.
    static let declaredLiveness: [String: (constructed: Bool, reachable: Bool)] = [
        "WSMemory": (true, true),
        "WSTodo": (true, true),
        "WSLink": (true, true),
        "WSPreference": (true, true),
        "WSProviderKey": (true, true),
        "WSSession": (true, true),
        "WSChatMessage": (true, true),
        "WSSummary": (true, true),
        "WSSubAgentRun": (true, true),
        "WSBook": (false, false),
        "WSBookShelf": (false, false),
        "WSChapter": (true, false),
        "WSKanbanTask": (true, true),
        "WSEntity": (true, false),
        "WSBody": (true, false),
        "WSReference": (true, false),
        "WSCardCover": (false, false),
        "WSLayoutTreeState": (true, true),
        "WSLayoutNode": (true, true),
        "WSPaneNode": (true, true),
        "WSTabSpec": (true, true),
    ]

    /// ⇒ THE WRITER TABLE MATCHES THE TREE: = = the files that write a
    /// truth path are the ones the contract names.
    @Test("The truth-writer set is the set the contract declares")
    func truthWriterSetMatchesTheContract() throws {
        let found = try Set(ModelContractDetector.truthWriters().map(\.file))
        let missing = Self.declaredTruthWriters.subtracting(found)
        let extra = found.subtracting(Self.declaredTruthWriters)
        #expect(
            missing.isEmpty,
            Comment(rawValue: "the contract names truth writers the tree does not show: \(missing.sorted())")
        )
        #expect(
            extra.isEmpty,
            Comment(rawValue: "the tree shows truth writers the contract does not name: \(extra.sorted())")
        )
    }

    /// ⇒ AND THE BOARD AND THE PHONE CLIENT WRITE NO TRUTH: = = they
    /// are readers of the desktop app's library, = = so a truth writer
    /// there would be a second owner.
    @Test("No board or mobile source writes a truth path")
    func clientsWriteNoTruth() throws {
        let found = try ModelContractDetector.truthWriters().map(\.file)
        let clients = found.filter { $0.hasPrefix("Board/") || $0.hasPrefix("Mobile/") }
        #expect(clients.isEmpty, Comment(rawValue: "a client writes a truth path: \(clients)"))
    }

    /// ⇒ THE RETIRED CLAIMS STAY RETIRED: = = a retraction that can
    /// come back is not a retraction.
    @Test("No retired claim is in the source it lived in")
    func retiredClaimsStayRetired() throws {
        for claim in Self.retiredClaims {
            let source = try SourceLocator.read(claim.file)
            #expect(
                !source.contains(claim.phrase),
                Comment(rawValue: "\(claim.file) carries the retired claim: \(claim.phrase)")
            )
        }
    }

    /// ⇒ THE LIVENESS TABLE MATCHES THE TREE: = = each class reaches
    /// the layers the contract says it reaches.
    @Test("Each declared class reaches the layers the contract declares")
    func livenessMatchesTheContract() throws {
        let declared = try ModelContractDetector.declaredClasses()
        #expect(
            declared.count == 21,
            Comment(rawValue: "the schema declares \(declared.count) classes, and the contract names 21")
        )
        #expect(
            Set(declared) == Set(Self.declaredLiveness.keys),
            Comment(rawValue: "the schema's class set differs from the contract's: "
                + "schema-only=\(Set(declared).subtracting(Self.declaredLiveness.keys).sorted()) "
                + "contract-only=\(Set(Self.declaredLiveness.keys).subtracting(declared).sorted())")
        )
        for name in declared {
            let measured = try ModelContractDetector.liveness(of: name, declared: declared)
            let expected = try #require(Self.declaredLiveness[name])
            #expect(
                measured.constructed == expected.constructed,
                Comment(rawValue: "\(name): constructed is \(measured.constructed), the contract says \(expected.constructed)")
            )
            #expect(
                measured.reachable == expected.reachable,
                Comment(rawValue: "\(name): reachable is \(measured.reachable), the contract says \(expected.reachable)")
            )
        }
    }

    /// ⇒ AND THE REACHABLE COUNT IS THE CONTRACT'S: = = 14 classes
    /// reach a live insert, = = and the other 7 do not.
    @Test("Fourteen classes reach a live insert")
    func reachableCountIsFourteen() throws {
        let declared = try ModelContractDetector.declaredClasses()
        var reachable: [String] = []
        for name in declared {
            let measured = try ModelContractDetector.liveness(of: name, declared: declared)
            if measured.reachable {
                reachable.append(name)
            }
        }
        #expect(
            reachable.count == 14,
            Comment(rawValue: "\(reachable.count) classes reach a live insert, and the contract says 14")
        )
    }
}
