import AppKit

// Homebrew can verify the installed release without claiming any global shortcuts.
if CommandLine.arguments.dropFirst().first == "--version" {
    print("clutch 0.1.0")
    exit(EXIT_SUCCESS)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let bindings = KeyboardHandler.registerShortcuts()
let overlay = OverlayPanel(bindings: bindings)
var currentMode: WindowMode?
var shortcuts = ShortcutState()

@MainActor
func refreshOverlay() {
    guard let mode = currentMode else { return }
    guard mode == .focus || mode == .move else {
        overlay.show(mode: mode)
        return
    }

    // Show the correct width on the first frame, and never reopen a dismissed panel.
    Yabai.readLayout { layout in
        guard currentMode == mode else { return }
        overlay.show(mode: mode, layout: layout)
    }
}

@MainActor
func handleShortcut(_ binding: Keybinding, pressed: Bool) {
    guard let action = shortcuts.handle(binding, pressed: pressed) else { return }
    switch action {
    case .updateOverlay:
        updateOverlay(for: NSEvent.modifierFlags)
    case .perform(let mode, let direction):
        Yabai.perform(mode, direction: direction)
    case .toggleFullscreen:
        Yabai.toggleFullscreen()
        if currentMode == .focus { refreshOverlay() }
    }
}

@MainActor
func updateOverlay(for flags: NSEvent.ModifierFlags) {
    guard flags.contains(.option) else {
        shortcuts = ShortcutState()
        guard currentMode != nil else { return }
        currentMode = nil
        overlay.orderOut(nil)
        print("Option released")
        return
    }

    let mode = shortcuts.mode(shift: flags.contains(.shift))
    guard currentMode != mode else { return }
    if currentMode == nil { print("Option pressed") }
    currentMode = mode
    refreshOverlay()
}

let monitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { event in
    updateOverlay(for: event.modifierFlags)
}
updateOverlay(for: NSEvent.modifierFlags)
app.run()
