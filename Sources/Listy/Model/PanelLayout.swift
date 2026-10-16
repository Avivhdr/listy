import CoreGraphics

// =============================================
// PanelLayout
// =============================================
//
// Where the panel sits on a screen. It is centred horizontally, and its top edge sits at a fixed
// height in the upper part of the screen, like Spotlight. The capture field is in the same place
// every time, and a longer list grows the panel downward. Coordinates are AppKit screen space
// (origin bottom-left, y up). AppKit-free, so it's unit-tested without a window.

enum PanelLayout {

    /// How far down the screen's visible area the panel's top edge sits, as a fraction of its height.
    static let topFraction: CGFloat = 0.22

    /// The tallest the list itself may get before it scrolls, as a fraction of the visible height.
    static let listHeightFraction: CGFloat = 0.5

    /// Frame for a panel of `size` on a screen whose visible area (minus menu bar and Dock) is
    /// `visible`. Centred horizontally, top edge at `topFraction`. If the panel is too tall to fit
    /// below that line, it moves up until its bottom is on screen. If it is taller than the whole
    /// visible area, the top edge wins so the capture field stays reachable.
    static func frame(size: CGSize, visible: CGRect) -> CGRect {
        let x = (visible.midX - size.width / 2).rounded()
        let top = visible.maxY - visible.height * topFraction
        var y = top - size.height
        if y < visible.minY { y = visible.minY }
        if y + size.height > visible.maxY { y = visible.maxY - size.height }
        return CGRect(x: x, y: y.rounded(), width: size.width, height: size.height)
    }

    /// The list's height cap on a screen with this visible area.
    static func maxListHeight(visible: CGRect) -> CGFloat {
        (visible.height * listHeightFraction).rounded()
    }
}
