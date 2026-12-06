import AppKit

/// The places a window can be snapped to.
enum SnapPosition: Equatable {
    case leftHalf, rightHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case maximized

    var isHalf: Bool { self == .leftHalf || self == .rightHalf }

    var isLeftSide: Bool { self == .leftHalf || self == .topLeft || self == .bottomLeft }
    var isRightSide: Bool { self == .rightHalf || self == .topRight || self == .bottomRight }

    /// The half on the other side of the screen (used by Snap Assist).
    var opposite: SnapPosition? {
        switch self {
        case .leftHalf: return .rightHalf
        case .rightHalf: return .leftHalf
        default: return nil
        }
    }

    /// The target frame inside a screen's visible area (AppKit coordinates).
    func frame(in visible: CGRect) -> CGRect {
        let leftWidth = (visible.width / 2).rounded(.down)
        let rightWidth = visible.width - leftWidth
        let bottomHeight = (visible.height / 2).rounded(.down)
        let topHeight = visible.height - bottomHeight
        let left = visible.minX
        let right = visible.minX + leftWidth
        let bottom = visible.minY
        let top = visible.minY + bottomHeight

        switch self {
        case .maximized:
            return visible
        case .leftHalf:
            return CGRect(x: left, y: bottom, width: leftWidth, height: visible.height)
        case .rightHalf:
            return CGRect(x: right, y: bottom, width: rightWidth, height: visible.height)
        case .topLeft:
            return CGRect(x: left, y: top, width: leftWidth, height: topHeight)
        case .topRight:
            return CGRect(x: right, y: top, width: rightWidth, height: topHeight)
        case .bottomLeft:
            return CGRect(x: left, y: bottom, width: leftWidth, height: bottomHeight)
        case .bottomRight:
            return CGRect(x: right, y: bottom, width: rightWidth, height: bottomHeight)
        }
    }

    /// Target frame on a screen, in AX coordinates.
    func axFrame(on screen: NSScreen) -> CGRect {
        Geometry.flip(frame(in: screen.visibleFrame))
    }
}
