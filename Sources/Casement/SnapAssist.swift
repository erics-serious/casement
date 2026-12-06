import AppKit

/// After a window is snapped to one half, offers the other windows to fill the other half.
final class SnapAssist {
    private let panel = TilePanel()
    private let manager: WindowManager
    private var clickMonitor: Any?

    init(manager: WindowManager) {
        self.manager = manager
    }

    var isVisible: Bool { panel.isVisible }

    func offer(after window: AXWindow, snappedTo position: SnapPosition, on screen: NSScreen) {
        dismiss()
        guard Preferences.snapAssistEnabled, let other = position.opposite else { return }
        let items = Array(WindowList.all(excluding: window.windowID).filter { !$0.isMinimized }.prefix(24))
        guard !items.isEmpty else { return }

        let area = other.frame(in: screen.visibleFrame).insetBy(dx: 12, dy: 12)
        let size = panel.load(items, maxWidth: area.width, maxHeight: area.height)
        for (i, tile) in panel.tiles.enumerated() {
            let item = items[i]
            tile.onClick = { [weak self] in
                self?.dismiss()
                self?.manager.snap(item.window, to: other, on: screen)
                item.window.focus()
            }
            tile.onHover = { [weak self, weak tile] in
                self?.panel.tiles.forEach { $0.isSelected = $0 === tile }
            }
        }
        panel.show(at: CGRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2,
                              width: size.width, height: size.height))

        // A click anywhere else closes the assist, like on Windows.
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.dismiss()
        }
    }

    func dismiss() {
        if let clickMonitor {
            NSEvent.removeMonitor(clickMonitor)
            self.clickMonitor = nil
        }
        if panel.isVisible { panel.hide() }
    }
}
