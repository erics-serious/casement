import AppKit

/// Coordinate helpers.
///
/// AppKit (NSScreen, NSEvent) uses a bottom-left origin; the Accessibility and
/// CoreGraphics APIs use a top-left origin anchored to the primary screen.
enum Geometry {
    static var primaryHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 0
    }

    /// Converts a rect between AppKit and AX coordinates (the conversion is its own inverse).
    static func flip(_ rect: CGRect) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// Converts a point between AppKit and AX coordinates.
    static func flip(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: primaryHeight - point.y)
    }

    /// The screen under an AppKit point.
    static func screen(containing point: CGPoint) -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? NSScreen.main
    }

    /// The screen that shows the largest part of a window (frame in AX coordinates).
    static func screen(forWindowFrame axFrame: CGRect) -> NSScreen? {
        let frame = flip(axFrame)
        var best: NSScreen?
        var bestArea: CGFloat = -1
        for screen in NSScreen.screens {
            let overlap = screen.frame.intersection(frame)
            let area = overlap.isNull ? 0 : overlap.width * overlap.height
            if area > bestArea {
                bestArea = area
                best = screen
            }
        }
        if bestArea <= 0 {
            return screen(containing: CGPoint(x: frame.midX, y: frame.midY))
        }
        return best
    }

    /// Screens ordered from left to right.
    static var screensLeftToRight: [NSScreen] {
        NSScreen.screens.sorted { $0.frame.minX < $1.frame.minX }
    }

    /// The neighbouring screen to the left (-1) or right (+1).
    static func neighbor(of screen: NSScreen, step: Int, wrap: Bool) -> NSScreen? {
        let screens = screensLeftToRight
        guard screens.count > 1, let index = screens.firstIndex(of: screen) else { return nil }
        let next = index + step
        if next >= 0 && next < screens.count { return screens[next] }
        guard wrap else { return nil }
        return screens[(next + screens.count) % screens.count]
    }
}

extension CGRect {
    /// Loose comparison: apps such as terminals round their size to a character grid.
    func roughlyEquals(_ other: CGRect, originTolerance: CGFloat = 24, sizeTolerance: CGFloat = 64) -> Bool {
        abs(minX - other.minX) <= originTolerance &&
            abs(minY - other.minY) <= originTolerance &&
            abs(width - other.width) <= sizeTolerance &&
            abs(height - other.height) <= sizeTolerance
    }
}
