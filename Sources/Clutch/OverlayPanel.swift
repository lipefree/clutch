import AppKit
import SwiftUI

final class OverlayPanel: NSPanel {
    private let content: NSHostingView<OverlayView>

    init(bindings: [Keybinding]) {
        content = NSHostingView(rootView: OverlayView(mode: .focus, bindings: bindings))
        super.init(
            contentRect: NSRect(origin: .zero, size: content.fittingSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        contentView = content
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .floating
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    func show(mode: WindowMode, layout: WindowLayout = .standard) {
        guard let screen = NSScreen.main else { return }
        if content.rootView.mode != mode || content.rootView.layout != layout {
            content.rootView = OverlayView(mode: mode, bindings: content.rootView.bindings, layout: layout)
            setContentSize(content.fittingSize)
        }

        // Center on the physical display, below the menu bar and camera housing.
        let topGap: CGFloat = 14
        setFrameTopLeftPoint(NSPoint(
            x: (screen.frame.midX - frame.width / 2).rounded(),
            y: screen.visibleFrame.maxY - topGap
        ))
        orderFrontRegardless()
    }
}
