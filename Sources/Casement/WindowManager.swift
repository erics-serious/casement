import AppKit

/// Keyboard actions, modelled on the Windows key + arrow shortcuts.
enum WindowAction {
    case left, right, up, down
    case moveToPreviousDisplay, moveToNextDisplay
}

/// Snaps, restores and moves windows, and remembers each window's size before it was snapped.
final class WindowManager {
    static let shared = WindowManager()

    private struct SnapRecord {
        var position: SnapPosition
        /// The frame the window actually took after snapping (AX coordinates).
        var snappedFrame: CGRect
        /// The frame to go back to when the window is restored (AX coordinates).
        var restoreFrame: CGRect
    }

    private var records: [CGWindowID: SnapRecord] = [:]

    /// Called after a window was snapped to a half, so Snap Assist can offer the other half.
    var onSnappedToHalf: ((AXWindow, SnapPosition, NSScreen) -> Void)?

    // MARK: - State

    /// Where the window is snapped, or nil if it is floating (or was moved since).
    func position(of window: AXWindow, frame: CGRect? = nil) -> SnapPosition? {
        guard let id = window.windowID, let record = records[id] else { return nil }
        guard let current = frame ?? window.frame else { return nil }
        if current.roughlyEquals(record.snappedFrame) { return record.position }
        records[id] = nil
        return nil
    }

    /// The size to give back to a snapped window, if any.
    func restoreFrame(of window: AXWindow) -> CGRect? {
        guard let id = window.windowID else { return nil }
        return records[id]?.restoreFrame
    }

    func forget(_ window: AXWindow) {
        if let id = window.windowID { records[id] = nil }
    }

    // MARK: - Operations

    /// Snaps a window. `restoreFrame` overrides the frame remembered for a later restore.
    func snap(_ window: AXWindow, to position: SnapPosition, on screen: NSScreen, restoreFrame: CGRect? = nil) {
        guard let id = window.windowID, let current = window.frame else { return }
        let restore: CGRect
        if let restoreFrame {
            restore = restoreFrame
        } else if self.position(of: window, frame: current) != nil, let previous = records[id]?.restoreFrame {
            restore = previous
        } else {
            restore = current
        }

        let target = position.axFrame(on: screen)
        if window.isResizable {
            window.setFrame(target)
        } else {
            // Fixed-size windows are centred in the target area instead.
            window.setPosition(CGPoint(x: target.midX - current.width / 2, y: target.midY - current.height / 2))
        }
        let actual = window.frame ?? target
        records[id] = SnapRecord(position: position, snappedFrame: actual, restoreFrame: restore)
    }

    /// Puts a snapped window back to the size and place it had before.
    func restore(_ window: AXWindow) {
        guard let id = window.windowID, let record = records[id], let current = window.frame else { return }
        records[id] = nil
        var frame = record.restoreFrame
        // If the window now lives on another display, keep its old size but centre it there.
        if let screen = Geometry.screen(forWindowFrame: current),
           Geometry.screen(forWindowFrame: frame) != screen {
            let visible = Geometry.flip(screen.visibleFrame)
            frame.size.width = min(frame.width, visible.width)
            frame.size.height = min(frame.height, visible.height)
            frame.origin = CGPoint(x: visible.midX - frame.width / 2, y: visible.midY - frame.height / 2)
        }
        window.setFrame(frame)
    }

    // MARK: - Keyboard

    func perform(_ action: WindowAction) {
        guard let window = AXWindow.focused(), let frame = window.frame,
              !window.isFullScreen, window.isMovable else {
            NSSound.beep()
            return
        }
        guard let screen = Geometry.screen(forWindowFrame: frame) else { return }
        let current = position(of: window, frame: frame)

        switch action {
        case .left:
            if let current, current.isLeftSide {
                // Already on the left: continue onto the display to the left.
                if let previous = Geometry.neighbor(of: screen, step: -1, wrap: false) {
                    snap(window, to: .rightHalf, on: previous)
                }
            } else if let current, current.isRightSide {
                restore(window)
            } else {
                snap(window, to: .leftHalf, on: screen)
                onSnappedToHalf?(window, .leftHalf, screen)
            }

        case .right:
            if let current, current.isRightSide {
                if let next = Geometry.neighbor(of: screen, step: 1, wrap: false) {
                    snap(window, to: .leftHalf, on: next)
                }
            } else if let current, current.isLeftSide {
                restore(window)
            } else {
                snap(window, to: .rightHalf, on: screen)
                onSnappedToHalf?(window, .rightHalf, screen)
            }

        case .up:
            switch current {
            case .leftHalf: snap(window, to: .topLeft, on: screen)
            case .rightHalf: snap(window, to: .topRight, on: screen)
            case .bottomLeft: snap(window, to: .leftHalf, on: screen)
            case .bottomRight: snap(window, to: .rightHalf, on: screen)
            case .topLeft, .topRight, .maximized: break
            case nil: snap(window, to: .maximized, on: screen)
            }

        case .down:
            switch current {
            case .leftHalf: snap(window, to: .bottomLeft, on: screen)
            case .rightHalf: snap(window, to: .bottomRight, on: screen)
            case .topLeft: snap(window, to: .leftHalf, on: screen)
            case .topRight: snap(window, to: .rightHalf, on: screen)
            case .maximized: restore(window)
            case .bottomLeft, .bottomRight, nil: window.minimize()
            }

        case .moveToPreviousDisplay, .moveToNextDisplay:
            let step = action == .moveToPreviousDisplay ? -1 : 1
            guard let target = Geometry.neighbor(of: screen, step: step, wrap: true) else { return }
            if let current {
                snap(window, to: current, on: target)
            } else {
                move(window, frame: frame, from: screen, to: target)
            }
        }
    }

    /// Moves a floating window to another display, keeping its relative position.
    private func move(_ window: AXWindow, frame: CGRect, from source: NSScreen, to target: NSScreen) {
        let from = Geometry.flip(source.visibleFrame)
        let to = Geometry.flip(target.visibleFrame)
        let width = min(frame.width, to.width)
        let height = min(frame.height, to.height)
        let relX = from.width > frame.width ? (frame.minX - from.minX) / (from.width - frame.width) : 0.5
        let relY = from.height > frame.height ? (frame.minY - from.minY) / (from.height - frame.height) : 0.5
        let x = to.minX + max(0, min(1, relX)) * (to.width - width)
        let y = to.minY + max(0, min(1, relY)) * (to.height - height)
        window.setFrame(CGRect(x: x, y: y, width: width, height: height))
    }
}
