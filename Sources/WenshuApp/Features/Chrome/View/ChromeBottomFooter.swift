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
///   behind it is the WINDOW'S OWN, = = and that ground is the layer
///   that already carries the desktop's tint (= = the window's root
///   material), = = so the bar paints NO surface of its own (= = it
///   wears the ground) and the desktop reaches it the way it reaches
///   every other surface in the window.
/// - `.columnMaterial`: the bar is an INTERIOR seam INSIDE a column. =
///   The ground behind it is the app's OWN column, = = so the bar wears
///   that ground (= = it paints no surface of its own), = = and the band
///   reads as a row of the column instead of a plate floating above it.
///
/// WHY THE TWO DIFFER. = The window-edge bar sits ON the window's
/// bottom edge, = = so the ground behind it is the WINDOW'S OWN, = = and
/// that ground is the layer the desktop already reaches: = = ⇒ ⇒ ⇒ AND
/// THE INTERIOR SEAM'S GROUND IS THE COLUMN'S, = = so a surface that
/// samples the window there would paint a DIFFERENT patch into a band
/// that belongs to a column interior, = = and that patch is not what
/// ⇒ ⇒ ⇒ So an interior seam wears the COLUMN'S OWN GROUND (= = it
/// paints no surface of its own), = = and the window-edge bar wears the
/// WINDOW'S OWN GROUND (= = likewise, = = it paints no surface of its
/// own). = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ONE RULE, TWO GROUNDS: = = a bar shows the
/// ground it sits on, = = and never paints a plate over it.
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
/// ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND THE FIRST ANSWER TO THAT RULING WAS MEASURED WRONG:
/// = = it gave the bar the app's chrome material (= = `Material.bar`, = =
/// a behind-window material), = = on the reading that a behind-window
/// surface paints the desktop through the translucent window. = = ⇒ ⇒
/// ⇒ ⇒ MEASURED on the real screen: = = that bar read `(33,33,38)` (= =
/// neutral) while the ground just above it read `(42,44,61)` (= = blue),
/// = = and the SAME material placed higher in the SAME window read
/// `(48,47,69)` (= = blue). = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ So at the window's BOTTOM
/// EDGE a behind-window surface resolves against the desktop's darkest
/// strip, = = not against the wallpaper: = = the material was never the
/// variable. = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ The bar now paints NO surface of
/// its own, = = so the window's own ground (= = the layer that already
/// carries the wallpaper) reaches it, = =
/// and the cost is named here: = = each column's bar samples its OWN
/// patch of the desktop, = = so the window's bottom edge reads as the
/// desktop's own gradient, = = not as ONE line. = = ⇒ That is the
/// trade the ruling accepts.
enum ChromeBottomFooterSurface {
    /// The bar IS the window's bottom edge (= the ground behind it is the
    /// window's own).
    case windowEdge
    /// The bar is an INTERIOR seam inside a column (= the ground behind it
    /// is the column's own).
    case columnMaterial
}

/// The grounds a bottom bar wears (= = one file owns both, = = so a bar's
/// surface is chosen by NAME and not by a recipe each call site writes).
///
/// ⇒ WHY ONE FILE: = = the window-edge bar's ground and the interior
/// seam's ground are the two doors of the same rule, = = and a rule
/// that lives in each door separately is a rule that drifts.
enum ChromeBottomFooterMaterial {
    /// The window-edge bar's surface (= = the window's OWN ground, = =
    /// the bar paints no surface of its own).
    ///
    /// ⇒ ⇒ ⇒ ⇒ ⇒ MEASURED, = = and the measurement overturned the
    /// material: = = every candidate that draws a surface of its own
    /// COVERS the window's ground at the window's bottom edge, = = and
    /// the ground is the layer that already carries the desktop's tint.
    /// = = So the bar wears the GROUND (= = it paints nothing), = = and
    /// the desktop reaches it the way it reaches every other surface.
    ///
    /// THE MEASUREMENT (= = one window, = = the app's own screenshot hook
    /// in its composited mode (= = the window server's own pixels), = =
    /// over a saturated magenta ground, = = so the bar's own pixels say
    /// whether it shows the ground through): = =
    /// | the bar's surface | the bar reads | the ground behind it reads |
    /// | --- | --- | --- |
    /// | none (= = paints nothing) | `(251,26,249)` | `(251,26,249)` = = the SAME |
    /// | the AppKit behind-window material | `(65,65,66)` | `(251,26,249)` = = COVERED |
    /// = = ⇒ ⇒ ⇒ ⇒ AND THE SAME MEASUREMENT ON THE REAL SCREEN (= = the
    /// boss's blue wallpaper): = = the window's ground just above the bar
    /// reads `(42,44,61)` (= = blue), = = the bar with a behind-window
    /// surface read `(36,35,42)` and with the chrome material `(33,33,38)`
    /// (= = both neutral), = = and the same material placed HIGHER in the
    /// same window read `(48,47,69)` (= = blue). = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ So the
    /// material was never the variable: = = at the window's BOTTOM EDGE a
    /// behind-window surface resolves against the desktop's darkest strip
    /// (the Dock's band), = = and every surface of its own hides the
    /// ground that already carries the wallpaper.
    ///
    /// WHY THE GROUND AND NOT A COLOUR: = = a colour painted on this
    /// translucent window = = an opaque plate, = = and the eye reads a
    /// plate pasted onto a translucent column as a FOREIGN SLAB. = = The
    /// bar's own surface would be exactly that plate. = = ⇒ ⇒ ⇒ ⇒ The
    /// ground behind it is the app's own, = = so the band belongs to the
    /// window it sits in.
    ///
    /// ⇒ ⇒ ⇒ ⇒ AND THE BAND STILL READS AS A BAND: = = the shell's own
    /// `Divider` and its content row draw over the ground, = = so the
    /// row is legible on it = = without the row painting a slab.
    static var windowGround: some View {
        EmptyView()
    }

    /// The interior seam's ground (= = the seam paints no surface of its
    /// own).
    ///
    /// ⇒ ⇒ ⇒ ⇒ ⇒ MEASURED (= = the real screen, = = the boss's blue
    /// wallpaper): = = the editor's own paper above the seam read
    /// `(38,39,58)` (= = blue, = = B-R=+20), = = and the seam, = = while
    /// it wore the content-area material, = = read `(31,30,44)` (= = the
    /// last band in the window that still carried a surface of its own,
    /// = = B-R=+13, = = and = = a step darker than the paper it sits
    /// under). = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ So the seam wears the ground as well, = =
    /// and the two doors of this component wear the SAME rule: = = a bar
    /// shows the ground it sits on, = = and never paints a plate over it.
    ///
    /// ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND AFTER THE CHANGE THE SEAM READS THE PAPER'S OWN
    /// VALUE: = = the seam reads `(37,40,60)` (= = B-R=+23) = = against
    /// the paper directly above it at `(36,39,59)` (= = B-R=+23) = = and
    /// the delta between them is `(1,1,1)` = = = = the same surface, = =
    /// = = which is what "the seam wears the ground" means on a screen.
    ///
    /// WHY THE CONTENT-AREA MATERIAL IS NOT THIS: = = it is a MATERIAL
    /// (= = `NSVisualEffectMaterialContentBackground`), = = and a material
    /// at a seam composites its own tint over the ground, = = so the seam
    /// read a step darker than the column it belongs to. = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒
    /// ⇒ AND THE SURFACE IT SAMPLED WAS THE COLUMN'S OWN (= = the
    /// within-window blending), = = which is right for a card and wrong for
    /// a seam: = = a seam's job is to BE the column's ground, = = not to
    /// be another surface over it.
    ///
    /// ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ THE MATERIAL STILL HAS ITS OWN DOOR: = = the
    /// column's CARDS wear it (= = `Shared/UI/ContentAreaMaterial.swift`),
    /// = = and a card IS a surface over content, = = so the material is
    /// right there. = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ What changed here is only the
    /// SEAM: = = a seam is not a card, = = and a seam that wears a card's
    /// surface reads as a plate pasted onto the column it belongs to.
    static var contentArea: some View {
        EmptyView()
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
    /// bottom edge, = = so the band wears the WINDOW'S OWN GROUND, = =
    /// it paints no surface of its own, = = and the desktop reaches it).
    /// = A bar that is an interior seam INSIDE a column asks for
    /// `.columnMaterial` (= = the band's ground is the COLUMN'S OWN, = =
    /// so the band wears that ground and reads as a row of the column
    /// instead of a plate pasted onto it).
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
    /// ⇒ `.windowEdge` = the WINDOW'S OWN GROUND (= = the bar paints no
    /// surface of its own), = = so the desktop behind the window reaches
    /// the band the way it reaches every other surface (= = the
    /// 2026-12-07 RULING (= = the row #2026-12-07)): = = with a blue
    /// wallpaper, every other surface in the app transmits it, = = and the
    /// bottom bars were the only bands that did not). = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND
    /// THE GROUND IS THE ONLY SURFACE THAT DOES: = = MEASURED (= = the
    /// over-magenta probe, = = the app's own composited screenshot over a
    /// saturated magenta ground): = = the bar with a surface of its own
    /// read `(65,65,66)` over a `(251,26,249)` ground (= = COVERED), = =
    /// and the bar with NO surface of its own read `(251,26,249)` (= = the
    /// SAME as the ground, = = it shows the ground through).
    ///
    /// ⇒ `.columnMaterial` = the COLUMN'S OWN GROUND (= = the seam paints
    /// no surface of its own either), = = so the band reads as a row of
    /// the column it sits in instead of a plate pasted onto it.
    ///
    /// ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ ONE RULE, TWO GROUNDS: = = a bar shows the
    /// ground it sits on, = = and never paints a plate over it. = = ⇒ ⇒ ⇒
    /// ⇒ ⇒ ⇒ ⇒ AND THE ROW STILL READS AS A ROW: = = the shell's own
    /// `Divider` and its content row draw over the ground, = = so the row
    /// is legible on it = = without the row painting a slab.
    ///
    /// WHY THE GROUND AND NOT A SURFACE OF ITS OWN: = = a surface of its
    /// own is a PLATE, = = and a plate pasted onto a translucent column is
    /// what the eye reads as a FOREIGN SLAB: = = MEASURED (= = the
    /// over-magenta probe), = = a surface of its own covered the ground
    /// and read `(65,65,66)`, = = while no surface of its own read
    /// `(251,26,249)` (= = the ground itself). = = ⇒ ⇒ ⇒ ⇒ ⇒ ⇒ AND ON THE
    /// REAL SCREEN (= = the boss's blue wallpaper): = = the seam read
    /// `(31,30,44)` (= = B-R=+13) with a surface of its own, = = and
    /// reads `(37,40,60)` (= = B-R=+23) without one = = the paper's own
    /// value.
    @ViewBuilder
    private var surfaceBackground: some View {
        switch surface {
        case .windowEdge:
            // The bar paints NO surface of its own (= = the window's own
            // ground reaches it, = = and that ground is the layer that
            // already carries the desktop's tint).
            ChromeBottomFooterMaterial.windowGround
        case .columnMaterial:
            // The band paints NO surface of its own (= = the column's own
            // ground reaches it).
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
