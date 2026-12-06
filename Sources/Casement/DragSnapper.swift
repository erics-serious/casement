import AppKit

/// Watches mouse drags and snaps windows dropped on a screen edge or corner:
/// left/right edge = half, top edge = maximize, corners = quarters.
final class DragSnapper {
    /// How close (in points) the pointer must be to a screen edge.
    private let edgeThreshold: CGFloat = 5
    /// Size of the corner areas along each edge.
    private let cornerSize: CGFloat = 80

    private let manager: WindowManager
    private let overlay = SnapOverlay()
    private var monitors: [Any] = []

    // State of the current drag.
    private var window: AXWindow?
    private var startFrame: CGRect = .zero
    private var startMouse: CGPoint = .zero // AX coordinates
    private var isMoving = false
    private var restoreFrame: CGRect?
    private var zone: (position: SnapPosition, screen: NSScreen)?
    private var lastProbe: TimeInterval = 0

    /// Called after a window was dropped on a half, so Snap Assist can offer the other half.
    var onSnappedToHalf: ((AXWindow, SnapPosition, NSScreen) -> Void)?

    init(manager: WindowManager) {
        self.manager = manager
    }

    func start() {
        guard monitors.isEmpty else { return }
        let handlers: [(NSEvent.EventTypeMask, (NSEvent) -> Void)] = [
            (.leftMouseDown, { [weak self] _ in self?.mouseDown() }),
            (.leftMouseDragged, { [weak self] _ in self?.mouseDragged() }),
            (.leftMouseUp, { [weak self] _ in self?.mouseUp() }),
        ]
        for (mask, handler) in handlers {
            if let monitor = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: handler) {
                monitors.append(monitor)
            }
        }
    }

    func stop() {
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors.removeAll()
        reset()
    }

    private func reset() {
        window = nil
        isMoving = false
        restoreFrame = nil
        zone = nil
        overlay.hide()
    }

    // MARK: - Events

    private func mouseDown() {
        reset()
        guard Preferences.dragSnapEnabled else { return }
        let mouse = Geometry.flip(NSEvent.mouseLocation)
        guard let candidate = AXWindow.at(mouse),
              candidate.pid != getpid(),
              candidate.isStandard,
              !candidate.isFullScreen,
              let frame = candidate.frame else { return }
        window = candidate
        startFrame = frame
        startMouse = mouse
    }

    private func mouseDragged() {
        guard let window else { return }

        if !isMoving {
            // Wait until the window itself moves (and keeps its size), which tells a
            // title-bar drag apart from a selection drag or a resize.
            let now = ProcessInfo.processInfo.systemUptime
            guard now - lastProbe > 0.03 else { return }
            lastProbe = now
            guard let frame = window.frame else { self.window = nil; return }
            let sameSize = abs(frame.width - startFrame.width) < 1 && abs(frame.height - startFrame.height) < 1
            if !sameSize { self.window = nil; return }
            let moved = abs(frame.minX - startFrame.minX) > 1 || abs(frame.minY - startFrame.minY) > 1
            guard moved else { return }
            isMoving = true
            moveBegan(window, frame: frame)
        }

        updateZone()
    }

    private func mouseUp() {
        defer { reset() }
        guard isMoving, let window, let zone else { return }
        manager.snap(window, to: zone.position, on: zone.screen, restoreFrame: restoreFrame)
        if zone.position.isHalf {
            let position = zone.position
            let screen = zone.screen
            // Let the window settle before offering the other half.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                self?.onSnappedToHalf?(window, position, screen)
            }
        }
    }

    // MARK: - Helpers

    /// Like Windows, dragging a snapped window gives it back its previous size.
    private func moveBegan(_ window: AXWindow, frame: CGRect) {
        guard manager.position(of: window, frame: startFrame) != nil,
              let previous = manager.restoreFrame(of: window) else {
            restoreFrame = startFrame
            return
        }
        manager.forget(window)
        restoreFrame = previous
        guard window.isResizable else { return }
        let ratio = startFrame.width > 0 ? (startMouse.x - startFrame.minX) / startFrame.width : 0.5
        let mouse = Geometry.flip(NSEvent.mouseLocation)
        window.setSize(previous.size)
        window.setPosition(CGPoint(x: mouse.x - ratio * previous.width, y: frame.minY))
    }

    private func updateZone() {
        let mouse = NSEvent.mouseLocation
        guard let screen = Geometry.screen(containing: mouse) else { return }
        let f = screen.frame
        let atLeft = mouse.x <= f.minX + edgeThreshold
        let atRight = mouse.x >= f.maxX - 1 - edgeThreshold
        let atTop = mouse.y >= f.maxY - 1 - edgeThreshold
        let nearTop = mouse.y >= f.maxY - cornerSize
        let nearBottom = mouse.y <= f.minY + cornerSize
        let nearLeft = mouse.x <= f.minX + cornerSize
        let nearRight = mouse.x >= f.maxX - cornerSize

        var position: SnapPosition?
        if atLeft {
            position = nearTop ? .topLeft : (nearBottom ? .bottomLeft : .leftHalf)
        } else if atRight {
            position = nearTop ? .topRight : (nearBottom ? .bottomRight : .rightHalf)
        } else if atTop {
            position = nearLeft ? .topLeft : (nearRight ? .topRight : .maximized)
        }

        guard let position else {
            if zone != nil {
                zone = nil
                overlay.hide()
            }
            return
        }
        zone = (position, screen)
        overlay.show(position.frame(in: screen.visibleFrame))
    }
}
