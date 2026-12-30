import Carbon.HIToolbox
import Foundation
import Testing
@testable import Clutch

@Test func holdingSOnlyChangesDirectionKeysUntilRelease() {
    var keys = ShortcutState()
    #expect(keys.handle(.enterSpaces, pressed: true) == .updateOverlay)
    #expect(keys.handle(.focus(.east), pressed: true) == .perform(.spaces, .east))
    #expect(keys.handle(.focus(.east), pressed: false) == nil)
    #expect(keys.handle(.move(.west), pressed: true) == .perform(.moveToSpace, .west))
    #expect(keys.mode(shift: false) == .spaces)
    #expect(keys.handle(.enterSpaces, pressed: false) == .updateOverlay)
    #expect(keys.handle(.focus(.east), pressed: true) == .perform(.focus, .east))
}

@Test func shiftAndSCanBeReleasedInEitherOrder() {
    var keys = ShortcutState()
    _ = keys.handle(.enterSpacesWithShift, pressed: true)
    #expect(keys.mode(shift: true) == .moveToSpace)
    #expect(keys.mode(shift: false) == .spaces)
    _ = keys.handle(.enterSpaces, pressed: false)
    #expect(keys.mode(shift: false) == .focus)

    _ = keys.handle(.enterSpaces, pressed: true)
    #expect(keys.mode(shift: true) == .moveToSpace)
    _ = keys.handle(.enterSpacesWithShift, pressed: false)
    #expect(keys.mode(shift: true) == .move)
    #expect(keys.handle(.move(.east), pressed: true) == .perform(.move, .east))
}

@Test func resizeEndsOnRReleaseAndDirectionKeysStillRepeat() {
    var keys = ShortcutState()
    _ = keys.handle(.enterResize, pressed: true)
    for _ in 0..<3 {
        #expect(keys.handle(.focus(.east), pressed: true) == .perform(.resize, .east))
    }
    #expect(keys.handle(.enterResize, pressed: false) == .updateOverlay)
    #expect(keys.mode(shift: false) == .focus)
}

@Test func releasingAModeRestoresTheOtherHeldKey() {
    var keys = ShortcutState()
    _ = keys.handle(.enterResize, pressed: true)
    _ = keys.handle(.enterSpaces, pressed: true)
    _ = keys.handle(.enterResize, pressed: true) // Auto-repeat of the original key.
    #expect(keys.mode(shift: false) == .spaces)
    _ = keys.handle(.enterSpaces, pressed: false)
    #expect(keys.mode(shift: false) == .resize)
    _ = keys.handle(.enterResize, pressed: false)
    #expect(keys.mode(shift: false) == .focus)
}

@Test func fullscreenTogglesOncePerPressAndKeepsHeldModes() {
    var keys = ShortcutState()
    _ = keys.handle(.enterSpaces, pressed: true)
    #expect(keys.handle(.toggleFullscreen, pressed: true) == .toggleFullscreen)
    #expect(keys.handle(.toggleFullscreen, pressed: true) == nil)
    #expect(keys.handle(.toggleFullscreen, pressed: false) == nil)
    #expect(keys.mode(shift: false) == .spaces)
    #expect(keys.handle(.toggleFullscreen, pressed: true) == .toggleFullscreen)
}

@Test func onlyOneNonemptyTileQualifiesForCompactHints() throws {
    let bounds = try JSONDecoder().decode(
        Yabai.TileBounds.self, from: Data(#"{"first-window":17,"last-window":17}"#.utf8)
    )
    #expect(bounds.onlyTile == 17)
    #expect(Yabai.TileBounds(first: 0, last: 0).onlyTile == nil)
    #expect(Yabai.TileBounds(first: 17, last: 42).onlyTile == nil)
}

@Test func compactHintsOnlyReplaceFocusAndMove() {
    #expect(WindowLayout.singleTile.showsOnlySpaceHints(in: .focus))
    #expect(WindowLayout.singleTile.showsOnlySpaceHints(in: .move))
    #expect(!WindowLayout.singleTile.showsOnlySpaceHints(in: .spaces))
    #expect(!WindowLayout.singleTile.showsOnlySpaceHints(in: .moveToSpace))
    #expect(!WindowLayout.singleTile.showsOnlySpaceHints(in: .resize))
    #expect(!WindowLayout.fullscreen.showsOnlySpaceHints(in: .focus))
    #expect(!WindowLayout.standard.showsOnlySpaceHints(in: .focus))
}

@Test func spacesUsesSWithOrWithoutShift() {
    let shortcuts = Keybinding.all.filter { $0.keyCode == UInt32(kVK_ANSI_S) }
    #expect(shortcuts.filter { $0.modifiers == UInt32(optionKey) } == [.enterSpaces])
    #expect(shortcuts.filter { $0.modifiers == UInt32(optionKey | shiftKey) } == [.enterSpacesWithShift])
    #expect(!Keybinding.all.contains { $0.keyCode == UInt32(kVK_Space) })
}

@Test func shiftMovesWithinTheSelectedMode() {
    #expect(!WindowMode.spaces.movesWindow)
    #expect(WindowMode.spaces.shifted == .moveToSpace)
    #expect(WindowMode.spaces.shifted.movesWindow)
    #expect(WindowMode.focus.shifted == .move)
    #expect(WindowMode.resize.shifted == .move)
}

@Test func desktopNavigationSkipsNativeFullscreenAndStopsAtEdges() {
    let first = Yabai.Space(index: 2, fullscreen: false, focused: false)
    let native = Yabai.Space(index: 3, fullscreen: true, focused: false)
    let current = Yabai.Space(index: 4, fullscreen: false, focused: true)
    let last = Yabai.Space(index: 6, fullscreen: false, focused: false)
    let spaces = [last, current, native, first]
    #expect(current.adjacentDesktop(.west, in: spaces) == 2)
    #expect(current.adjacentDesktop(.east, in: spaces) == 6)
    #expect(first.adjacentDesktop(.west, in: spaces) == nil)
    #expect(last.adjacentDesktop(.east, in: spaces) == nil)
    #expect(current.adjacentDesktop(.north, in: spaces) == nil)
    #expect(current.adjacentDesktop(.south, in: spaces) == nil)
}

@Test func optionFIsRegisteredOnce() {
    let matches = Keybinding.all.filter {
        $0.modifiers == UInt32(optionKey) && $0.keyCode == UInt32(kVK_ANSI_F)
    }
    #expect(matches == [.toggleFullscreen])
}

@Test(arguments: Direction.allCases)
func normalFocusStaysDirectional(_ direction: Direction) throws {
    var commands: [[String]] = []
    try Yabai.focus(direction, lookup: { _ in .init(id: 1, zoomed: false) }) {
        commands.append($0)
        return true
    }
    #expect(commands == [["window", "--focus", direction.rawValue]])
}

@Test(arguments: [Direction.west, .east], [true, false])
func fullscreenCyclesAndWraps(_ direction: Direction, wrap: Bool) throws {
    let neighbor = direction == .west ? "prev" : "next"
    let end = direction == .west ? "last" : "first"
    var focused = Yabai.Tile(id: 1, zoomed: true)
    var commands: [[String]] = []
    try Yabai.focus(direction, lookup: { selector in
        guard let selector else { return focused }
        if wrap && selector == neighbor { return nil }
        #expect(selector == (wrap ? end : neighbor))
        return .init(id: 2, zoomed: false)
    }) { command in
        commands.append(command)
        if command == ["window", "--focus", "2"] {
            focused = .init(id: 2, zoomed: true)
        }
        return true
    }
    #expect(commands == [
        ["window", "2", "--toggle", "zoom-fullscreen"],
        ["window", "--focus", "2"],
        ["window", "1", "--toggle", "zoom-fullscreen"],
    ])
}

@Test func failedFocusUndoesOnlyTheNewZoom() throws {
    var commands: [[String]] = []
    try Yabai.focus(.east, lookup: { selector in
        selector == nil ? .init(id: 1, zoomed: true) : .init(id: 2, zoomed: false)
    }) { command in
        commands.append(command)
        return !command.contains("--focus")
    }
    let toggle = ["window", "2", "--toggle", "zoom-fullscreen"]
    #expect(commands == [toggle, ["window", "--focus", "2"], toggle])
}

@Test func singleTileKeepsItsZoom() throws {
    try Yabai.focus(.west, lookup: { selector in
        selector == "prev" ? nil : .init(id: 1, zoomed: true)
    }) { _ in
        Issue.record("Cycling to the same window should be a no-op.")
        return false
    }
}
