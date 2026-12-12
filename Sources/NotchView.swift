import AppKit
import Combine
import SwiftUI

enum Palette {
    static let ok = Color(red: 0.36, green: 0.86, blue: 0.52)
    static let loud = Color(red: 1.0, green: 0.74, blue: 0.24)
    static let veryLoud = Color(red: 1.0, green: 0.36, blue: 0.32)

    static func color(for db: Double) -> Color {
        switch Loudness(db) {
        case .quiet, .moderate: return ok
        case .loud: return loud
        case .veryLoud: return veryLoud
        }
    }
}

/// The black shape that grows out of the left side of the notch: flat top, a small outward
/// flare at the top-left corner (like the real notch) and a rounded bottom-left corner.
/// With `closedRight` it also rounds the right side, for Macs without a notch.
struct NotchShape: Shape {
    var flare: CGFloat = 6
    var bottomRadius: CGFloat = 11
    var closedRight = false

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height, f = flare, r = bottomRadius
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addQuadCurve(to: CGPoint(x: f, y: f), control: CGPoint(x: f, y: 0))
        p.addLine(to: CGPoint(x: f, y: h - r))
        p.addQuadCurve(to: CGPoint(x: f + r, y: h), control: CGPoint(x: f, y: h))
        if closedRight {
            p.addLine(to: CGPoint(x: w - f - r, y: h))
            p.addQuadCurve(to: CGPoint(x: w - f, y: h - r), control: CGPoint(x: w - f, y: h))
            p.addLine(to: CGPoint(x: w - f, y: f))
            p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - f, y: 0))
        } else {
            // The right part sits under the notch itself, which is black too.
            p.addLine(to: CGPoint(x: w, y: h))
            p.addLine(to: CGPoint(x: w, y: 0))
        }
        p.closeSubpath()
        return p
    }
}

/// Five bars that light up as the room gets louder, like a signal-strength meter.
struct LevelBars: View {
    let db: Double
    private let steps: [Double] = [35, 50, 65, 80, 90]

    var body: some View {
        HStack(alignment: .bottom, spacing: 2.5) {
            ForEach(steps.indices, id: \.self) { i in
                Capsule()
                    .fill(db >= steps[i] ? Palette.color(for: db) : Color.white.opacity(0.16))
                    .frame(width: 3, height: 5 + CGFloat(i) * 2.6)
            }
        }
        .animation(.easeOut(duration: 0.18), value: db)
    }
}

struct NotchView: View {
    @ObservedObject var meter: AudioMeter
    let earWidth: CGFloat
    let hasNotch: Bool

    var body: some View {
        ZStack(alignment: .leading) {
            NotchShape(closedRight: !hasNotch).fill(Color.black)
            HStack(spacing: 9) {
                LevelBars(db: meter.level)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(Int(meter.level.rounded()))")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Loudness(meter.level) == .loud || Loudness(meter.level) == .veryLoud
                                         ? Palette.color(for: meter.level) : .white)
                        .contentTransition(.numericText(value: meter.level))
                        .animation(.easeOut(duration: 0.2), value: Int(meter.level.rounded()))
                    Text("dB")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .frame(width: earWidth, alignment: .center)
            .padding(.leading, 4)
            .padding(.bottom, 1)
        }
    }
}

/// A borderless window that sits on the menu bar around the notch.
final class NotchPanel: NSPanel {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class NotchController {
    private let meter: AudioMeter
    private var panel: NotchPanel?
    /// Everything sits to the left of the notch. The right side stays clear because macOS
    /// puts its orange microphone indicator right next to the notch.
    private let earWidth: CGFloat = 92
    private var cancellables = Set<AnyCancellable>()

    init(meter: AudioMeter) {
        self.meter = meter
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.rebuildIfVisible() }
            .store(in: &cancellables)
    }

    var isVisible: Bool { panel != nil }

    func setVisible(_ visible: Bool) {
        if visible { show() } else { hide() }
    }

    private func rebuildIfVisible() {
        guard isVisible else { return }
        hide()
        show()
    }

    private func show() {
        guard panel == nil else { return }
        let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main
        guard let screen else { return }

        let hasNotch = screen.safeAreaInsets.top > 0
        let height: CGFloat
        let notchWidth: CGFloat
        if hasNotch, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            height = screen.safeAreaInsets.top
            notchWidth = screen.frame.width - left.width - right.width
        } else {
            // No notch: draw a small notch-like tab at the top centre instead.
            height = NSStatusBar.system.thickness
            notchWidth = 10
        }

        let frame: NSRect
        if hasNotch {
            // From the left ear to the middle of the notch.
            let width = earWidth + notchWidth / 2
            frame = NSRect(x: screen.frame.midX - width, y: screen.frame.maxY - height,
                           width: width, height: height)
        } else {
            let width = earWidth + 12
            frame = NSRect(x: screen.frame.midX - width / 2, y: screen.frame.maxY - height,
                           width: width, height: height)
        }

        let panel = NotchPanel(contentRect: frame,
                               styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: NotchView(meter: meter, earWidth: earWidth, hasNotch: hasNotch))
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
        self.panel = panel
    }

    private func hide() {
        panel?.orderOut(nil)
        panel = nil
    }
}
