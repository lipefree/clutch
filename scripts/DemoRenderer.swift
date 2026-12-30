import AppKit
import SwiftUI
import ImageIO
import UniformTypeIdentifiers

extension Color {
    init(_ rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
}

// Both live windows and the exported frames use these same views.
private struct Sunset: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let sky = Gradient(colors: [Color(0x393877), Color(0x9465a1), Color(0xfd967e), Color(0xffce8a)])
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.72)))
            for i in 0..<45 {
                let r = i % 7 == 0 ? 2.0 : 1.0
                let dot = CGRect(x: CGFloat(i * 127 % 499) / 499 * w, y: CGFloat(i * i * 61 % 149) / 390 * h, width: r, height: r)
                context.fill(Path(ellipseIn: dot), with: .color(.white.opacity(0.72)))
            }
            let radius = min(w, h) * 0.16
            let sun = CGRect(x: 0.64 * w - radius, y: 0.44 * h - radius, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: sun), with: .color(Color(0xffe7af)))

            func ridge(_ points: [(Double, Double)], _ color: Int) {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: h))
                for (x, y) in points { path.addLine(to: CGPoint(x: x*w, y: y*h)) }
                path.addLine(to: CGPoint(x: w, y: h))
                path.closeSubpath()
                context.fill(path, with: .color(Color(color)))
            }
            ridge([(0,0.48),(0.16,0.56),(0.3,0.4),(0.39,0.49),(0.46,0.45),(0.65,0.62),(0.78,0.5),(0.83,0.53),(1,0.38)], 0xb25f7e)
            ridge([(0,0.35),(0.12,0.49),(0.17,0.47),(0.4,0.65),(0.54,0.59),(0.76,0.72),(1,0.55)], 0x714875)
            ridge([(0,0.56),(0.18,0.69),(0.36,0.64),(0.53,0.75),(0.83,0.56),(1,0.52)], 0x433763)
            ridge([(0,0.66),(0.26,0.77),(0.53,0.84),(0.79,0.74),(1,0.63)], 0x27284d)
            ridge([(0,0.78),(0.52,1.0),(1,0.80)], 0x101932)
            for i in 0...76 {
                let x = Double(i) / 76
                let edge = abs(x-0.52) * 2
                let base = h * (1.02 - 0.22 * edge)
                let height = h * (0.09 + Double(i*i*37 % 67) / 340) * (0.34 + edge)
                let width = height * 0.145
                func branches(_ side: Double) -> [CGPoint] {
                    var points: [CGPoint] = []
                    for layer in 1...4 {
                        let y = base-height + height * 0.23 * Double(layer)
                        let dx = side * width * (0.4 + Double(layer) * 0.15)
                        points.append(CGPoint(x: x*w + dx, y: y))
                        points.append(CGPoint(x: x*w + dx * 0.48, y: y - height * 0.04))
                    }
                    points.append(CGPoint(x: x*w + side * 6, y: h))
                    return points
                }
                var path = Path()
                let tip = CGPoint(x: x*w, y: base-height)
                path.addLines([tip] + branches(-1) + branches(1).reversed())
                path.closeSubpath()
                context.fill(path, with: .color(Color(0x101932)))
            }
        }
    }
}

private struct Editor: View {
    private let lines = [
        "import SwiftUI", "", "struct Sunset: View {", "    var body: some View {",
        "        ZStack {", "            Sky()", "            Sun()", "            Mountains()",
        "            Forest()", "        }", "    }", "}"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(lines.indices, id: \.self) { index in
                HStack(spacing: 22) {
                    Text("\(index+1)").foregroundStyle(Color(0x66758a)).frame(width: 30, alignment: .trailing)
                    Text(highlight(lines[index])).fixedSize()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 26)
                .background(index == 6 ? Color(0x222f45) : .clear)
            }
        }
        .font(.system(size: 17, weight: .medium, design: .monospaced))
        .padding(.vertical, 14)
        .padding(.horizontal, 6)
    }

    private func highlight(_ line: String) -> AttributedString {
        var result = AttributedString(line)
        for word in ["import", "struct", "var", "some", "View", "ZStack", "Sky", "Sun", "Mountains", "Forest"] {
            if let range = result.range(of: word) {
                result[range].foregroundColor = word.first!.isLowercase ? Color(0xf894c1) : Color(0x8cdfee)
            }
        }
        return result
    }
}

struct DemoWindow: View {
    let pane: Pane
    let scene: Scene

    var body: some View {
        let selected = scene.focused == pane
        VStack(spacing: 0) {
            ZStack {
                HStack(spacing: 8) {
                    ForEach([0xff655f,0xffbe45,0x43cf60], id: \.self) { rgb in
                        Circle().fill(selected ? Color(rgb) : Color(0x515565)).frame(width: 12, height: 12)
                    }
                    Spacer()
                }.padding(.horizontal, 18)
                Text(pane.rawValue).font(.system(size: 16, weight: .semibold))
            }
            .frame(height: 44)
            .background(Color(0x202638))
            Group {
                if pane == .editor { Editor() } else { Sunset() }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(Color(0xe1e9f7))
        .background(Color(0x141b2a))
        .overlay(.black.opacity(selected ? 0 : 0.28))
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15)
            .strokeBorder(selected ? scene.tint : .white.opacity(0.18), lineWidth: selected ? 3 : 1))
    }
}


private extension Scene {
    func frames(from last: Scene) -> Int {
        if space != last.space { return 12 }
        if expanded != last.expanded || left != last.left { return 11 }
        if expanded && focused != last.focused { return 6 }
        return abs(resizeSteps - last.resizeSteps) * 2
    }

    // Keep the outside edges of a tiled pair fixed as its divider moves.
    func tile(_ pane: Pane) -> CGRect {
        if layout != .standard && pane == focused {
            return CGRect(x: 30, y: 96, width: 1020, height: 396)
        }
        let split = Double(resizeSteps) * 27
        return pane == left
            ? CGRect(x: 30, y: 96, width: 500 + split, height: 396)
            : CGRect(x: 550 + split, y: 96, width: 500 - split, height: 396)
    }

    // Slide a full desktop by one screen, or a neighboring tile by half a screen.
    func offscreenOffset(for pane: Pane) -> CGFloat {
        if together { return pane == left ? -540 : 540 }
        return space == 2 ? 1080 : -1080
    }
}

private struct Frame: View {
    let scene: Scene
    var from: Scene? = nil
    var progress: Double = 1

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(0x101c30), Color(0x2a3b56), Color(0x3d314f)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            if let space = scene.space {
                HStack(spacing: 7) {
                    ForEach(1...2, id: \.self) { index in
                        Circle().fill(.white.opacity(index == space ? 1 : 0.28))
                            .frame(width: 8, height: 8)
                    }
                    Text("Space \(space)").font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white).padding(.leading, 4)
                }.position(x: 86, y: 52)
            }
            ForEach(Pane.allCases, id: \.self) { pane in
                if from != nil || scene.layout == .standard || pane == scene.focused {
                    window(pane)
                }
            }
            if let mode = scene.mode {
                // Liquid Glass requires a live window. Keep the real controls on a solid capsule.
                OverlayView(mode: mode, bindings: Keybinding.all, layout: scene.layout, showsBackground: false)
                    .background(Capsule().fill(Color(0x374257)))
                    .overlay(Capsule().strokeBorder(.white.opacity(0.2)))
                    .scaleEffect(1.08)
                    .position(x: 540, y: 52)
                    .zIndex(3)
                HStack(spacing: 7) {
                    key("⌥")
                    if mode.movesWindow { key("⇧") }
                    if mode == .resize { key("R") }
                    if mode.usesSpaces { key("S") }
                    if let tap = scene.tapped { key(tap, tapped: true) }
                }
                .position(x: 540, y: 549)
                .zIndex(3)
            }
        }
        .frame(width: 1080, height: 600)
        .clipped()
        .environment(\.colorScheme, .dark)
    }

    private func window(_ pane: Pane) -> some View {
        let last = from ?? scene
        let front = pane == scene.focused
        let swap = last.left != scene.left && scene.space == nil
        let lift = swap ? sin(progress * .pi) : 0
        let cycle = last.expanded && scene.expanded && last.focused != scene.focused
        var start = last.tile(pane), end = scene.tile(pane)
        // A Space switch slides the whole desktop. When Shift is held, the preview
        // stays in view and only its neighbor enters or leaves the frame.
        if last.layout == .singleTile && pane != last.focused {
            start = end.offsetBy(dx: scene.offscreenOffset(for: pane), dy: 0)
        } else if scene.layout == .singleTile && !front {
            end = start.offsetBy(dx: last.offscreenOffset(for: pane), dy: 0)
        }
        if cycle {
            if front { start = end } else { end = start }
        }
        let width = start.width + (end.width - start.width) * progress
        let x = start.midX + (end.midX - start.midX) * progress
        return DemoWindow(pane: pane, scene: cycle && !front ? last : scene)
            .frame(width: width, height: 396)
            .shadow(color: .black.opacity(0.23), radius: 12, y: 7)
            .scaleEffect(1 + lift * (front ? 0.025 : -0.055))
            .position(x: x, y: 294 + lift * (front ? -10 : 22))
            .opacity(cycle && front ? progress : 1)
            .zIndex(front ? 2 : 1)
    }

    private func key(_ text: String, tapped: Bool = false) -> some View {
        Text(text)
            .font(.system(size: 22, weight: .semibold, design: .rounded))
            .foregroundStyle(tapped ? Color(0x12192b) : Color.white)
            .frame(width: 48, height: 38)
            .background(tapped ? scene.tint : Color(0x171f30), in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.white.opacity(0.22)))
    }
}

// Durations include the key press, the eased movement and a short hold after release.
@MainActor
func export(_ shots: [Shot], to url: URL) throws {
    var frames: [(Frame, Int)] = []
    var last = shots[0].scene
    for shot in shots {
        var delay = shot.duration
        if let key = shot.scene.tapped {
            last.tapped = key
            frames.append((Frame(scene: last), 12))
            delay -= 12
        }
        let count = shot.scene.frames(from: last)
        for n in 0..<count {
            let t = Double(n + 1) / Double(count + 1)
            frames.append((Frame(scene: shot.scene, from: last, progress: t * t * (3 - 2 * t)), 3))
            delay -= 3
        }
        last = shot.scene
        if last.tapped != nil {
            guard delay >= 25 else { throw Failure("Allow more time for the shortcut.") }
            frames.append((Frame(scene: last), delay - 20))
            last.tapped = nil
            delay = 20
        }
        frames.append((Frame(scene: last), delay))
    }
    let data = NSMutableData()
    guard let gif = CGImageDestinationCreateWithData(data, UTType.gif.identifier as CFString, frames.count, nil) else {
        throw Failure("Could not create the GIF.")
    }
    CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    var opening: CGImage?
    for (frame, delay) in frames {
        try autoreleasepool {
            // Reuse the opening pixels at the seam, including antialiasing.
            let still = frame.scene.mode == nil
            let cached = still ? opening : nil
            guard let image = cached ?? ImageRenderer(content: frame).cgImage else {
                throw Failure("Could not render the frame.")
            }
            if still { opening = image }
            let timing = [kCGImagePropertyGIFDelayTime: Double(delay) / 100]
            CGImageDestinationAddImage(gif, image, [kCGImagePropertyGIFDictionary: timing] as CFDictionary)
        }
    }
    guard CGImageDestinationFinalize(gif) else { throw Failure("Could not finalize the GIF.") }
    try data.write(to: url, options: .atomic)
    print("Wrote \(url.path) (\(data.length / 1024) KB)")
}
