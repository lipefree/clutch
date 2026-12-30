// ./scripts/demo.sh [focus-move|resize|spaces|fullscreen|all] [--live|--render-only]
// The live pass uses only our windows on empty BSP desktops. The GIFs use the
// same SwiftUI views, without recording the screen or posting keystrokes.
import AppKit
import SwiftUI

struct Failure: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

enum Pane: String, CaseIterable {
    case editor = "Sunset.swift", preview = "Preview"
    var other: Pane { self == .editor ? .preview : .editor }
}

// Spaces runs last so the other demos can share the initial pair of tiles.
private enum Feature: String, CaseIterable {
    case focusMove = "focus-move", resize, fullscreen, spaces
}

struct Scene: Equatable {
    var left: Pane = .editor
    var focused: Pane = .editor
    var mode: WindowMode?
    var tapped: String?
    var resizeSteps = 0
    var expanded = false
    // Relative desktop numbers keep the GIF independent of the user's desktops.
    var space: Int?
    var together = false

    var layout: WindowLayout {
        if expanded { return .fullscreen }
        return space != nil && !together ? .singleTile : .standard
    }

    var tint: Color {
        switch mode {
        case .move, .moveToSpace: Color(0xffc467)
        case .resize: Color(0x85c9ff)
        case .spaces: Color(0xc7abff)
        default: Color(0x80efcd)
        }
    }
}

struct Shot {
    let scene: Scene
    let duration: Int  // hundredths of a second
}

private struct Desktop: Decodable {
    let index: Int
    let type: String
    let windows: [Int]
    let focused: Bool
    enum CodingKeys: String, CodingKey {
        case index, type, windows
        case focused = "has-focus"
    }
}

// yabai controls our windows via Accessibility. The main thread must be able
// to respond to those requests while the command is in flight.
@discardableResult
@concurrent private func yabai(_ args: String...) async throws -> Data {
    guard let path = Yabai.executable else { throw Failure("Install and start yabai first.") }
    let task = Process()
    let pipe = Pipe()
    task.executableURL = URL(fileURLWithPath: path)
    task.arguments = ["-m"] + args
    task.standardOutput = pipe
    try task.run()
    let bytes = pipe.fileHandleForReading.readDataToEndOfFile()
    task.waitUntilExit()
    guard task.terminationStatus == 0 else { throw Failure("yabai failed: \(args.joined(separator: " "))") }
    return bytes
}

private func desktops() async throws -> [Desktop] {
    try JSONDecoder().decode([Desktop].self,
        from: await yabai("query", "--spaces", "index,type,windows,has-focus", "--display"))
}

@MainActor
final class Demo {
    private let overlay = OverlayPanel(bindings: Keybinding.all)
    private let previous = NSWorkspace.shared.frontmostApplication
    private var windows: [Pane: NSWindow] = [:]
    private var shots: [Shot] = []
    private var scene = Scene()
    private var keys = ShortcutState()
    private var desktop = 0
    private var secondDesktop: Int?

    private func wait(_ step: String, _ predicate: () async throws -> Bool) async throws {
        print(step)
        for _ in 0..<60 {
            if try await predicate() { return }
            try await Task.sleep(for: .milliseconds(25))
        }
        for (pane, window) in windows { print(pane, window.frame, window.isKeyWindow) }
        throw Failure("Timed out: \(step). Check yabai and try again.")
    }

    private func showWindows() {
        NSApp.setActivationPolicy(.regular)
        for pane in Pane.allCases {
            let window = NSWindow(contentRect: NSRect(x: 100, y: 100, width: 600, height: 450),
                styleMask: [.titled, .resizable, .closable, .miniaturizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            window.title = pane.rawValue
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isReleasedWhenClosed = false
            window.isRestorable = false
            for button in [NSWindow.ButtonType.closeButton, .zoomButton, .miniaturizeButton] {
                window.standardWindowButton(button)?.isHidden = true
            }
            window.contentView = NSHostingView(rootView: DemoWindow(pane: pane, scene: scene))
            windows[pane] = window
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    private var currentDesktop: Int { scene.space == 2 ? desktop + 1 : desktop }

    private func onDemoSpace() async throws -> Bool {
        try await desktops().first(where: \.focused)?.index == currentDesktop
    }

    private func checkFocus() async throws {
        guard try await onDemoSpace(), windows[scene.focused]?.isKeyWindow == true else {
            throw Failure("Focus left the demo. Stopping without touching any other windows.")
        }
    }

    private func focus(_ window: NSWindow) async throws {
        if !window.isKeyWindow {
            try await yabai("window", "--focus", String(window.windowNumber))
        }
        try await wait("Focus \(window.title)") { window.isKeyWindow }
    }

    private func send(_ window: NSWindow, to target: Int) async throws {
        let id = window.windowNumber
        try await yabai("window", String(id), "--space", String(target))
        try await wait("Move \(window.title) to desktop \(target)") {
            try await desktops().first { $0.index == target }?.windows.contains(id) == true
        }
    }

    private func changeSpace(_ direction: Direction, moving: Bool) async throws {
        let target = direction == .east ? 2 : 1
        guard scene.space != nil, scene.space != target,
              !moving || scene.focused == .preview else {
            throw Failure("The shortcut would leave the two demo Spaces.")
        }
        scene.space = target
        scene.together = moving && target == 2
        scene.left = .editor
        if !moving { scene.focused = scene.focused.other }

        guard let editor = windows[.editor], let preview = windows[.preview] else { return }
        // The overlay is visible on every Space while Option is held.
        let owned = Set([editor.windowNumber, preview.windowNumber, overlay.windowNumber])
        guard let destination = try await desktops().first(where: { $0.index == currentDesktop }),
              destination.type == "bsp", Set(destination.windows).isSubset(of: owned) else {
            throw Failure("The destination is no longer reserved for the demo.")
        }
        if moving { try await send(preview, to: currentDesktop) }
        if try await !onDemoSpace() {
            try await yabai("space", "--focus", String(currentDesktop))
        }
        try await wait("Switch to desktop \(currentDesktop)", onDemoSpace)
        try await focus(scene.focused == .editor ? editor : preview)
        if scene.together {
            try await wait("Tile both windows") {
                editor.frame.maxX <= preview.frame.minX || preview.frame.maxX <= editor.frame.minX
            }
            scene.left = editor.frame.minX < preview.frame.minX ? .editor : .preview
        }
    }

    private func zoom(_ window: NSWindow, expanded: Bool) async throws {
        let id = String(window.windowNumber)
        try await yabai("window", id, "--toggle", "zoom-fullscreen")
        try await wait("\(expanded ? "Expand" : "Restore") \(window.title)") {
            let info = try await yabai("query", "--windows", "id,has-fullscreen-zoom", "--window", id)
            return try JSONDecoder().decode(Yabai.Tile.self, from: info).zoomed == expanded
        }
    }

    private func perform(_ action: ShortcutState.Action, times: Int) async throws {
        let current = windows[scene.focused]
        let other = windows[scene.focused.other]
        switch action {
        case .toggleFullscreen:
            scene.expanded.toggle()
            if let current { try await zoom(current, expanded: scene.expanded) }
        case .perform(.resize, let direction):
            let sign = direction == .east ? 1 : -1
            scene.resizeSteps += sign * times
            if let current {
                let width = current.frame.width
                for _ in 0..<times {
                    try await yabai("window", String(current.windowNumber), "--resize", "right:\(40 * sign):0")
                    try await Task.sleep(for: .milliseconds(55))
                }
                try await wait("Resize \(direction.rawValue)") {
                    (current.frame.width - width) * Double(sign) > 0
                }
            }
        case .perform(let mode, let direction) where mode.usesSpaces:
            try await changeSpace(direction, moving: mode.movesWindow)
        case .perform(let mode, let direction):
            guard (direction == .east && scene.left == scene.focused) ||
                  (direction == .west && scene.left != scene.focused) else {
                throw Failure("The shortcut would leave the two demo windows.")
            }
            if mode == .move {
                scene.left = scene.left.other
                if let current, let other {
                    try await yabai("window", String(current.windowNumber), "--swap", String(other.windowNumber))
                    try await wait("Swap \(direction.rawValue)") {
                        direction == .east ? current.frame.minX >= other.frame.maxX : current.frame.maxX <= other.frame.minX
                    }
                }
            } else {
                scene.focused = scene.focused.other
                if let current, let other {
                    // Match Clutch's fullscreen cycle without exposing the tiles in between.
                    if scene.expanded { try await zoom(other, expanded: true) }
                    try await focus(other)
                    if scene.expanded { try await zoom(current, expanded: false) }
                }
            }
        case .updateOverlay:
            throw Failure("Expected a window action.")
        }
    }

    // Keep held keys across beats, including S when Shift is pressed or released.
    func beat(_ duration: Int, _ mode: WindowMode? = nil, _ tap: Keybinding? = nil, times: Int = 1) async throws {
        let live = !windows.isEmpty
        if live { try await checkFocus() }
        if (scene.mode == .resize) != (mode == .resize) {
            _ = keys.handle(.enterResize, pressed: mode == .resize)
        }
        if (scene.mode?.usesSpaces == true) != (mode?.usesSpaces == true) {
            _ = keys.handle(.enterSpaces, pressed: mode?.usesSpaces == true)
        }
        scene.mode = mode.map { keys.mode(shift: $0.movesWindow) }
        guard scene.mode == mode else { throw Failure("Unexpected shortcut mode.") }
        scene.tapped = nil
        if let tap {
            guard let action = keys.handle(tap, pressed: true) else { throw Failure("Unrecognized shortcut.") }
            _ = keys.handle(tap, pressed: false)
            switch action {
            case .perform(let actual, let direction) where actual == mode: scene.tapped = direction.shortcut.key
            case .toggleFullscreen: scene.tapped = "F"
            default: throw Failure("Shortcut does not match the displayed overlay.")
            }
            try await perform(action, times: times)
            if live { try await checkFocus() }
        }
        shots.append(Shot(scene: scene, duration: duration))
        if live {
            if let mode { overlay.show(mode: mode, layout: scene.layout) } else { overlay.orderOut(nil) }
            for (pane, window) in windows {
                (window.contentView as? NSHostingView<DemoWindow>)?.rootView = DemoWindow(pane: pane, scene: scene)
            }
            try await Task.sleep(for: .milliseconds(duration * 10))
        }
    }

    private func prepare(_ features: [Feature]) async throws {
        let spaces = try await desktops()
        let empty = spaces.filter { $0.type == "bsp" && $0.windows.isEmpty }
        let pair = features.contains(.spaces)
        let choices = empty.filter { space in
            !pair || empty.contains { $0.index == space.index + 1 }
        }
        guard let target = choices.first(where: \.focused) ?? choices.first else {
            let needs = pair ? "two consecutive empty tiled desktops" : "one empty tiled desktop"
            throw Failure("This demo needs \(needs). Use --render-only to skip the live pass.")
        }
        desktop = target.index
        if pair { secondDesktop = desktop + 1 }
        if !target.focused {
            try await yabai("space", "--focus", String(desktop))
            try await wait("Switch to empty desktop", onDemoSpace)
        }
        guard try await desktops().first(where: \.focused)?.windows.isEmpty == true else {
            throw Failure("The demo Space is no longer empty.")
        }
        showWindows()
        let editor = windows[.editor]!, preview = windows[.preview]!
        try await wait("Tile demo windows") {
            editor.frame.maxX <= preview.frame.minX || preview.frame.maxX <= editor.frame.minX
        }
        if editor.frame.minX > preview.frame.minX {
            try await yabai("window", String(editor.windowNumber), "--swap", String(preview.windowNumber))
            try await wait("Place editor on the left") { editor.frame.maxX <= preview.frame.minX }
        }
        try await focus(editor)
    }

    private func restore(_ origin: Int) async throws {
        overlay.orderOut(nil)
        for window in windows.values { window.close() }
        guard let active = try await desktops().first(where: \.focused)?.index,
              active == desktop || active == secondDesktop else { return }
        if origin != active {
            try await yabai("space", "--focus", String(origin))
            try await wait("Return to desktop \(origin)") {
                try await desktops().first(where: \.focused)?.index == origin
            }
        }
        previous?.activate()
    }

    fileprivate func run(_ features: [Feature], live: Bool) async throws {
        var origin: Int?
        var recordings: [(Feature, [Shot])] = []
        do {
            if live {
                guard let start = try await desktops().first(where: \.focused) else {
                    throw Failure("Could not identify the current desktop.")
                }
                origin = start.index
                try await prepare(features)
            }
            for feature in features {
                print("Demo — \(feature.rawValue)")
                shots = []
                if feature == .fullscreen || feature == .spaces {
                    if let preview = windows[.preview] {
                        try await checkFocus()
                        try await focus(preview)
                    }
                    scene.focused = .preview
                }
                if feature == .spaces {
                    scene.space = 1
                    if let editor = windows[.editor], let secondDesktop {
                        try await checkFocus()
                        guard try await desktops().first(where: { $0.index == secondDesktop })?.windows.isEmpty == true else {
                            throw Failure("The second demo Space is no longer empty.")
                        }
                        try await send(editor, to: secondDesktop)
                    }
                }
                let opening = scene
                switch feature {
                case .focusMove: try await focusMove()
                case .resize: try await resize()
                case .fullscreen: try await fullscreen()
                case .spaces: try await spaces()
                }
                guard scene == opening else { throw Failure("The \(feature.rawValue) loop did not close.") }
                recordings.append((feature, shots))
            }
        } catch {
            if let origin { try await restore(origin) }
            throw error
        }
        if let origin { try await restore(origin) }
        for (feature, shots) in recordings {
            try export(shots, to: URL(fileURLWithPath: "docs/\(feature.rawValue).gif"))
        }
    }
}

@main
struct ClutchDemo {
    @MainActor static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        let flags = args.filter { $0.hasPrefix("-") }
        let names = args.filter { !$0.hasPrefix("-") }
        let name = names.first ?? "focus-move"
        let features = name == "all" ? Feature.allCases : [Feature(rawValue: name)].compactMap { $0 }
        guard names.count <= 1, !features.isEmpty,
              flags.isEmpty || flags == ["--live"] || flags == ["--render-only"] else {
            print("Usage: ./scripts/demo.sh [focus-move|resize|spaces|fullscreen|all] [--live|--render-only]")
            exit(flags == ["--help"] ? 0 : 1)
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in
            do {
                try await Demo().run(features, live: flags != ["--render-only"])
                exit(0)
            } catch {
                FileHandle.standardError.write(Data("Demo stopped: \(error.localizedDescription)\n".utf8))
                exit(1)
            }
        }
        app.run()
    }
}
