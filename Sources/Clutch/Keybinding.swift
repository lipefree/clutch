import Carbon.HIToolbox

enum WindowLayout: Sendable {
    case standard, singleTile, fullscreen

    func showsOnlySpaceHints(in mode: WindowMode) -> Bool {
        self == .singleTile && (mode == .focus || mode == .move)
    }
}

enum WindowMode: String, Sendable {
    case focus = "Focus"
    case move = "Move"
    case resize = "Resize"
    case spaces = "Switch Space"
    case moveToSpace = "Move & follow"

    var usesSpaces: Bool { self == .spaces || self == .moveToSpace }
    var movesWindow: Bool { self == .move || self == .moveToSpace }

    // Shift changes the action while keeping the current destination type.
    var shifted: WindowMode { usesSpaces ? .moveToSpace : .move }
}

struct ShortcutState {
    enum Action: Equatable {
        case updateOverlay
        case perform(WindowMode, Direction)
        case toggleFullscreen
    }

    private var heldModes: [WindowMode] = []
    private var fullscreenKeyDown = false

    func mode(shift: Bool) -> WindowMode {
        let base = heldModes.last ?? .focus
        return shift ? base.shifted : base
    }

    mutating func handle(_ binding: Keybinding, pressed: Bool) -> Action? {
        switch binding {
        case .enterResize, .enterSpaces, .enterSpacesWithShift:
            // Both S shortcuts represent the same physical key, even if Shift changes first.
            let held: WindowMode = binding == .enterResize ? .resize : .spaces
            if pressed {
                guard !heldModes.contains(held) else { return nil }
                heldModes.append(held)
            } else {
                heldModes.removeAll { $0 == held }
            }
            return .updateOverlay
        case .focus(let direction):
            return pressed ? .perform(mode(shift: false), direction) : nil
        case .move(let direction):
            return pressed ? .perform(mode(shift: true), direction) : nil
        case .toggleFullscreen:
            let toggle = pressed && !fullscreenKeyDown
            fullscreenKeyDown = pressed
            return toggle ? .toggleFullscreen : nil
        }
    }
}

enum Direction: String, CaseIterable, Sendable {
    case west, south, north, east

    var shortcut: (code: Int, key: String, label: String, resizeLabel: String) {
        switch self {
        case .west:  (kVK_ANSI_H, "H", "← Left", "Narrower")
        case .south: (kVK_ANSI_J, "J", "↓ Down", "Taller")
        case .north: (kVK_ANSI_K, "K", "↑ Up", "Shorter")
        case .east:  (kVK_ANSI_L, "L", "→ Right", "Wider")
        }
    }
}

enum Keybinding: Equatable, Sendable {
    case focus(Direction)
    case move(Direction)
    case enterResize
    case enterSpaces
    case enterSpacesWithShift
    case toggleFullscreen

    // Resize and Spaces reuse the Option shortcuts, so each physical chord is registered once.
    static let all = Direction.allCases.map(Keybinding.focus)
        + Direction.allCases.map(Keybinding.move)
        + [.enterResize, .enterSpaces, .enterSpacesWithShift, .toggleFullscreen]

    var keyCode: UInt32 {
        switch self {
        case .focus(let direction), .move(let direction): UInt32(direction.shortcut.code)
        case .enterResize: UInt32(kVK_ANSI_R)
        case .enterSpaces, .enterSpacesWithShift: UInt32(kVK_ANSI_S)
        case .toggleFullscreen: UInt32(kVK_ANSI_F)
        }
    }

    var modifiers: UInt32 {
        switch self {
        case .focus, .enterResize, .enterSpaces, .toggleFullscreen: UInt32(optionKey)
        case .move, .enterSpacesWithShift: UInt32(optionKey | shiftKey)
        }
    }

    var description: String {
        switch self {
        case .focus(let direction): "⌥" + direction.shortcut.key
        case .move(let direction): "⌥⇧" + direction.shortcut.key
        case .enterResize: "⌥R"
        case .enterSpaces: "⌥S"
        case .enterSpacesWithShift: "⌥⇧S"
        case .toggleFullscreen: "⌥F"
        }
    }
}
