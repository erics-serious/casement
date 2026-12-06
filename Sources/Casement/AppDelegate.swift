import AppKit
import Carbon.HIToolbox
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let manager = WindowManager.shared
    private lazy var dragSnapper = DragSnapper(manager: manager)
    private lazy var snapAssist = SnapAssist(manager: manager)
    private let switcher = WindowSwitcher()
    private let keyboardTap = KeyboardTap()

    private var statusItem: NSStatusItem?
    private var permissionTimer: Timer?

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        Preferences.registerDefaults()
        setUpStatusItem()

        let offerAssist: (AXWindow, SnapPosition, NSScreen) -> Void = { [weak self] window, position, screen in
            self?.snapAssist.offer(after: window, snappedTo: position, on: screen)
        }
        manager.onSnappedToHalf = offerAssist
        dragSnapper.onSnappedToHalf = offerAssist

        if AccessibilityPermission.isGranted {
            startServices()
        } else {
            AccessibilityPermission.request()
            waitForPermission()
        }

        // Screens added, removed or rearranged: nothing cached depends on them, but
        // close any open panel so it is not left on a screen that is gone.
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            self?.snapAssist.dismiss()
            self?.switcher.cancel()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        keyboardTap.stop()
        dragSnapper.stop()
    }

    /// Polls until the user grants Accessibility access in System Settings.
    private func waitForPermission() {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] timer in
            guard AccessibilityPermission.isGranted else { return }
            timer.invalidate()
            self?.permissionTimer = nil
            self?.startServices()
        }
    }

    private func startServices() {
        dragSnapper.start()
        keyboardTap.handler = { [weak self] type, event in
            self?.handle(type, event) ?? false
        }
        if !keyboardTap.start() {
            // Can happen right after the permission was granted: try again shortly.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                self?.keyboardTap.start()
            }
        }
    }

    // MARK: - Keyboard shortcuts

    /// Runs inside the event tap: must stay fast. Returns true to swallow the key.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let flags = event.flags.intersection([.maskCommand, .maskControl, .maskAlternate, .maskShift])

        if type == .flagsChanged {
            switcher.modifiersChanged(event.flags, modifier: Preferences.switcherModifier.flags)
            return false
        }
        guard type == .keyDown else { return false }
        let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))

        if switcher.isActive, switcher.handleKey(keyCode, flags: flags) {
            return true
        }

        if keyCode == kVK_Escape, snapAssist.isVisible {
            DispatchQueue.main.async { self.snapAssist.dismiss() }
            return true
        }

        let withoutShift = flags.subtracting(.maskShift)
        let shift = flags.contains(.maskShift)

        if Preferences.switcherEnabled, keyCode == kVK_Tab, withoutShift == Preferences.switcherModifier.flags {
            DispatchQueue.main.async {
                self.snapAssist.dismiss()
                self.switcher.advance(reverse: shift)
            }
            return true
        }

        if Preferences.shortcutsEnabled, withoutShift == Preferences.snapModifier.flags {
            let action: WindowAction?
            switch keyCode {
            case kVK_LeftArrow: action = shift ? .moveToPreviousDisplay : .left
            case kVK_RightArrow: action = shift ? .moveToNextDisplay : .right
            case kVK_UpArrow: action = shift ? nil : .up
            case kVK_DownArrow: action = shift ? nil : .down
            default: action = nil
            }
            if let action {
                DispatchQueue.main.async {
                    self.snapAssist.dismiss()
                    self.manager.perform(action)
                }
                return true
            }
        }
        return false
    }

    // MARK: - Menu bar

    private func setUpStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "rectangle.split.2x2", accessibilityDescription: "Casement")
            button.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let header = NSMenuItem(title: "Casement \(appVersion)", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        if AccessibilityPermission.isGranted {
            let ok = NSMenuItem(title: "Accessibility access: granted", action: nil, keyEquivalent: "")
            ok.isEnabled = false
            menu.addItem(ok)
        } else {
            menu.addItem(item("Grant Accessibility Access…", #selector(grantAccess)))
        }
        menu.addItem(.separator())

        menu.addItem(toggle("Snap windows by dragging to screen edges", Preferences.dragSnapEnabled, #selector(toggleDragSnap)))
        menu.addItem(toggle("Snap Assist (suggest a window for the other half)", Preferences.snapAssistEnabled, #selector(toggleSnapAssist)))
        menu.addItem(toggle("Keyboard snapping (\(Preferences.snapModifier.symbols) + arrows)", Preferences.shortcutsEnabled, #selector(toggleShortcuts)))
        menu.addItem(submenu("Snap shortcut modifier", SnapModifier.allCases.map { modifier in
            let entry = item(modifier.title, #selector(chooseSnapModifier(_:)))
            entry.representedObject = modifier.rawValue
            entry.state = modifier == Preferences.snapModifier ? .on : .off
            return entry
        }))
        menu.addItem(toggle("Window switcher (\(Preferences.switcherModifier.symbols))", Preferences.switcherEnabled, #selector(toggleSwitcher)))
        menu.addItem(submenu("Window switcher shortcut", SwitcherModifier.allCases.map { modifier in
            let entry = item(modifier.title, #selector(chooseSwitcherModifier(_:)))
            entry.representedObject = modifier.rawValue
            entry.state = modifier == Preferences.switcherModifier ? .on : .off
            return entry
        }))
        menu.addItem(.separator())

        menu.addItem(toggle("Launch at Login", SMAppService.mainApp.status == .enabled, #selector(toggleLaunchAtLogin)))
        menu.addItem(item("Keyboard Shortcuts…", #selector(showShortcuts)))
        menu.addItem(item("About Casement", #selector(showAbout)))
        menu.addItem(.separator())
        menu.addItem(item("Quit Casement", #selector(quit), key: "q"))
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: key)
        entry.target = self
        return entry
    }

    private func toggle(_ title: String, _ isOn: Bool, _ action: Selector) -> NSMenuItem {
        let entry = item(title, action)
        entry.state = isOn ? .on : .off
        return entry
    }

    private func submenu(_ title: String, _ items: [NSMenuItem]) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let sub = NSMenu(title: title)
        items.forEach { sub.addItem($0) }
        entry.submenu = sub
        return entry
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    // MARK: - Menu actions

    @objc private func grantAccess() {
        AccessibilityPermission.request()
        AccessibilityPermission.openSettings()
        waitForPermission()
    }

    @objc private func toggleDragSnap() { Preferences.dragSnapEnabled.toggle() }
    @objc private func toggleSnapAssist() { Preferences.snapAssistEnabled.toggle() }
    @objc private func toggleShortcuts() { Preferences.shortcutsEnabled.toggle() }
    @objc private func toggleSwitcher() { Preferences.switcherEnabled.toggle() }

    @objc private func chooseSnapModifier(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let modifier = SnapModifier(rawValue: raw) {
            Preferences.snapModifier = modifier
        }
    }

    @objc private func chooseSwitcherModifier(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let modifier = SwitcherModifier(rawValue: raw) {
            Preferences.switcherModifier = modifier
        }
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            showAlert("Could not change the login item", error.localizedDescription)
        }
    }

    @objc private func showShortcuts() {
        let m = Preferences.snapModifier.symbols
        let s = Preferences.switcherModifier.symbols
        showAlert("Keyboard Shortcuts", """
        \(m) ←    Snap left half (again: next display, from right: restore)
        \(m) →    Snap right half (again: next display, from left: restore)
        \(m) ↑    Maximize, or top quarter when snapped to a half
        \(m) ↓    Restore, bottom quarter, or minimize
        \(m)⇧ ← / →    Move the window to the previous / next display
        \(s)    Switch windows (add ⇧ to go backwards, Esc to cancel)

        Drag a window to the left or right edge to snap it to half the screen, \
        to the top edge to maximize it, or to a corner for a quarter.
        """)
    }

    @objc private func showAbout() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func showAlert(_ title: String, _ message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.runModal()
    }
}
