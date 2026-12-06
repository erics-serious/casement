import AppKit

/// The translucent rectangle that previews where a dragged window will land.
final class SnapOverlay {
    private let window: NSWindow
    private var targetFrame: CGRect = .zero

    init() {
        window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: true)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle, .fullScreenAuxiliary]

        let blur = NSVisualEffectView()
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = 10
        blur.layer?.masksToBounds = true

        let tint = NSView()
        tint.wantsLayer = true
        tint.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.18).cgColor
        tint.layer?.borderColor = NSColor.white.withAlphaComponent(0.55).cgColor
        tint.layer?.borderWidth = 1
        tint.layer?.cornerRadius = 10
        tint.autoresizingMask = [.width, .height]
        blur.addSubview(tint)

        window.contentView = blur
    }

    var isVisible: Bool { window.isVisible }

    /// Shows the preview at a frame in AppKit coordinates.
    func show(_ frame: CGRect) {
        let inset = frame.insetBy(dx: 6, dy: 6)
        guard inset != targetFrame || !window.isVisible else { return }
        targetFrame = inset

        if !window.isVisible {
            // Grow from the centre of the target, like the Windows preview.
            let start = CGRect(x: inset.midX - 40, y: inset.midY - 40, width: 80, height: 80)
            window.setFrame(start, display: false)
            window.alphaValue = 0
            window.orderFrontRegardless()
            if let tint = window.contentView?.subviews.first { tint.frame = window.contentView!.bounds }
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().setFrame(inset, display: true)
            window.animator().alphaValue = 1
        }
    }

    func hide() {
        targetFrame = .zero
        window.orderOut(nil)
    }
}
