import AppKit

/// The modifier keys that stand in for the Windows key in snap shortcuts.
enum SnapModifier: String, CaseIterable {
    case controlOption
    case controlCommand
    case optionCommand

    var flags: CGEventFlags {
        switch self {
        case .controlOption: return [.maskControl, .maskAlternate]
        case .controlCommand: return [.maskControl, .maskCommand]
        case .optionCommand: return [.maskAlternate, .maskCommand]
        }
    }

    var symbols: String {
        switch self {
        case .controlOption: return "⌃⌥"
        case .controlCommand: return "⌃⌘"
        case .optionCommand: return "⌥⌘"
        }
    }

    var title: String {
        switch self {
        case .controlOption: return "Control + Option (⌃⌥)"
        case .controlCommand: return "Control + Command (⌃⌘)"
        case .optionCommand: return "Option + Command (⌥⌘)"
        }
    }
}

/// The modifier that, held with Tab, opens the window switcher.
enum SwitcherModifier: String, CaseIterable {
    case option
    case command

    var flags: CGEventFlags {
        switch self {
        case .option: return .maskAlternate
        case .command: return .maskCommand
        }
    }

    var symbols: String {
        switch self {
        case .option: return "⌥⇥"
        case .command: return "⌘⇥"
        }
    }

    var title: String {
        switch self {
        case .option: return "Option + Tab (⌥⇥)"
        case .command: return "Command + Tab (⌘⇥), replaces the macOS app switcher"
        }
    }
}

/// User settings, stored in UserDefaults.
enum Preferences {
    private static let defaults = UserDefaults.standard

    private enum Key {
        static let dragSnap = "dragSnapEnabled"
        static let snapAssist = "snapAssistEnabled"
        static let shortcuts = "shortcutsEnabled"
        static let switcher = "switcherEnabled"
        static let snapModifier = "snapModifier"
        static let switcherModifier = "switcherModifier"
    }

    static func registerDefaults() {
        defaults.register(defaults: [
            Key.dragSnap: true,
            Key.snapAssist: true,
            Key.shortcuts: true,
            Key.switcher: true,
            Key.snapModifier: SnapModifier.controlOption.rawValue,
            Key.switcherModifier: SwitcherModifier.option.rawValue,
        ])
    }

    static var dragSnapEnabled: Bool {
        get { defaults.bool(forKey: Key.dragSnap) }
        set { defaults.set(newValue, forKey: Key.dragSnap) }
    }

    static var snapAssistEnabled: Bool {
        get { defaults.bool(forKey: Key.snapAssist) }
        set { defaults.set(newValue, forKey: Key.snapAssist) }
    }

    static var shortcutsEnabled: Bool {
        get { defaults.bool(forKey: Key.shortcuts) }
        set { defaults.set(newValue, forKey: Key.shortcuts) }
    }

    static var switcherEnabled: Bool {
        get { defaults.bool(forKey: Key.switcher) }
        set { defaults.set(newValue, forKey: Key.switcher) }
    }

    static var snapModifier: SnapModifier {
        get { SnapModifier(rawValue: defaults.string(forKey: Key.snapModifier) ?? "") ?? .controlOption }
        set { defaults.set(newValue.rawValue, forKey: Key.snapModifier) }
    }

    static var switcherModifier: SwitcherModifier {
        get { SwitcherModifier(rawValue: defaults.string(forKey: Key.switcherModifier) ?? "") ?? .option }
        set { defaults.set(newValue.rawValue, forKey: Key.switcherModifier) }
    }
}
