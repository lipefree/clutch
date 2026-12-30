import Carbon.HIToolbox

enum KeyboardHandler {
    private static let signature: OSType = 0x434C5443  // "CLTC"

    @MainActor
    static func registerShortcuts() -> [Keybinding] {
        guard Yabai.executable != nil else {
            print("Could not find yabai in /opt/homebrew/bin or /usr/local/bin.")
            return []
        }

        let target = GetApplicationEventTarget()
        let events = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let status = InstallEventHandler(target, { _, event, _ in
            var hotKey = EventHotKeyID()
            let result = GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKey
            )
            let index = Int(hotKey.id)
            guard result == noErr, hotKey.signature == KeyboardHandler.signature,
                  Keybinding.all.indices.contains(index)
            else { return OSStatus(eventNotHandledErr) }

            let pressed = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            handleShortcut(Keybinding.all[index], pressed: pressed)
            return noErr
        }, events.count, events, nil, nil)

        guard status == noErr else {
            print("Could not install the shortcut handler (macOS error \(status)).")
            return []
        }

        // A key is shared across modes, so identify the entire binding by its index.
        return Keybinding.all.enumerated().compactMap { index, binding in
            let id = EventHotKeyID(signature: signature, id: UInt32(index))
            var reference: EventHotKeyRef?
            let result = RegisterEventHotKey(
                binding.keyCode, binding.modifiers, id, target,
                UInt32(kEventHotKeyExclusive), &reference
            )
            guard result == noErr else {
                print("Could not register \(binding.description) (macOS error \(result)).")
                return nil
            }
            return binding
        }
    }
}
