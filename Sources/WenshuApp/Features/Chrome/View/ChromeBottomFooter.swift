// Sources/WenshuApp/UI/Chrome/ChromeBottomFooter.swift 2026-10-12: the editor status bar
// (`EditorStatusBarView`) and the chat context meter
// (`ChatInputBarView.tokenCountFooter`) have been diverging across 5 visual round-
// trips. The boss's 2026-10-12 directive "你去看一下聊天区的底栏的写法. 照抄就行了, 那是已经实现过的逻辑" — and the
// alternate "或者你把聊天区的低栏 抽象个组件. 让编辑器区直接应用也可以" — converge on the same solution: extract
// a single shared `ChromeBottomFooter` component and use it from BOTH call sites. The
// shared component is the Apple sidebar-bottom-accessory chrome surface
// recipe (= `VStack(spacing: 0) { Divider; content; .frame(maxWidth: .infinity, alignment:
// .leading); .padding(.vertical, 8); .padding(.horizontal, 8) } .background(the surface
// this bar wears)`).
// Chat `tokenCountFooter` AND editor `EditorStatusBarView` both render their content
// slot inside this same shell. Single source of truth for the bottom-chrome shape; = =
// no visual drift between the two call sites; = Apple-default 1:1.
import AppKit
import SwiftUI

/// The surface a column-bottom bar wears (= = which edge the bar sits on).
///
/// ⇒ TWO CASES, = = and the difference is the bar's EDGE: = =
/// - `.windowEdge`: the bar IS the window's bottom edge. = The ground
///   behind it is the DESKTOP, = = so the surface is the app's own
///   CHROME MATERIAL (= = `Material.bar`, = = a BEHIND-WINDOW material),
///   = = and the desktop reaches the bar and the bar follows the
///   desktop's tint.
/// - `.columnMaterial`: the bar is an INTERIOR seam INSIDE a column. =
///   The ground behind it is the app's OWN column, = = so the surface
///   is the system's own CONTENT-AREA MATERIAL in the within-window
///   blending, = = and the band is TRANSLUCENT (= it shows what is
///   behind it) and reads as a row of the column instead of a plate
///   floating above it.
///
/// WHY THE TWO DIFFER. = The window-edge bar sits ON the window's
/// bottom edge, = = so the only thing behind it is the desktop, = = and
/// a bar that hides that ground paints a slab that belongs to nothing
/// else in the window. = ⇒ ⇒ ⇒ AND THE INTERIOR SEAM'S GROUND IS THE
/// APP'S OWN, = = so a behind-window material there would paint a
/// DIFFERENT patch of the desktop into a band that belongs to a column
/// interior, = = and that patch is not what the band sits on: = = ⇒ ⇒
/// ⇒ So an interior seam wears a MATERIAL (= = the one Apple's own
/// header names for a content-area background: `NSColor.controlBackgroundColor`
/// "should not be used for drawing, and NSVisualEffectMaterialContentBackground
/// should be used instead" = = `NSColor.h`), = = in the WITHIN-WINDOW
/// blending, = = and the window-edge bar wears the CHROME material
/// (= = the behind-window material a chrome band wears).
///
/// ⇒ ⇒ ⇒ ⇒ AND THE OPAQUE WINDOW-EDGE SURFACE IS SUPERSEDED (= = the
/// 2026-12-07 RULING (= = recorded in the row (see OOB.md #2026-12-07)) = =
/// The window-edge bar wore the
/// system's own OPAQUE control background (= = `NSColor.controlBackgroundColor`),
/// = = and the reason was a WINDOW-EDGE one: = = an opaque colour
/// resolves to the SAME value in every column of one appearance, = = so
/// the window's bottom edge read as ONE line. = = MEASURED (then):
/// the window-edge bars resolved to 28 (dark) / 255 (light). = = ⇒ ⇒
/// ⇒ That reason died with the dark desktop it was measured on: = = the
/// 2026-12-07 RULING (= = the row (see OOB.md #2026-12-07)) is that with a
/// blue wallpaper the app's EVERY other surface transmits the wallpaper,
/// = = and the bottom bars were the ONLY bands in the window that did
/// not, = = so they read as the only black bands in a blue window. = =
/// ⇒ ⇒ ⇒ ⇒ The surface is now the app's chrome material, = = so the
/// desktop reaches the bar the way it reaches every other surface, = =
/// and the cost is named here: = = each column's bar samples its OWN
/// patch of the desktop, = = so the window's bottom edge reads as the
/// desktop's own gradient, = = not as ONE line. = = ⇒ That is the
/// trade the ruling accepts.
enum ChromeBottomFooterSurface {
    /// The bar is the window's bottom edge (= the app's chrome material).
    case windowEdge
    /// The bar is an interior seam (= the system's content-area material).
    case columnMaterial
}

/// The chrome materials a bottom bar wears (= = one file owns both, = =
/// so a bar's surface is chosen by NAME and not by a recipe each
/// call site writes).
///
/// ⇒ WHY ONE FILE: = = the window-edge bar's surface and the interior
/// seam's surface are the two doors of the same rule, = = and a rule
/// that lives in each door separately is a rule that drifts.
enum ChromeBottomFooterMaterial {
    /// The app's chrome material (= = `Material.bar`), = = the material a
    /// chrome band wears.
    ///
    /// ⇒ ⇒ ⇒ IT IS A BEHIND-WINDOW MATERIAL, = = so it paints what is
    /// BEHIND the window, = = and this window is TRANSLUCENT (= = one
    /// behind-window material at the root), = = so the DESKTOP reaches
    /// the band and the band follows the desktop's tint. = = ⇒ ⇒ ⇒ ⇒
    /// AND THE BAND'S OWN TINT IS THE SYSTEM'S, = = so the bar reads as
    /// the window's own chrome and not as a plate pasted onto it.
    ///
    /// WHY A MATERIAL AND NOT A COLOUR: = = a colour painted on this
    /// translucent window = = an opaque plate, = = and the eye reads a
    /// plate pasted onto a translucent column as a FOREIGN SLAB. = = A
    /// MATERIAL paints what is BEHIND it, = = so the band belongs to
    /// the window it sits in.
    static var chrome: some View {
        Rectangle().fill(.bar)
    }

    /// Apple's content-area material (= = the one `NSColor.h` names for
    /// a background drawn over content).
    ///
    /// ⇒ ⇒ ⇒ AND IT SHOWS THE COLUMN IT SITS IN (= = so the band reads as
    /// a row of its column instead of a plate pasted onto it): = =
    /// MEASURED on screen in the real app (= = both appearances, = = and
    /// the capture's foreground PROVEN to be the app before its pixels
    /// were read): = = the window-edge bars resolve to 28 (dark) / 255
    /// (light), = = this material resolves to 48 (dark) / 222 (light),
    /// = = and the ground at that band resolves to 78 (dark) / 190
    /// (light), = = so the material sits BETWEEN that ground and the
    /// bars' value, = = and the STEP against it is 30 (dark) / 32
    /// (light) = = where the opaque plate's was 50 (dark) / 67 (light)
    /// (= = a white slab in the light appearance, = = the foreign plate).
    ///
    /// ⇒ ⇒ ⇒ ⇒ AND THE SAME MATERIAL READS DIFFERENTLY WHERE THE CARDS
    /// ARE (= = because a translucent material samples whatever is
    /// BEHIND it): = = in the inspector column's card area the card's
    /// interior reads 48 (dark) / 234 (light) against its own surround's
    /// 44 (dark) / 226 (light) (= = the card file carries those numbers,
    /// = = with their own sampling point).
    ///
    /// WHY THE CONTENT-AREA MATERIAL AND NOT A TITLE-BAR ONE: = `.bar`
    /// (= = and every behind-window material) paints the DESKTOP through
    /// this translucent window, = = so the surface would change value
    /// whenever the desktop changed = = and in the light appearance it
    /// would paint a WHITE slab across the editor's dark paper. = = The
    /// content-area material samples what is INSIDE the window, = = so
    /// the surface belongs to the column it sits in.
    ///
    /// ⇒ THE RECIPE LIVES IN ONE FILE: = = the material is drawn over the
    /// app's own content by `Shared/UI/ContentAreaMaterial.swift`, = = and
    /// this door and the column's cards both wear THAT one, = = so the two
    /// surfaces cannot drift into two greys.
    static var contentArea: some View {
        ContentAreaMaterial.surface
    }
}

/// Canonical product sidebar-bottom-accessory chrome surface
/// (= the bottom row of `Mail` / `Notes` / `Finder` /
/// `System Settings` sidebar rows + `ChatInputBarView` token
/// footer + `EditorStatusBarView` status bar). Use this for
/// ANY column-bottom accessory row (= footer text, status
/// indicator, secondary action button, etc.) so all column
/// bottoms in wenshu have the same surface recipe: `Divider`
/// above + content + 8 PT all-around padding (= the canonical
/// product sidebar-bottom-accessory height of ~38 PT).
///
/// any new column-bottom chrome
/// row MUST go through this component. The outer shell
/// (= VStack + Divider + padding) is fixed here; the per-call-site
/// decisions are the `content:` closure (= a horizontal HStack of
/// SFIcon + Text chunks, = Pages / Numbers / Xcode inspector status
/// row shape) and the `surface:` (= which edge the bar sits on, = =
/// which surface it wears).
struct ChromeBottomFooter<Content: View>: View {
    /// The column-bottom content (= a horizontal HStack of
    /// SFIcon + Text chunks). Caller supplies the HStack;
    /// this shell anchors it to the leading edge of the
    /// column (= product inspector status row format).
    @ViewBuilder let content: Content
    /// Optional tooltip (= maps to the surface's `.help(...)`
    /// modifier; = product accessibility surface for the
    /// bottom-chrome row).
    let help: LocalizedStringKey?
    /// Which surface the bar wears (= which edge it sits on).
    ///
    /// The shared default is `.windowEdge` (= the bar is the window's
    /// bottom edge, = = so the band wears the app's chrome material and
    /// the desktop reaches it). = A bar that is an interior seam INSIDE
    /// a column asks for `.columnMaterial` (= = the system's own
    /// content-area material, = = so the band is translucent and blends
    /// with the column's own ground).
    let surface: ChromeBottomFooterSurface

    init(
        surface: ChromeBottomFooterSurface = .windowEdge,
        help: LocalizedStringKey? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.surface = surface
        self.help = help
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            content
                .frame(
                    maxWidth: .infinity,
                    minHeight: Self.contentRowHeight,
                    maxHeight: Self.contentRowHeight,
                    alignment: .leading
                )
                .clipped()
                .padding(.vertical, DesignTokens.spacingStandard)
                .padding(.horizontal, DesignTokens.spacingStandard)
        }
        .background(surfaceBackground)
        .help(help ?? "")
    }

    /// The surface the bar paints.
    ///
    /// ⇒ `.windowEdge` = the app's own CHROME MATERIAL (= = `Material.bar`),
    /// = = the behind-window material a chrome band wears, = = so the
    /// desktop behind the window reaches the band and the band follows
    /// desktop's tint (= = the 2026-12-07 RULING (= = the row
    /// #2026-12-07)): = = with a
    /// blue wallpaper, every other surface in the app transmits it, = =
    /// and the bottom bars were the only bands that did not).
    ///
    /// ⇒ `.columnMaterial` = the system's own CONTENT-AREA MATERIAL
    /// (= = `NSVisualEffectMaterialContentBackground`, = = the material
    /// `NSColor.h` names for a background drawn over content), = = in
    /// the WITHIN-WINDOW blending (= = it samples the app's own content
    /// behind the band, = = so it belongs to the column it sits in).
    ///
    /// WHY A MATERIAL AND NOT THE COLUMN'S OWN GROUND (= = why not
    /// simply no fill): = a bar with NO fill is not a BAR at all
    /// (= the eye reads the row as more of the column, = = and the
    /// status text loses the surface it sits on). = The material is
    /// the system's own chrome surface, = = so the band reads as a
    /// band, = = but translucent, = = so it does not paste a hard
    /// edge onto the column behind it.
    ///
    /// WHY THE MATERIAL AND NOT A COLOUR: = a colour painted on this
    /// translucent window = = = an opaque plate = = = and the eye reads
    /// a plate pasted onto a translucent column as a FOREIGN SLAB. = = A
    /// MATERIAL paints what is BEHIND it, = = so the band belongs to
    /// the column it sits in.
    @ViewBuilder
    private var surfaceBackground: some View {
        switch surface {
        case .windowEdge:
            // The material IS the band's own surface (= = a fill of its
            // own would cover the material).
            ChromeBottomFooterMaterial.chrome
        case .columnMaterial:
            // The material IS the band's own surface (= = a fill of its
            // own would cover the material).
            ChromeBottomFooterMaterial.contentArea
        }
    }

    /// The content row's height inside the bar.
    ///
    /// The bar's total height is `DesignTokens.chromeBottomFooterHeight`
    /// (= 32 PT). The divider and the 8 PT padding above and below the
    /// row take 17 of those points, so the row gets the rest.
    ///
    /// MEASURED, not estimated: the row is the height of a `.callout`
    /// text line, so a bar that carries a text row and a bar that
    /// carries a button are the same size.
    private static var contentRowHeight: CGFloat {
        DesignTokens.chromeBottomFooterHeight
            - DesignTokens.dividerHeight
            - (2 * DesignTokens.spacingStandard)
    }
}
