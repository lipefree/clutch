import SwiftUI

struct OverlayView: View {
    var mode: WindowMode
    let bindings: [Keybinding]
    var layout: WindowLayout = .standard
    var showsBackground = true

    @Environment(\.colorScheme) private var colorScheme
    private var isDark: Bool { colorScheme == .dark }

    private var amber: Color {
        isDark ? Color(red: 1.0, green: 0.77, blue: 0.42) : Color(red: 0.52, green: 0.27, blue: 0)
    }
    private var blue: Color {
        isDark ? Color(red: 0.52, green: 0.79, blue: 1.0) : Color(red: 0.02, green: 0.31, blue: 0.63)
    }
    private var violet: Color {
        isDark ? Color(red: 0.78, green: 0.67, blue: 1.0) : Color(red: 0.38, green: 0.19, blue: 0.66)
    }
    private var mint: Color {
        isDark ? Color(red: 0.55, green: 0.94, blue: 0.81) : Color(red: 0, green: 0.37, blue: 0.29)
    }

    private var cycling: Bool { mode == .focus && layout == .fullscreen }

    private var accent: Color {
        switch mode {
        case .focus: mint
        case .move, .moveToSpace: amber
        case .resize: blue
        case .spaces: violet
        }
    }

    private var directions: [Direction] {
        let keys: [Direction] = mode.usesSpaces || cycling ? [.west, .east] : Direction.allCases
        return keys.filter { direction in
            bindings.contains(mode.movesWindow ? .move(direction) : .focus(direction))
        }
    }

    private var canMove: Bool {
        Direction.allCases.contains { bindings.contains(.move($0)) }
    }

    private var hasActions: Bool {
        canMove || bindings.contains(.enterResize) || bindings.contains(.enterSpaces)
            || bindings.contains(.toggleFullscreen)
    }

    private var divider: some View {
        Rectangle().fill(Color.primary.opacity(0.2)).frame(width: 1, height: 18)
    }

    private func hint(_ key: String, _ label: String, color: Color = .primary) -> some View {
        HStack(spacing: 6) {
            Text(key)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(color)
                .padding(.horizontal, 6)
                .frame(minWidth: 23, minHeight: 22)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(isDark ? Color.black.opacity(0.28) : color.opacity(0.14))
                )

            Text(label)
                .font(.system(size: 13, weight: .medium))
        }
    }

    var body: some View {
        if !showsBackground {
            bar
        } else if #available(macOS 26.0, *) {
            bar.glassEffect(.regular, in: Capsule())
        } else if #available(macOS 12.0, *) {
            bar.background(.regularMaterial, in: Capsule())
        } else {
            bar.background(Capsule().fill(Color(NSColor.windowBackgroundColor)))
        }
    }

    private var bar: some View {
        HStack(spacing: 16) {
            HStack(spacing: 3) {
                Image(systemName: "option")
                if mode.movesWindow {
                    Image(systemName: "shift")
                }
                if mode == .resize {
                    Text("R")
                } else if mode.usesSpaces {
                    Text("S")
                }
            }
            .font(.system(size: 13, weight: .bold))
            .foregroundColor(isDark ? Color(white: 0.1) : .white)
            .padding(.horizontal, 7)
            .frame(minWidth: 44, minHeight: 24)
            .background(RoundedRectangle(cornerRadius: 6).fill(accent))

            divider
            if layout.showsOnlySpaceHints(in: mode) {
                spaceHints
            } else {
                modeHints
            }
        }
        .foregroundColor(.primary)
        .padding(.leading, 10)
        .padding(.trailing, 16)
        .padding(.vertical, 8)
        .fixedSize()
    }

    @ViewBuilder
    private var spaceHints: some View {
        let canSwitch = mode == .focus && bindings.contains(.enterSpaces)
        if canSwitch {
            hint("S", "Switch Space", color: violet)
        }
        if bindings.contains(.enterSpacesWithShift) {
            hint(mode == .move ? "S" : "⇧ S", "Move to Space", color: amber)
        } else if !canSwitch {
            Text("Shortcuts unavailable").font(.system(size: 13))
        }
    }

    @ViewBuilder
    private var modeHints: some View {
        Text(cycling ? "Fullscreen" : mode.rawValue)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(accent)

        if directions.isEmpty {
            Text("Shortcuts unavailable").font(.system(size: 13))
        }

        ForEach(directions, id: \.self) { direction in
            let shortcut = direction.shortcut
            if cycling {
                hint(shortcut.key, direction == .west ? "← Previous" : "→ Next")
            } else if mode.usesSpaces {
                hint(shortcut.key, direction == .west ? "← Previous Space" : "→ Next Space")
            } else {
                hint(shortcut.key, mode == .resize ? shortcut.resizeLabel : shortcut.label)
            }
        }

        if mode == .focus && hasActions {
            divider
            if bindings.contains(.toggleFullscreen) { hint("F", cycling ? "Restore" : "Fullscreen", color: mint) }
            if canMove { hint("⇧ Shift", "Move", color: amber) }
            if bindings.contains(.enterResize) { hint("R", "Resize", color: blue) }
            if bindings.contains(.enterSpaces) { hint("S", "Spaces", color: violet) }
        } else if mode == .move && bindings.contains(.enterSpacesWithShift) {
            divider
            hint("S", "Move to Space", color: violet)
        } else if mode == .spaces && (bindings.contains(.move(.west)) || bindings.contains(.move(.east))) {
            divider
            hint("⇧ Shift", "Move & follow", color: amber)
        }
    }
}
