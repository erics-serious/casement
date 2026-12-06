import AppKit
import Carbon.HIToolbox

/// An Alt+Tab style switcher that cycles through windows (not apps).
///
/// A quick tap switches to the previous window without showing anything;
/// holding the modifier shows the panel after a short delay.
final class WindowSwitcher {
    private let panel = TilePanel()
    private var items: [WindowItem] = []
    private var index = 0
    private var showWork: DispatchWorkItem?
    private let maxItems = 40

    /// True from the first Tab press until the modifier is released.
    private(set) var isActive = false

    /// Opens the switcher, or moves the selection if it is already open.
    func advance(reverse: Bool) {
        guard isActive else {
            begin(reverse: reverse)
            return
        }
        step(reverse ? -1 : 1)
    }

    private func begin(reverse: Bool) {
        items = Array(WindowList.all().prefix(maxItems))
        guard !items.isEmpty else { return }
        isActive = true
        if items.count == 1 {
            index = 0
        } else {
            index = reverse ? items.count - 1 : 1
        }
        let work = DispatchWorkItem { [weak self] in self?.showPanel() }
        showWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }

    private func showPanel() {
        guard isActive else { return }
        let screen = Geometry.screen(containing: NSEvent.mouseLocation) ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let size = panel.load(items, maxWidth: visible.width * 0.85, maxHeight: visible.height * 0.85)
        for (i, tile) in panel.tiles.enumerated() {
            tile.onClick = { [weak self] in
                self?.index = i
                self?.commit()
            }
            tile.onHover = { [weak self] in
                self?.index = i
                self?.updateSelection()
            }
        }
        updateSelection()
        panel.show(at: CGRect(x: visible.midX - size.width / 2, y: visible.midY - size.height / 2,
                              width: size.width, height: size.height))
    }

    private func step(_ delta: Int) {
        guard !items.isEmpty else { return }
        index = (index + delta + items.count) % items.count
        updateSelection()
    }

    private func updateSelection() {
        for (i, tile) in panel.tiles.enumerated() {
            tile.isSelected = i == index
        }
    }

    /// Switches to the selected window.
    func commit() {
        guard isActive else { return }
        let target = items.indices.contains(index) ? items[index] : nil
        close()
        target?.window.focus()
    }

    func cancel() {
        close()
    }

    private func close() {
        isActive = false
        showWork?.cancel()
        showWork = nil
        panel.hide()
        items = []
    }

    // MARK: - Keyboard (called from the event tap)

    /// Handles keys while the switcher is open. Returns true if the key was used.
    func handleKey(_ keyCode: Int, flags: CGEventFlags) -> Bool {
        guard isActive else { return false }
        switch keyCode {
        case kVK_Tab:
            let reverse = flags.contains(.maskShift)
            DispatchQueue.main.async { self.advance(reverse: reverse) }
        case kVK_LeftArrow, kVK_UpArrow:
            DispatchQueue.main.async { self.step(-1) }
        case kVK_RightArrow, kVK_DownArrow:
            DispatchQueue.main.async { self.step(1) }
        case kVK_Escape:
            DispatchQueue.main.async { self.cancel() }
        case kVK_Return, kVK_ANSI_KeypadEnter, kVK_Space:
            DispatchQueue.main.async { self.commit() }
        default:
            return false
        }
        return true
    }

    /// Commits the selection once the modifier key is released.
    func modifiersChanged(_ flags: CGEventFlags, modifier: CGEventFlags) {
        guard isActive, !flags.contains(modifier) else { return }
        DispatchQueue.main.async { self.commit() }
    }
}
