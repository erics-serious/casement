import AppKit

/// A window shown in the switcher or in Snap Assist.
struct WindowItem {
    let window: AXWindow
    let title: String
    let appName: String
    let icon: NSImage
    let isMinimized: Bool

    var label: String { title.isEmpty ? appName : title }
}

/// Lists the windows of all regular apps on the current Space, most recently used first.
///
/// Titles come from the Accessibility API, so no Screen Recording permission is needed.
enum WindowList {
    static func all(excluding excluded: CGWindowID? = nil) -> [WindowItem] {
        // Front-to-back order of the windows visible on screen.
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let info = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
        var zOrder: [CGWindowID: Int] = [:]
        for (index, entry) in info.enumerated() {
            guard (entry[kCGWindowLayer as String] as? Int) == 0,
                  let number = entry[kCGWindowNumber as String] as? Int else { continue }
            zOrder[CGWindowID(number)] = index
        }

        var ranked: [(rank: Int, item: WindowItem)] = []
        let ownPID = getpid()
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular, !app.isTerminated, app.processIdentifier != ownPID else { continue }
            let appElement = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(appElement, 0.2)
            guard let windows = appElement.value(kAXWindowsAttribute) as? [AXUIElement] else { continue }
            let icon = app.icon ?? NSWorkspace.shared.icon(for: .application)
            let appName = app.localizedName ?? ""

            for element in windows {
                let window = AXWindow(element: element, pid: app.processIdentifier)
                guard window.isStandard else { continue }
                let id = window.windowID
                if let excluded, id == excluded { continue }
                let minimized = window.isMinimized
                let rank: Int
                if let id, let z = zOrder[id] {
                    rank = z
                } else if minimized || app.isHidden {
                    rank = 2_000_000 + ranked.count
                } else {
                    rank = 1_000_000 + ranked.count
                }
                let item = WindowItem(window: window, title: window.title, appName: appName,
                                      icon: icon, isMinimized: minimized)
                ranked.append((rank, item))
            }
        }
        return ranked.sorted { $0.rank < $1.rank }.map(\.item)
    }
}
