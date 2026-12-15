import AppKit
import Combine
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let meter = AudioMeter()
    private let state = AppState()
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var notch: NotchController!
    private var widget: WidgetBridge!
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            let image = NSImage(systemSymbolName: "waveform", accessibilityDescription: "Decibel")
            image?.isTemplate = true
            button.image = image
            button.target = self
            button.action = #selector(togglePopover)
        }

        let host = NSHostingController(rootView: PopoverView(meter: meter, state: state) { [weak self] in
            self?.togglePause()
        })
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.behavior = .transient
        popover.animates = true

        notch = NotchController(meter: meter)
        // The notch shows only while listening and while the setting is on.
        Publishers.CombineLatest(state.$showInNotch, meter.$isRunning)
            .receive(on: RunLoop.main)
            .sink { [weak self] show, running in self?.notch.setVisible(show && running) }
            .store(in: &cancellables)

        widget = WidgetBridge(meter: meter)
        meter.start()
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    private func togglePause() {
        if meter.isRunning { meter.stop() } else { meter.start() }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
