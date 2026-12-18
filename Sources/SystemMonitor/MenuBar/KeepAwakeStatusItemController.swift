import AppKit
import Combine

/// Left click toggles the session. Right click selects the duration.
final class KeepAwakeStatusItemController: NSObject {
    private let controller = KeepAwakeController.shared
    private var statusItem: NSStatusItem?
    private var cancellable: AnyCancellable?
    private var progress: AnyCancellable?
    private var toolTipTag: NSView.ToolTipTag?
    private var appearanceObservation: NSKeyValueObservation?

    override init() {
        super.init()
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            toolTipTag = button.addToolTip(NSRect(x: 0, y: 0, width: 240, height: 30), owner: self, userData: nil)
            appearanceObservation = button.observe(\.effectiveAppearance) { [weak self] _, _ in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.redraw(CupState(self.controller.session, at: Date()))
                }
            }
        }
        statusItem = item
        cancellable = controller.$session.sink { [weak self] session in
            guard let self else { return }
            self.progress = nil
            guard let session, session.end != nil else {
                self.redraw(CupState(session, at: Date()))
                return
            }
            // The engine already publishes on main every 1–5 seconds.
            // Its current value supplies the initial image immediately.
            self.progress = SystemMetricsEngine.shared.$sample
                .map { _ in CupState(session, at: Date()) }
                .removeDuplicates()
                .sink { [weak self] state in self?.redraw(state) }
        }
    }

    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showDurationMenu()
        } else {
            controller.toggle()
        }
    }

    /// Section 07's "clique longo ou botão direito = duração" — right click
    /// is the one implemented here. A true press-and-hold gesture on an
    /// `NSStatusBarButton` needs its own mouse-down timer and local event
    /// monitor; right click already reaches the same menu through a
    /// standard, discoverable macOS affordance, so that extra plumbing was
    /// left out rather than duplicating it.
    private func showDurationMenu() {
        guard let statusItem, let button = statusItem.button else { return }
        let menu = NSMenu()
        if controller.session?.end != nil {
            let extend = menu.addItem(withTitle: "+15 min", action: #selector(extendSession), keyEquivalent: "")
            extend.target = self
            menu.addItem(.separator())
        }
        let header = NSMenuItem(title: controller.title, action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        menu.addItem(.separator())
        for duration in KeepAwakeDuration.allCases {
            let item = NSMenuItem(title: duration.label, action: #selector(selectDuration(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = duration
            menu.addItem(item)
        }
        // Attaching a menu directly makes every click open it, so it's set
        // just for this one presentation and cleared right after — the
        // same trick PopoverController-adjacent status items use to keep
        // left click on the plain target/action path.
        statusItem.menu = menu
        button.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func extendSession() { controller.extend() }

    @objc private func selectDuration(_ sender: NSMenuItem) {
        guard let duration = sender.representedObject as? KeepAwakeDuration else { return }
        controller.begin(duration)
    }

    private func redraw(_ state: CupState) {
        guard let button = statusItem?.button else { return }
        let canvasSize = CGSize(width: 21, height: StatusItemContentRenderer.contentHeight)
        let isDark = button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        // Same neutral color whether it's on or off — state is the shape
        // (outline vs. filled), not a recolor.
        let cupColor = isDark ? NSColor(white: 1, alpha: 0.94) : NSColor(white: 0.11, alpha: 1)

        let image = NSImage(size: canvasSize, flipped: false) { rect in
            CoffeeCupIcon.draw(in: rect, fraction: state.fraction, cupColor: cupColor, steam: state.indefinite)
            return true
        }
        button.image = image
    }
}

extension KeepAwakeStatusItemController: NSViewToolTipOwner {
    // Computed on demand (like MenuBarController's metric tooltips) rather
    // than cached in button.toolTip, since AppKit won't refresh an
    // already-visible tooltip string on its own — a hover held past a
    // minute-mark would otherwise show a remaining time that's stuck.
    func view(_ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint, userData data: UnsafeMutableRawPointer?) -> String {
        if let message = controller.message { return message }
        let title = controller.title
        guard controller.isActive else {
            return title + L10n.t(" — botão direito para escolher a duração", " — right click to choose duration")
        }
        let stop = L10n.t(" — clique para desativar", " — click to stop")
        guard let remaining = controller.session?.remaining(at: Date()) else {
            return title + L10n.t(" · sem limite", " · indefinite") + stop
        }
        let time = Formatting.duration(minutes: max(1, Int(ceil(remaining / 60))))
        return title + " · " + time + L10n.t(" restantes", " remaining") + stop
    }
}
