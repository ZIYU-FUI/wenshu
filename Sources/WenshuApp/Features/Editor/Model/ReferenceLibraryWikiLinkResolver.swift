// Sources/WenshuApp/Features/Editor/Model/ReferenceLibraryWikiLinkResolver.swift
//
// WikiLinkResolver conformance that searches wenshu's
// reference-library 4-layer structure for entities matching the
// wiki-link display name. Engine calls this synchronously from the
// styler; wenshu does a single-pass filesystem read (= ~1ms for
// libraries with < 10k entities).
//
// Real API (verified from swift-markdown-engine 0.12.0 source):
//   protocol WikiLinkResolver: Sendable {
//     func resolve(displayName: String, range: NSRange) -> WikiLinkResolution?
//     func name(forID id: String) -> String?
//     func fingerprint() -> AnyHashable
//   }
//   struct WikiLinkResolution: Sendable, Equatable {
//     let id: String      // NON-optional
//     let exists: Bool
//   }
// `name(forID:)` and `fingerprint()` have default implementations on
// the protocol (= we override fingerprint() so a rename refreshes link
// display; name(forID:) default returns nil = renderer falls back to
// the stored label).

import Foundation
import MarkdownEngine

struct ReferenceLibraryWikiLinkResolver: WikiLinkResolver {
    let referenceLibraryRoot: URL  // = library's reference-library/

    func resolve(displayName: String, range: NSRange) -> WikiLinkResolution? {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        // Search entities/ for matching name field (= case-insensitive).
        // Engine guarantees synchronous call (per MarkdownEditorServices
        // doc comment); wenshu resolution is filesystem read = ~1ms.
        let entitiesDir = referenceLibraryRoot.appendingPathComponent("entities")
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: entitiesDir, includingPropertiesForKeys: nil
        ) else {
            return WikiLinkResolution(id: "", exists: false)
        }
        for entry in entries where entry.pathExtension == "json" {
            guard let data = try? Data(contentsOf: entry),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let name = json["name"] as? String,
                  name.caseInsensitiveCompare(trimmed) == .orderedSame,
                  let id = json["id"] as? String else { continue }
            return WikiLinkResolution(id: id, exists: true)
        }
        // Miss: engine stores link as `[[Name]]` (no id) when resolution
        // returns id="" — no id needed because target doesn't
        // exist (= link displays in gray dashed style per engine default).
        return WikiLinkResolution(id: "", exists: false)
    }

    func name(forID id: String) -> String? {
        // Reverse lookup: id -> name. Engine uses this for `[[Name|<id>]]`
        // storage form to render the latest name when the entity has been
        // renamed since the link was written.
        let entitiesDir = referenceLibraryRoot.appendingPathComponent("entities")
        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: entitiesDir, includingPropertiesForKeys: nil
        ) else { return nil }
        for entry in entries where entry.pathExtension == "json" {
            guard let data = try? Data(contentsOf: entry),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let entryID = json["id"] as? String,
                  entryID == id,
                  let name = json["name"] as? String else { continue }
            return name
        }
        return nil
    }

    func fingerprint() -> AnyHashable {
        // Hash of (id + name) for every known entity.
        //
        // The hash is CACHED (= the library's content fingerprint is
        // computed once and reused until the library announces a
        // change). The previous shape read every entity JSON's full
        // bytes on EVERY call, and the engine calls this on every
        // `updateNSView` (= every keystroke, = every parent re-render),
        // so the read was paid per update for a value that changes only
        // when the library's contents change.
        //
        // ⇒ ⇒ AND the cache's freshness is the APP's announcement's
        // job: = renaming an entity rewrites the index this hashes, =
        // and the rename announces it (= `SidebarServiceMutation`),
        // so the next read recomputes and the engine restyles the
        // wiki-links. = ⇒ A rename that did NOT announce would leave
        // this value stale (= and the engine would not restyle), = so
        // the announcement is part of this value's meaning, = not a
        // separate concern.
        LibraryContentFingerprint.wikiFingerprint(
            forEntitiesDirectory: referenceLibraryRoot.appendingPathComponent("entities")
        )
    }
}
