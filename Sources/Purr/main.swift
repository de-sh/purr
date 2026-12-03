// Purr: a menu bar cat. Click it to make the trackpad purr; click again to stop.
// Right-click (or Control-click) to pick a cat and a strength, or to quit.
import AppKit

final class App: NSObject, NSApplicationDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()
    private var motor: Motor?
    private var purr: Purr?
    private var cat = Cat(rawValue: UserDefaults.standard.string(forKey: "cat") ?? "") ?? .mrBeans
    private var strength = UserDefaults.standard.object(forKey: "strength") as? Float ?? 0.75

    func applicationDidFinishLaunching(_: Notification) {
        item.button?.action = #selector(clicked)
        item.button?.target = self
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        menu.addItem(withTitle: "Cat", action: nil, keyEquivalent: "").isEnabled = false // .sectionHeader needs macOS 14
        for c in Cat.allCases {
            let m = menu.addItem(withTitle: c.title, action: #selector(pickCat), keyEquivalent: "")
            m.target = self
            m.representedObject = c.rawValue
            m.image = c.voice.waveform
            let title = NSMutableAttributedString(string: c.title + "\n", attributes: [.font: NSFont.menuFont(ofSize: 0)])
            title.append(NSAttributedString(string: c.blurb, attributes: [.font: NSFont.menuFont(ofSize: NSFont.smallSystemFontSize), .foregroundColor: NSColor.secondaryLabelColor]))
            m.attributedTitle = title
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Strength", action: nil, keyEquivalent: "").isEnabled = false
        menu.addItem(strengthSlider())
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Purr", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        refresh()
    }

    /// A slider from a soft paw to a firm paw.
    private func strengthSlider() -> NSMenuItem {
        let slider = NSSlider(value: Double(strength), minValue: 0.2, maxValue: 1, target: self, action: #selector(pickStrength))
        slider.isContinuous = false
        let paw = { (name: String) in NSImageView(image: NSImage(systemSymbolName: name, accessibilityDescription: nil)!) }
        let row = NSStackView(views: [paw("pawprint"), slider, paw("pawprint.fill")])
        row.edgeInsets = NSEdgeInsets(top: 2, left: 20, bottom: 2, right: 16)
        row.frame = NSRect(x: 0, y: 0, width: 240, height: 28)
        let m = NSMenuItem()
        m.view = row
        return m
    }

    @objc private func clicked() {
        let e = NSApp.currentEvent
        if e?.type == .rightMouseUp || e?.modifierFlags.contains(.control) == true {
            item.menu = menu
            item.button?.performClick(nil) // show the menu, then detach it so left-click toggles again
            item.menu = nil
        } else {
            purr == nil ? start() : stop()
        }
    }

    @objc private func pickCat(_ sender: NSMenuItem) {
        cat = Cat(rawValue: sender.representedObject as! String)!
        UserDefaults.standard.set(cat.rawValue, forKey: "cat")
        restart()
    }

    @objc private func pickStrength(_ sender: NSSlider) {
        strength = sender.floatValue
        UserDefaults.standard.set(strength, forKey: "strength")
        restart()
    }

    private func start() {
        // Opened lazily, so the app launches even when no haptic trackpad is attached.
        guard let motor = motor ?? Motor() else { return noTrackpad() }
        self.motor = motor
        purr = Purr(motor: motor, cat: cat, strength: strength)
        purr?.start()
        refresh()
    }

    private func stop() {
        purr?.cancel()
        purr = nil
        refresh()
    }

    private func restart() {
        if purr != nil { stop(); start() }
        refresh()
    }

    private func refresh() {
        let on = purr != nil
        item.button?.image = Self.icon(purring: on)
        item.button?.setAccessibilityLabel(on ? "Purr: \(cat.title) is purring" : "Purr: off")
        item.button?.toolTip = on ? "\(cat.title) is purring" : "Click to pet \(cat.title)"
        for m in menu.items where m.representedObject != nil { m.state = m.representedObject as? String == cat.rawValue ? .on : .off }
    }

    /// The Purr mark (assets/logo.svg, rendered to PDF by scripts/icon.sh). `swift run` has no
    /// app bundle, so it falls back to the SF Symbols cat.
    private static func icon(purring: Bool) -> NSImage? {
        guard let img = Bundle.main.image(forResource: purring ? "MenuBarPurring" : "MenuBar") else {
            return NSImage(systemSymbolName: purring ? "cat.fill" : "cat", accessibilityDescription: nil)
        }
        img.size = NSSize(width: 18 * 180 / 104, height: 18) // the logo's viewBox is 180 × 104
        img.isTemplate = true
        return img
    }

    private func noTrackpad() {
        let a = NSAlert()
        a.messageText = "No Force Touch trackpad found"
        a.informativeText = "Purr needs a Force Touch trackpad: a MacBook from 2015 or later, or a Magic Trackpad 2 or later."
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }
}

extension Voice {
    /// A tiny picture of this purr over 6 seconds: its breaths, pauses and loudness.
    var waveform: NSImage {
        let img = NSImage(size: NSSize(width: 34, height: 16), flipped: false) { r in
            let path = NSBezierPath()
            for x in stride(from: 0.5, to: r.width, by: 1.5) {
                let h = max(0.5, CGFloat(level(at: x / r.width * 6)) * r.height / 2)
                path.move(to: NSPoint(x: x, y: r.midY - h))
                path.line(to: NSPoint(x: x, y: r.midY + h))
            }
            path.lineWidth = 1
            NSColor.black.setStroke()
            path.stroke()
            return true
        }
        img.isTemplate = true
        return img
    }
}

// `Purr --check`: plays one twitch of each cat, to test a trackpad (and the private API) from a terminal.
if CommandLine.arguments.contains("--check") {
    guard let motor = Motor() else { print("FAIL: no haptic trackpad found"); exit(1) }
    var ok = true
    for c in Cat.allCases {
        let played = motor.play(c.voice.twitch, level: 0.8)
        ok = ok && played
        print(played ? "ok   " : "FAIL ", c.title)
        usleep(300_000)
    }
    exit(ok ? 0 : 1)
}

let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory) // menu bar only, no Dock icon
app.run()
