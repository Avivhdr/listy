import CoreGraphics

// =============================================
// PanelLayout
// =============================================
//
// Where the panel sits on a screen. By default it is centred horizontally, and its top edge sits at
// a fixed height in the upper part of the screen, like Spotlight. Once the user drags it, it sits
// at the remembered top-centre point instead. Either way the capture field is in the same place
// every time, a wider list grows evenly around the centre line, and a longer list grows the panel
// downward. Coordinates are AppKit screen space (origin bottom-left, y up). AppKit-free, so it's
// unit-tested without a window.

enum PanelLayout {

    /// How far down the screen's visible area the panel's top edge sits, as a fraction of its height.
    static let topFraction: CGFloat = 0.22

    /// The tallest the list itself may get before it scrolls, as a fraction of the visible height.
    static let listHeightFraction: CGFloat = 0.5

    /// Frame for a panel of `size` on a screen whose visible area (minus menu bar and Dock) is
    /// `visible`. Its top edge is centred on `topCentre`, or on the default spot when that's `nil`.
    /// The panel is then pushed inside the visible area: sideways if it hangs off an edge, up if
    /// it's too tall to fit below its top edge. If it is wider or taller than the whole visible
    /// area, the leading and top edges win so the capture field stays reachable.
    static func frame(size: CGSize, visible: CGRect, topCentre: CGPoint? = nil) -> CGRect {
        let anchor = topCentre ?? defaultTopCentre(visible: visible)
        var x = anchor.x - size.width / 2
        if x + size.width > visible.maxX { x = visible.maxX - size.width }
        if x < visible.minX { x = visible.minX }
        var y = anchor.y - size.height
        if y < visible.minY { y = visible.minY }
        if y + size.height > visible.maxY { y = visible.maxY - size.height }
        return CGRect(x: x.rounded(), y: y.rounded(), width: size.width, height: size.height)
    }

    /// The top-centre point of a panel at `frame`, which is what gets remembered after a drag.
    static func topCentre(of frame: CGRect) -> CGPoint {
        CGPoint(x: frame.midX, y: frame.maxY)
    }

    /// Where the panel's top edge is centred when the user hasn't moved it.
    static func defaultTopCentre(visible: CGRect) -> CGPoint {
        CGPoint(x: visible.midX, y: visible.maxY - visible.height * topFraction)
    }

    /// Which of `screens` (their full frames) holds `point`, edges included: a panel pushed against
    /// the top of a screen without a menu bar has its top-centre exactly on that screen's top edge.
    /// `nil` when the point is on no screen, such as after the display it was on was unplugged.
    static func screenIndex(containing point: CGPoint, in screens: [CGRect]) -> Int? {
        screens.firstIndex { point.x >= $0.minX && point.x <= $0.maxX && point.y >= $0.minY && point.y <= $0.maxY }
    }

    /// The list's height cap on a screen with this visible area.
    static func maxListHeight(visible: CGRect) -> CGFloat {
        (visible.height * listHeightFraction).rounded()
    }
}
