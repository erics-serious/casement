import AppKit
import ApplicationServices

/// Private but long-standing API that maps an AX window to its CGWindowID.
/// Used by most macOS window managers; there is no public equivalent.
@_silgen_name("_AXUIElementGetWindow")
@discardableResult
private func _AXUIElementGetWindow(_ element: AXUIElement, _ windowID: UnsafeMutablePointer<CGWindowID>) -> AXError

/// Helpers around the Accessibility permission.
enum AccessibilityPermission {
    static var isGranted: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt that points the user to System Settings.
    @discardableResult
    static func request() -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    static func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

// MARK: - Low-level attribute access

extension AXUIElement {
    func value(_ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success else { return nil }
        return value
    }

    func element(_ attribute: String) -> AXUIElement? {
        guard let value = value(attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    func string(_ attribute: String) -> String? {
        value(attribute) as? String
    }

    func bool(_ attribute: String) -> Bool? {
        (value(attribute) as? NSNumber)?.boolValue
    }

    func point(_ attribute: String) -> CGPoint? {
        guard let value = value(attribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero
        return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
    }

    func size(_ attribute: String) -> CGSize? {
        guard let value = value(attribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(value as! AXValue, .cgSize, &size) ? size : nil
    }

    @discardableResult
    func set(_ attribute: String, _ value: CFTypeRef) -> Bool {
        AXUIElementSetAttributeValue(self, attribute as CFString, value) == .success
    }

    func isSettable(_ attribute: String) -> Bool {
        var settable: DarwinBoolean = false
        guard AXUIElementIsAttributeSettable(self, attribute as CFString, &settable) == .success else { return false }
        return settable.boolValue
    }
}

// MARK: - Window wrapper

/// A window of another application, controlled through the Accessibility API.
/// All frames are in AX coordinates: origin at the top-left of the primary screen, y grows downwards.
final class AXWindow {
    let element: AXUIElement
    let pid: pid_t

    init(element: AXUIElement, pid: pid_t) {
        self.element = element
        self.pid = pid
        AXUIElementSetMessagingTimeout(element, 0.5)
    }

    /// The focused window of the frontmost application.
    static func focused() -> AXWindow? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 0.5)
        guard let window = appElement.element(kAXFocusedWindowAttribute) else { return nil }
        return AXWindow(element: window, pid: app.processIdentifier)
    }

    /// The window under a point given in AX coordinates.
    static func at(_ point: CGPoint) -> AXWindow? {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.3)
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &hit) == .success,
              let element = hit else { return nil }
        var pid: pid_t = 0
        AXUIElementGetPid(element, &pid)

        if element.string(kAXRoleAttribute) == kAXWindowRole {
            return AXWindow(element: element, pid: pid)
        }
        if let window = element.element(kAXWindowAttribute) {
            return AXWindow(element: window, pid: pid)
        }
        // Some elements do not expose AXWindow: walk up the hierarchy instead.
        var current = element
        for _ in 0..<25 {
            guard let parent = current.element(kAXParentAttribute) else { break }
            if parent.string(kAXRoleAttribute) == kAXWindowRole {
                return AXWindow(element: parent, pid: pid)
            }
            current = parent
        }
        return nil
    }

    var windowID: CGWindowID? {
        var id: CGWindowID = 0
        return _AXUIElementGetWindow(element, &id) == .success && id != 0 ? id : nil
    }

    var title: String { element.string(kAXTitleAttribute) ?? "" }
    var subrole: String? { element.string(kAXSubroleAttribute) }
    var isMinimized: Bool { element.bool(kAXMinimizedAttribute) ?? false }
    var isFullScreen: Bool { element.bool("AXFullScreen") ?? false }
    var isResizable: Bool { element.isSettable(kAXSizeAttribute) }
    var isMovable: Bool { element.isSettable(kAXPositionAttribute) }

    /// True for ordinary document/app windows (not panels, sheets, popovers...).
    var isStandard: Bool {
        guard let subrole else { return false }
        return subrole == kAXStandardWindowSubrole || subrole == kAXDialogSubrole
    }

    var frame: CGRect? {
        guard let origin = element.point(kAXPositionAttribute),
              let size = element.size(kAXSizeAttribute) else { return nil }
        return CGRect(origin: origin, size: size)
    }

    func setPosition(_ point: CGPoint) {
        var p = point
        if let value = AXValueCreate(.cgPoint, &p) { element.set(kAXPositionAttribute, value) }
    }

    func setSize(_ size: CGSize) {
        var s = size
        if let value = AXValueCreate(.cgSize, &s) { element.set(kAXSizeAttribute, value) }
    }

    /// Moves and resizes the window. Size is applied twice so the frame is right
    /// even when the move crosses displays of different sizes.
    func setFrame(_ frame: CGRect) {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        // "Enhanced user interface" (enabled by VoiceOver-like tools) makes some apps
        // animate every change, which breaks the size/position sequence.
        let enhanced = app.bool("AXEnhancedUserInterface") ?? false
        if enhanced { app.set("AXEnhancedUserInterface", kCFBooleanFalse) }
        setSize(frame.size)
        setPosition(frame.origin)
        setSize(frame.size)
        if enhanced { app.set("AXEnhancedUserInterface", kCFBooleanTrue) }
    }

    func minimize() {
        element.set(kAXMinimizedAttribute, kCFBooleanTrue)
    }

    /// Brings the window (and its application) to the front.
    func focus() {
        if isMinimized { element.set(kAXMinimizedAttribute, kCFBooleanFalse) }
        let runningApp = NSRunningApplication(processIdentifier: pid)
        if runningApp?.isHidden == true { runningApp?.unhide() }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.5)
        app.set(kAXFrontmostAttribute, kCFBooleanTrue)
        element.set(kAXMainAttribute, kCFBooleanTrue)
        AXUIElementPerformAction(element, kAXRaiseAction as CFString)
        runningApp?.activate(options: [])
    }
}
