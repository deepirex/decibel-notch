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

/// The black shape that grows out of the notch: flat top, small outward flares at the top
/// corners (like the real notch), rounded bottom corners.
struct NotchShape: Shape {
    var flare: CGFloat = 6
    var bottomRadius: CGFloat = 11

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height, f = flare, r = bottomRadius
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addQuadCurve(to: CGPoint(x: f, y: f), control: CGPoint(x: f, y: 0))
        p.addLine(to: CGPoint(x: f, y: h - r))
        p.addQuadCurve(to: CGPoint(x: f + r, y: h), control: CGPoint(x: f, y: h))
        p.addLine(to: CGPoint(x: w - f - r, y: h))
        p.addQuadCurve(to: CGPoint(x: w - f, y: h - r), control: CGPoint(x: w - f, y: h))
        p.addLine(to: CGPoint(x: w - f, y: f))
        p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - f, y: 0))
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
    let notchWidth: CGFloat
    let earWidth: CGFloat

    var body: some View {
        ZStack {
            NotchShape().fill(Color.black)
            HStack(spacing: 0) {
                LevelBars(db: meter.level)
                    .frame(width: earWidth, alignment: .center)
                    .padding(.leading, 4)
                Spacer(minLength: notchWidth)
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
                .frame(width: earWidth, alignment: .center)
                .padding(.trailing, 4)
            }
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
    private let earWidth: CGFloat = 62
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

        let width = notchWidth + earWidth * 2
        let frame = NSRect(x: screen.frame.midX - width / 2,
                           y: screen.frame.maxY - height,
                           width: width, height: height)

        let panel = NotchPanel(contentRect: frame,
                               styleMask: [.borderless, .nonactivatingPanel],
                               backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: NotchView(meter: meter, notchWidth: notchWidth, earWidth: earWidth))
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
        self.panel = panel
    }

    private func hide() {
        panel?.orderOut(nil)
        panel = nil
    }
}
