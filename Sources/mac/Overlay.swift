import Cocoa
/// a click-through window above everything that draws the arrow and its caption, there until told to quit
enum Overlay {
    static func run() -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let screen = NSScreen.screens[0].frame
        let win = NSWindow(contentRect: screen, styleMask: .borderless, backing: .buffered, defer: false)
        win.level = .screenSaver
        win.isOpaque = false
        win.backgroundColor = .clear
        win.ignoresMouseEvents = true
        win.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        let view = NSView(frame: screen)
        view.wantsLayer = true
        win.contentView = view

        let hand = CALayer(), tip = CALayer(), pill = CALayer(), words = CATextLayer()
        let shape = CGMutablePath()
        shape.addLines(between: [(2, -2), (21, -9), (12, -12), (9, -21)].map { CGPoint(x: $0.0, y: $0.1) })
        shape.closeSubpath()
        // a wider dark copy underneath keeps the white arrow readable on light knobs
        let rim = CAShapeLayer(), fill = CAShapeLayer()
        for (l, c, w) in [(rim, CGColor(gray: 0.05, alpha: 1), 7.5), (fill, CGColor.white, 3.5)] {
            l.path = shape
            l.fillColor = c
            l.strokeColor = c
            l.lineWidth = w
            l.lineJoin = .round
            tip.addSublayer(l)
        }
        tip.shadowColor = .black
        tip.shadowOpacity = 0.6
        tip.shadowRadius = 5
        tip.shadowOffset = CGSize(width: 0, height: -2)
        pill.backgroundColor = NSColor(white: 0.08, alpha: 0.92).cgColor
        pill.cornerRadius = 9
        pill.opacity = 0
        let font = NSFont.systemFont(ofSize: 12, weight: .medium)
        words.font = font
        words.fontSize = 12
        words.foregroundColor = .white
        words.contentsScale = 2
        pill.addSublayer(words)
        let slot = CALayer()
        slot.frame = CGRect(x: Hand.dock.minX, y: screen.height - Hand.dock.maxY, width: Hand.dock.width, height: Hand.dock.height)
        slot.backgroundColor = .black
        slot.cornerRadius = 10
        slot.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        view.layer!.addSublayer(slot)
        let small = CATransform3DMakeScale(0.7, 0.7, 1)
        hand.transform = small
        hand.addSublayer(tip)
        hand.addSublayer(pill)
        hand.position = CGPoint(x: Hand.home.x, y: screen.height - Hand.home.y)
        view.layer!.addSublayer(hand)
        win.orderFrontRegardless()

        func still(_ f: () -> Void) { CATransaction.begin(); CATransaction.setDisableActions(true); f(); CATransaction.commit() }
        var caption = ""
        func place() {
            let w = ceil((caption as NSString).size(withAttributes: [.font: font]).width) + 18
            let left = hand.position.x + 26 + w > screen.width
            still {
                pill.opacity = caption.isEmpty ? 0 : 1
                words.string = caption
                pill.frame = CGRect(x: left ? -w - 6 : 24, y: hand.position.y < 60 ? 4 : -38, width: w, height: 22)
                words.frame = CGRect(x: 9, y: 2, width: w - 14, height: 17)
            }
        }
        func go(_ x: Double, _ y: Double, _ secs: Double) {
            let to = CGPoint(x: min(max(x, 2), screen.width - 24), y: min(max(screen.height - y, 24), screen.height - 2))
            let from = hand.presentation()?.position ?? hand.position
            let size = hypot(x - Hand.home.x, y - Hand.home.y) < 2 ? small : CATransform3DIdentity
            let was = hand.presentation()?.transform ?? hand.transform
            still { hand.position = to; hand.transform = size }
            place()
            win.orderFrontRegardless()
            guard secs > 0 else { return }
            let a = CABasicAnimation(keyPath: "position")
            a.fromValue = from
            a.toValue = to
            a.duration = secs
            a.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0, 0.15, 1)
            hand.add(a, forKey: "position")
            let g = CABasicAnimation(keyPath: "transform")
            g.fromValue = was
            g.toValue = size
            g.duration = secs
            hand.add(g, forKey: "transform")
        }
        func tap() {
            let k = CAKeyframeAnimation(keyPath: "transform.scale")
            k.values = [1, 0.65, 1.12, 1]
            k.duration = 0.22
            tip.add(k, forKey: "tap")
        }
        // only for people who chose a T3 Code project
        let chat = T3.project == nil ? nil : ChatBox { words in
            caption = words
            place()
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { if caption == words { caption = ""; place() } }
        }
        Thread.detachNewThread {
            let f = fopen(Hand.fifo, "r+")!
            var buf = [CChar](repeating: 0, count: 1024)
            while fgets(&buf, 1024, f) != nil {
                let line = String(cString: buf).trimmingCharacters(in: .newlines)
                DispatchQueue.main.async {
                    let p = line.split(separator: " ").compactMap { Double($0) }
                    if line.hasPrefix("go"), p.count == 3 { go(p[0], p[1], p[2] / 1000) }
                    else if line.hasPrefix("say") { caption = String(line.dropFirst(4)); place() }
                    else if line == "tap" { tap() }
                    else if line == "quit" { exit(0) }
                }
            }
        }
        withExtendedLifetime(chat) { app.run() }
        exit(0)
    }
}
