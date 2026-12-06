import AppKit

/// One window in the switcher or Snap Assist: the app icon and the window title.
final class TileView: NSView {
    static let size = CGSize(width: 136, height: 128)

    var onClick: (() -> Void)?
    var onHover: (() -> Void)?

    var isSelected = false {
        didSet { updateAppearance() }
    }

    init(item: WindowItem) {
        super.init(frame: CGRect(origin: .zero, size: TileView.size))
        wantsLayer = true
        layer?.cornerRadius = 10

        let icon = NSImageView(frame: CGRect(x: (TileView.size.width - 64) / 2, y: 52, width: 64, height: 64))
        icon.image = item.icon
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.alphaValue = item.isMinimized ? 0.6 : 1
        addSubview(icon)

        let label = NSTextField(labelWithString: item.label)
        label.frame = CGRect(x: 6, y: 6, width: TileView.size.width - 12, height: 40)
        label.alignment = .center
        label.font = .systemFont(ofSize: 12, weight: .medium)
        label.textColor = .labelColor
        label.maximumNumberOfLines = 2
        label.lineBreakMode = .byTruncatingTail
        label.cell?.wraps = true
        label.cell?.truncatesLastVisibleLine = true
        addSubview(label)

        toolTip = item.title.isEmpty ? item.appName : "\(item.appName): \(item.title)"
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self, userInfo: nil))
        updateAppearance()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        // Run after the event is handled: the action may tear this view down.
        let action = onClick
        DispatchQueue.main.async { action?() }
    }

    override func mouseEntered(with event: NSEvent) {
        onHover?()
    }

    private func updateAppearance() {
        layer?.backgroundColor = isSelected
            ? NSColor.controlAccentColor.withAlphaComponent(0.45).cgColor
            : NSColor.clear.cgColor
        layer?.borderWidth = isSelected ? 2 : 0
        layer?.borderColor = NSColor.white.withAlphaComponent(0.7).cgColor
    }
}

/// A floating, non-activating HUD panel that lays tiles out in a grid.
final class TilePanel {
    let panel: NSPanel
    private(set) var tiles: [TileView] = []
    private let spacing: CGFloat = 8
    private let padding: CGFloat = 16

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle, .fullScreenAuxiliary]
    }

    var isVisible: Bool { panel.isVisible }

    /// Fills the panel and returns its natural size for the given maximum width.
    @discardableResult
    func load(_ items: [WindowItem], maxWidth: CGFloat, maxHeight: CGFloat) -> CGSize {
        let tile = TileView.size
        let columns = max(1, min(items.count, Int((maxWidth - 2 * padding + spacing) / (tile.width + spacing))))
        let rows = Int((Double(items.count) / Double(columns)).rounded(.up))
        let width = CGFloat(columns) * tile.width + CGFloat(columns - 1) * spacing + 2 * padding
        let fullHeight = CGFloat(rows) * tile.height + CGFloat(max(0, rows - 1)) * spacing + 2 * padding
        let height = min(fullHeight, maxHeight)

        let background = NSVisualEffectView(frame: CGRect(x: 0, y: 0, width: width, height: height))
        background.material = .hudWindow
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 14
        background.layer?.masksToBounds = true

        tiles = items.map { TileView(item: $0) }
        for (index, view) in tiles.enumerated() {
            let column = index % columns
            let row = index / columns
            let x = padding + CGFloat(column) * (tile.width + spacing)
            let y = fullHeight - padding - tile.height - CGFloat(row) * (tile.height + spacing)
            view.frame.origin = CGPoint(x: x, y: y - (fullHeight - height))
            background.addSubview(view)
        }
        panel.contentView = background
        return CGSize(width: width, height: height)
    }

    func show(at frame: CGRect) {
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
        panel.contentView = nil
        tiles = []
    }
}
