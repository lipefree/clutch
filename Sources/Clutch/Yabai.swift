import Foundation

enum Yabai {
    private static let queue = DispatchQueue(label: "Clutch.yabai", qos: .userInitiated)
    static let executable = ["/opt/homebrew/bin/yabai", "/usr/local/bin/yabai"]
        .first { FileManager.default.isExecutableFile(atPath: $0) }

    // Keep queries and actions in keypress order without blocking the overlay.
    private static func enqueue(_ action: @escaping @Sendable () throws -> Void) {
        queue.async {
            do {
                try action()
            } catch {
                print("Could not run yabai: \(error.localizedDescription)")
            }
        }
    }

    static func perform(_ mode: WindowMode, direction: Direction) {
        enqueue {
            switch mode {
            case .focus:
                try focus(direction, lookup: tile) { try run($0) }
            case .move:
                try run(["window", "--swap", direction.rawValue])
            case .resize:
                try resize(direction)
            case .spaces, .moveToSpace:
                try changeSpace(direction, movingWindow: mode.movesWindow)
            }
        }
    }

    static func toggleFullscreen() {
        enqueue { try run(["window", "--toggle", "zoom-fullscreen"]) }
    }

    static func readLayout(_ update: @escaping @MainActor @Sendable (WindowLayout) -> Void) {
        queue.async {
            // If yabai is unavailable, keep the full list of shortcuts discoverable.
            let layout = (try? currentLayout()) ?? .standard
            DispatchQueue.main.async { update(layout) }
        }
    }

    private static func currentLayout() throws -> WindowLayout {
        guard let focused = try tile() else { return .standard }
        if focused.zoomed { return .fullscreen }
        let bounds: TileBounds? = try query(["--spaces", "first-window,last-window", "--space"], quiet: true)
        return bounds?.onlyTile == focused.id ? .singleTile : .standard
    }

    struct TileBounds: Decodable {
        let first: UInt32
        let last: UInt32

        // These IDs describe the two ends of the tiling tree. An empty tree returns two zeros.
        var onlyTile: UInt32? { first != 0 && first == last ? first : nil }

        enum CodingKeys: String, CodingKey {
            case first = "first-window"
            case last = "last-window"
        }
    }

    struct Tile: Decodable {
        let id: UInt32
        let zoomed: Bool

        enum CodingKeys: String, CodingKey {
            case id
            case zoomed = "has-fullscreen-zoom"
        }
    }

    private static func tile(_ selector: String? = nil) throws -> Tile? {
        let args = ["--windows", "id,has-fullscreen-zoom", "--window"]
        return try query(args + (selector.map { [$0] } ?? []), quiet: true)
    }

    static func focus(
        _ direction: Direction,
        lookup: (String?) throws -> Tile?,
        command: ([String]) throws -> Bool
    ) throws {
        guard let current = try lookup(nil), current.zoomed else {
            _ = try command(["window", "--focus", direction.rawValue])
            return
        }

        // Follow the BSP tile order, including vertically split windows, and wrap.
        guard direction == .west || direction == .east else { return }
        let backward = direction == .west
        guard let next = try lookup(backward ? "prev" : "next") ?? lookup(backward ? "last" : "first"),
              next.id != current.id else { return }

        // Expand behind the current window before raising it, so the tiles stay covered.
        let zoom = ["window", String(next.id), "--toggle", "zoom-fullscreen"]
        guard try next.zoomed || command(zoom) else { return }
        var switched = false
        defer {
            if !switched && !next.zoomed { _ = try? command(zoom) }
        }
        guard try command(["window", "--focus", String(next.id)]),
              try waitUntil({ try lookup(nil)?.id == next.id }) else { return }
        switched = true
        _ = try command(["window", String(current.id), "--toggle", "zoom-fullscreen"])
    }

    private struct Window: Decodable {
        let id: UInt32
        let space: Int
        let sticky: Bool

        enum CodingKeys: String, CodingKey {
            case id, space
            case sticky = "is-sticky"
        }
    }

    struct Space: Decodable {
        let index: Int
        let fullscreen: Bool
        let focused: Bool

        enum CodingKeys: String, CodingKey {
            case index
            case fullscreen = "is-native-fullscreen"
            case focused = "has-focus"
        }

        // Both actions use the same destinations. Native fullscreen Spaces can't accept windows.
        func adjacentDesktop(_ direction: Direction, in spaces: [Space]) -> Int? {
            let desktops = spaces.filter { !$0.fullscreen }.map(\.index)
            switch direction {
            case .west: return desktops.filter { $0 < index }.max()
            case .east: return desktops.filter { $0 > index }.min()
            case .north, .south: return nil
            }
        }
    }

    private static func changeSpace(_ direction: Direction, movingWindow: Bool) throws {
        let fields = "index,is-native-fullscreen,has-focus"
        guard let spaces: [Space] = try query(["--spaces", fields, "--display"]),
              let current = spaces.first(where: \.focused),
              let target = current.adjacentDesktop(direction, in: spaces) else { return }

        var movedID: String?
        if movingWindow {
            let windowFields = "id,space,is-sticky"
            guard !current.fullscreen,
                  let window: Window = try query(["--windows", windowFields, "--window"], quiet: true),
                  !window.sticky, window.space == current.index else { return }
            let id = String(window.id)
            guard try run(["window", id, "--space", String(target)]) else { return }

            // macOS may still be moving the window when yabai returns.
            guard try waitUntil({
                let moved: Window? = try query(["--windows", windowFields, "--window", id])
                return moved?.space == target
            }) else {
                print("Could not confirm the move to Space \(target).")
                return
            }
            movedID = id
        }

        guard try run(["space", "--focus", String(target)]) else { return }
        guard try waitUntil({
            let active: Space? = try query(["--spaces", fields, "--space"])
            return active?.index == target
        }) else {
            print("Could not switch to Space \(target).")
            return
        }
        if let movedID { try run(["window", "--focus", movedID]) }
    }

    private static func waitUntil(_ ready: () throws -> Bool) rethrows -> Bool {
        let deadline = DispatchTime.now() + .seconds(1)
        repeat {
            if try ready() { return true }
            Thread.sleep(forTimeInterval: 0.02)
        } while DispatchTime.now() < deadline
        return false
    }

    private static func resize(_ direction: Direction) throws {
        // Keep both edge attempts on the same window even if focus changes.
        struct Target: Decodable { let id: UInt32 }
        guard let window: Target = try query(["--windows", "id", "--window"]) else { return }
        let command = ["window", String(window.id), "--resize"]

        // At a screen boundary, move the opposite edge in the reverse direction.
        let step = 40
        let edges: (primary: String, opposite: String)
        switch direction {
        case .west, .east:
            let dx = direction == .west ? -step : step
            edges = ("right:\(dx):0", "left:\(-dx):0")
        case .north, .south:
            let dy = direction == .north ? -step : step
            edges = ("bottom:0:\(dy)", "top:0:\(-dy)")
        }

        if try !run(command + [edges.primary], quiet: true) {
            try run(command + [edges.opposite])
        }
    }

    private static func query<T: Decodable>(_ arguments: [String], quiet: Bool = false) throws -> T? {
        let output = Pipe()
        guard try run(["query"] + arguments, output: output, quiet: quiet) else { return nil }
        return try JSONDecoder().decode(T.self, from: output.fileHandleForReading.readDataToEndOfFile())
    }

    @discardableResult
    private static func run(_ arguments: [String], output: Pipe? = nil, quiet: Bool = false) throws -> Bool {
        guard let executable else { return false }
        let command = Process()
        command.executableURL = URL(fileURLWithPath: executable)
        command.arguments = ["-m"] + arguments
        if let output { command.standardOutput = output }
        if quiet { command.standardError = FileHandle.nullDevice }
        try command.run()
        command.waitUntilExit()
        return command.terminationStatus == 0
    }
}
