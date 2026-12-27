import AppKit
import SwiftUI

/// The editor zone's bottom chrome band (= the document's character count
/// on the left, = or the standing notice in its place, = the autosave state
/// on the right).
///
/// The band renders what it is given. The count arrives as an `Int`
/// (= the editor zone's own counter already holds it), = and the two
/// autosave flags arrive as values (= the persistence layer owns both
/// flags, = and the dirty flag costs a whole-document comparison).
/// The band measures nothing: = a whole-document scan on every body
/// pass is the editor zone's most expensive avoidable work, = and it
/// would produce the number the counter already has.
struct EditorStatusBarView: View {
    /// The active document's character count (= the editor zone's
    /// counter owns the value; = the band renders it).
    let wordCount: Int
    /// Is the document dirty (= the persistence layer's isDirty).
    ///
    /// The flag arrives as a value: = the dirty check compares the
    /// whole document, = so asking for it once and handing the answer
    /// over keeps the comparison to one per body pass.
    let isDirty: Bool
    /// Is a save currently in flight (= the persistence layer's
    /// autosave-in-progress flag).
    let isAutosaving: Bool
    /// What an external write did to the document's unsaved edits
    /// (= nil = nothing was overwritten, = and the band keeps its two
    /// chunks). Where a copy was moved aside, the band says so, names
    /// the copy, and offers the way to it: = the copy is the only place
    /// those edits still exist, = and a reader who is never told has no
    /// way to find a file whose name is derived from a timestamp.
    let externalChange: EditorExternalChange?

    var body: some View {
        // The shared `ChromeBottomFooter` shell owns the band's shell
        // (= the same shell the chat context meter footer uses; = one
        // canonical bottom chrome). The band's own content is the
        // inspector status row shape (= a count on the left, = the
        // autosave state on the right). No `Spacer(minLength:)` sits
        // between the chunks: = a Spacer's minLength is the HStack's
        // flex baseline, = and SwiftUI reserves it as the row's
        // height, = which made the band taller than the canonical one.
        ChromeBottomFooter(surface: .columnMaterial, help: "editor.statusBar.help") {
            HStack(spacing: DesignTokens.spacingCaption) {
                if let externalChange {
                    conflictChunk(externalChange)
                } else {
                    countChunk
                    Spacer()
                    autosaveChunk
                }
            }
        }
    }

    /// The count's chunk (= what the row shows while nothing is standing in
    /// its place).
    ///
    /// A notice takes the count's room on purpose: = the row is one line, =
    /// and the count is a number the reader can ask for any time, = while the
    /// notice names the only file that still holds an unsaved edit.
    private var countChunk: some View {
        HStack(spacing: DesignTokens.spacingCaption) {
            SFIcon("text.alignleft", style: .inlineSmall, color: IconColor.primary)
            Text(wordCountLabel)
                .font(.callout)
                .foregroundStyle(.primary)
                .monospacedDigit()
        }
    }

    /// The autosave chunk (= the row's right-hand half, = and the half a
    /// standing notice takes the room of).
    ///
    /// It yields for the same reason the count does, and harder: = while a
    /// notice stands the edit is off the document, = so "Saved" is the one
    /// thing in the window that would be false to say.
    private var autosaveChunk: some View {
        HStack(spacing: DesignTokens.spacingCaption) {
            SFIcon(autosaveIcon, style: .inlineSmall, color: autosaveColor)
            Text(autosaveLabel)
                .font(.callout)
                .foregroundStyle(autosaveColorShapeStyle)
        }
    }

    // MARK: - Labels

    /// The count's label (= the number as a product number, = and the
    /// unit the locale reads the count in).
    ///
    /// The number is the only part that changes per render, = so it is
    /// the only part this statement formats; = the unit is a literal, =
    /// so a missing localization entry can never duplicate it.
    ///
    /// This is the statement the body renders, = so a test that reads
    /// this property reads the production path: = a second copy of the
    /// rule could hold the old value while the body renders the new
    /// one, = and then every value-shaped case would stay green.
    var wordCountLabel: String {
        "\(wordCount.formatted(.number)) 字"
    }

    /// Autosave icon name (= the band's one state, = = and the band
    /// shows one of three SF Symbols).
    private var autosaveIcon: String {
        switch autosaveState {
        case .saving: return "clock"
        case .dirty: return "circle.fill"
        case .clean: return "checkmark.circle"
        }
    }

    /// Autosave color (= the band's icon tint).
    ///
    /// = = ⇒ AND THE ICON AND THE LABEL SAY THE SAME THING: = = the
    /// = = clean state is GREEN, = = and every other state reads as the
    /// = = work it names (= = the saving state is the band's quiet
    /// = = grey, = = the dirty state is orange). = = The two used to
    /// = = disagree (= = the icon's clean state was green and the
    /// = = label's clean state was the band's grey), = = so the same
    /// = = moment read as two different things.
    private var autosaveColor: IconColor {
        switch autosaveState {
        case .saving: return .secondary
        case .dirty: return .orange
        case .clean: return .green
        }
    }

    /// Autosave color as a `Color` (= for `.foregroundStyle(...)`,
    /// which takes a `ShapeStyle`; = `IconColor` is not one).
    private var autosaveColorShapeStyle: Color {
        switch autosaveState {
        case .saving: return .secondary
        case .dirty: return .orange
        case .clean: return .green
        }
    }

    /// Autosave label (= "Saved" / "Unsaved" / "Saving...").
    private var autosaveLabel: String {
        switch autosaveState {
        case .saving: return String(localized: "editor.statusBar.autosave.saving")
        case .dirty: return String(localized: "editor.statusBar.autosave.unsaved")
        case .clean: return String(localized: "editor.statusBar.autosave.saved")
        }
    }

    /// The band's ONE autosave state (= = the two flags the host
    /// hands over, = = folded into the three the band shows).
    ///
    /// = = ⇒ AND THE STATE IS ONE VALUE: = = the icon, = = the color
    /// = = and the label read this one, = = so they cannot disagree
    /// = = about what the band is saying. = = A save in flight wins
    /// = = over the dirty flag (= = the band is saving, = = and that
    /// = = is what the reader is told).
    private enum AutosaveState {
        case saving
        case dirty
        case clean
    }

    private var autosaveState: AutosaveState {
        if isAutosaving { return .saving }
        if isDirty { return .dirty }
        return .clean
    }

    // MARK: - External change

    /// The notice's chunk (= a lead that is never cut, = the copy's name, =
    /// and, where a copy exists, = the way to it).
    ///
    /// ⇒ WHY IT SITS IN THIS ROW: = the band is the editor zone's own
    /// status surface, = and the sentence is a status rather than a
    /// decision: = nothing is asked of the reader, = and nothing was
    /// lost. = An alert would interrupt a writer who has to answer it
    /// before going back to the text.
    ///
    /// ⇒ WHY ONE ROW AND NOT A SECOND BAR: = = the band is the window's
    /// one bottom chrome (= `ChromeBottomFooter`'s own contract), = = so a
    /// notice that arrived as a second bar would make two status bars in one
    /// window.
    ///
    /// ⇒ WHY THE SLOT IS SPLIT IN TWO: = = a middle truncation divides its
    /// budget evenly between head and tail, = = so one long Text gives half of
    /// it to whatever it happens to start with. = = Measured 2026-12-04 with
    /// the compiled catalog's own sentence and a real path (152 characters,
    /// 969pt): = = that sentence opens with 44 characters that name nothing,
    /// = = the document's name sits behind them, = = and the tail is the copy's
    /// timestamp, = = so the name was the part cut at 420pt, = = 320pt, = =
    /// 260pt and 220pt alike. = = The lead therefore carries two words under
    /// `fixedSize` (= = it is never cut), = = the subject carries the copy's own
    /// file name (= = the string that says WHICH copy, = = and the one Finder
    /// shows selected), = = and the whole sentence with the whole path is the
    /// tooltip.
    @ViewBuilder
    private func conflictChunk(_ change: EditorExternalChange) -> some View {
        // ⇒ WHY THE ROW CARRIES THE DOCUMENT AND NOTHING ELSE: an exclamation
        // triangle costs 16.5pt of this row's head ink, = and the footer leaves it
        // 184pt at the pane's floor, = and the copy's own file name is 58 characters,
        // which the row cuts to the word `chapter` (= its pixels stop being the name
        // 46.5pt in from en, = 63.0pt from zh, = measured on this row's own columns).
        // The mark says the band has something to say; = the two words after it
        // already say that, = and what only this slot can say is WHICH document. = So
        // the mark goes, = the timestamp goes, = and the name stands whole, = while
        // the lead takes the colour the band uses for what it reports rather than what
        // it says (= `countChunk` is `.secondary` on the same grounds), = and the name
        // stays `.primary` because it is the part a reader has to read.
        let words = HStack(spacing: DesignTokens.spacingCaption) {
            Text(conflictLead(change))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize()
            Text(conflictSubject(change))
                .font(.callout)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
        }

        // ⇒ WHY THE WHOLE NOTICE IS THE BUTTON: = a second icon after the name
        // is a second thing the row has to find room for, = and at the pane's
        // floor that room came out of the name (= the one part that says which
        // copy). = The sentence already points at a file, = so tapping the
        // sentence is the way to it, = and where no copy exists there is no way
        // to offer, = so the same words stand there unclickable.
        Group {
            switch change {
            case let .copied(path):
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting(
                        [URL(fileURLWithPath: path)]
                    )
                } label: {
                    words
                }
                .buttonStyle(.plain)
            case .copyFailed:
                words
            }
        }
        .help(conflictLabel(change))
    }

    /// The notice's lead (= what happened, = in two words).
    ///
    /// It is the only part of the notice nothing cuts, = so it is the part
    /// that still says WHICH half of the story the row tells when the subject
    /// after it has given way: = a copy exists, = or a copy could not be
    /// written.
    func conflictLead(_ change: EditorExternalChange) -> String {
        switch change {
        case .copied:
            return String(localized: "editor.statusBar.externalChange.copy")
        case .copyFailed:
            return String(localized: "editor.statusBar.externalChange.copyFailed")
        }
    }

    /// The notice's subject (= the document the copy was made from).
    ///
    /// The document's name and not the copy's file name: = = the copy is
    /// `<document>.md` + `EditorPersistence.conflictBackupMarker` + a unix time, = =
    /// which is 58 characters, = = and the row is one line of the 184pt the footer
    /// leaves at the pane's floor (= measured with this row's own pixels: the middle
    /// truncation of the raw name stops being the name 46.5pt in from en, = = and
    /// 63.0pt in from zh, = = so what stands on the band is `chapter`, = = a word that
    /// names no chapter the writer wrote). The timestamp is not what the reader is
    /// choosing between (= the tooltip sentence carries the full name, = = and a click
    /// selects that file in Finder), = = so the tail goes and the document's own name
    /// stays.
    func conflictSubject(_ change: EditorExternalChange) -> String {
        switch change {
        case let .copied(path):
            return Self.documentName(ofCopy: URL(fileURLWithPath: path).lastPathComponent)
        case let .copyFailed(reason):
            return reason
        }
    }

    /// The document's name in front of a conflict copy's tail (= the inverse of
    /// what `EditorPersistence` writes). A name with no tail in it is returned
    /// as it came, = so a reason or a hand-typed path is never cut.
    static func documentName(ofCopy name: String) -> String {
        guard let tail = name.range(of: EditorPersistence.conflictBackupMarker) else {
            return name
        }
        return String(name[..<tail.lowerBound])
    }

    /// The notice's sentence (= the whole story, = and now the tooltip).
    /// It is the statement the row hands to the tooltip, = = and it is a
    /// function rather than an in-line string for the same reason
    /// `wordCountLabel` is: = = this is what the band renders, = = so a test
    /// that reads it reads the production path. = = The sentence, the tooltip
    /// and the reveal all read the one value this function was handed, and
    /// each catalog value carries a place for the path or the reason.
    func conflictLabel(_ change: EditorExternalChange) -> String {
        switch change {
        case let .copied(path):
            return String.localizedStringWithFormat(
                NSLocalizedString("workspace.editor.external_change_saved", comment: ""),
                path
            )
        case let .copyFailed(reason):
            return String.localizedStringWithFormat(
                NSLocalizedString("workspace.editor.external_change_save_failed", comment: ""),
                reason
            )
        }
    }
}
