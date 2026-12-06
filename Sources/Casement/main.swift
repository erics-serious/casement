import AppKit

// Casement runs as a menu bar app (LSUIElement), without a Dock icon.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
