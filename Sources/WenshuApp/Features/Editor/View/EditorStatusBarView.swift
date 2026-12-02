import SwiftUI

/// The editor zone's bottom chrome band (= the document's character
/// count on the left, = the autosave state on the right).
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
                HStack(spacing: DesignTokens.spacingCaption) {
                    SFIcon("text.alignleft", style: .inlineSmall, color: IconColor.primary)
                    Text(wordCountLabel)
                        .font(.callout)
                        .foregroundStyle(.primary)
                        .monospacedDigit()
                }

                Spacer()

                HStack(spacing: DesignTokens.spacingCaption) {
                    SFIcon(autosaveIcon, style: .inlineSmall, color: autosaveColor)
                    Text(autosaveLabel)
                        .font(.callout)
                        .foregroundStyle(autosaveColorShapeStyle)
                }
            }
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

    /// Autosave icon name (= the deterministic state machine = the
    /// band shows one of three SF Symbols).
    private var autosaveIcon: String {
        if isAutosaving {
            return "clock"
        }
        if isDirty {
            return "circle.fill"
        }
        return "checkmark.circle"
    }

    /// Autosave color (= the band's icon tint).
    private var autosaveColor: IconColor {
        if isAutosaving {
            return .secondary
        }
        if isDirty {
            return .orange
        }
        return .green
    }

    /// Autosave color as a `Color` (= for `.foregroundStyle(...)`,
    /// which takes a `ShapeStyle`; = `IconColor` is not one).
    private var autosaveColorShapeStyle: Color {
        if isAutosaving {
            return .secondary
        }
        if isDirty {
            return .orange
        }
        return .secondary
    }

    /// Autosave label (= "Saved" / "Unsaved" / "Saving...").
    private var autosaveLabel: String {
        if isAutosaving {
            return String(localized: "editor.statusBar.autosave.saving")
        }
        if isDirty {
            return String(localized: "editor.statusBar.autosave.unsaved")
        }
        return String(localized: "editor.statusBar.autosave.saved")
    }
}
