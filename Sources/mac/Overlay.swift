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

        // everything drawn for one app, hidden while that app's window is covered
        let stage = CALayer()
        view.layer!.addSublayer(stage)
        let hand = CALayer(), tip = CALayer(), pill = CALayer(), words = CATextLayer()
        let shape = CGMutablePath()
        shape.addLines(between: [(2, -2), (21, -9), (12, -12), (9, -21)].map { CGPoint(x: $0.0, y: $0.1) })
        shape.closeSubpath()
        let coral = CGColor(red: 1, green: 0.36, blue: 0.27, alpha: 1)
        // a wider white copy underneath keeps the arrow readable on any color
        let rim = CAShapeLayer(), fill = CAShapeLayer()
        for (l, c, w) in [(rim, CGColor.white, 8.0), (fill, coral, 3.5)] {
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
        // unseen until its first flight
        tip.opacity = 0
        let trail = CAShapeLayer(), ring = CAShapeLayer()
        trail.fillColor = nil
        trail.strokeColor = coral
        trail.lineWidth = 5
        trail.lineCap = .round
        trail.opacity = 0
        stage.addSublayer(trail)
        ring.path = CGPath(ellipseIn: CGRect(x: -22, y: -22, width: 44, height: 44), transform: nil)
        ring.fillColor = nil
        ring.strokeColor = coral
        ring.lineWidth = 3
        ring.opacity = 0
        hand.addSublayer(ring)
        hand.addSublayer(tip)
        hand.addSublayer(pill)
        hand.position = CGPoint(x: Hand.at.x, y: screen.height - Hand.at.y)
        stage.addSublayer(hand)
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
        var fade: DispatchWorkItem?
        var owner: pid_t = 0
        func look() {
            let want: Float = tip.opacity == 0 || Hand.shows(owner, CGPoint(x: hand.position.x, y: screen.height - hand.position.y)) ? 1 : 0
            if stage.opacity != want { stage.opacity = want }
        }
        let watch = Timer(timeInterval: 0.1, repeats: true) { _ in look() }
        RunLoop.main.add(watch, forMode: .common)
        func go(_ x: Double, _ y: Double, _ secs: Double) {
            let to = CGPoint(x: min(max(x, 2), screen.width - 24), y: min(max(screen.height - y, 24), screen.height - 2))
            let from = hand.presentation()?.position ?? hand.position
            fade?.cancel()
            tip.removeAnimation(forKey: "float")
            still { hand.position = to; tip.opacity = 1; look() }
            place()
            win.orderFrontRegardless()
            guard secs > 0 else { return }
            let ease = CAMediaTimingFunction(controlPoints: 0.45, 0, 0.2, 1)
            let dx = to.x - from.x, dy = to.y - from.y
            // bow the path to one side, more on longer hops
            let arc = CGMutablePath()
            arc.move(to: from)
            arc.addQuadCurve(to: to, control: CGPoint(x: (from.x + to.x) / 2 - dy * 0.18, y: (from.y + to.y) / 2 + dx * 0.18))
            let a = CAKeyframeAnimation(keyPath: "position")
            a.path = arc
            a.duration = secs
            a.timingFunction = ease
            hand.add(a, forKey: "position")
            guard hypot(dx, dy) > 30 else { return }
            let lean = max(-1, min(1, dx / 500)) * -0.2
            let l = CAKeyframeAnimation(keyPath: "transform.rotation.z")
            l.values = [0, lean, -lean * 0.35, 0]
            l.keyTimes = [0, 0.35, 0.75, 1]
            l.duration = secs + 0.25
            tip.add(l, forKey: "lean")
            // the tail leaves later than the arrow, so it catches up after landing
            still { trail.path = arc }
            let front = CABasicAnimation(keyPath: "strokeEnd"), tail = CABasicAnimation(keyPath: "strokeStart"), dim = CABasicAnimation(keyPath: "opacity")
            for (k, v) in [(front, (0.0, 1.0)), (tail, (0.0, 1.0)), (dim, (0.7, 0.0))] { k.fromValue = v.0; k.toValue = v.1; k.timingFunction = ease }
            front.duration = secs
            tail.duration = secs + 0.3
            dim.duration = secs + 0.3
            dim.timingFunction = CAMediaTimingFunction(name: .easeIn)
            trail.add(front, forKey: "front")
            trail.add(tail, forKey: "tail")
            trail.add(dim, forKey: "dim")
        }
        // wait in place; the long limit is for an agent that stopped without saying done
        func rest() {
            caption = ""
            place()
            let f = CABasicAnimation(keyPath: "transform.translation.y")
            f.fromValue = 0
            f.toValue = -5
            f.duration = 0.9
            f.autoreverses = true
            f.repeatCount = .infinity
            f.beginTime = CACurrentMediaTime() + 0.6
            f.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { tip.add(f, forKey: "float") }
            fade?.cancel()
            fade = DispatchWorkItem { tip.opacity = 0 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 600, execute: fade!)
        }
        func tap() {
            let k = CAKeyframeAnimation(keyPath: "transform.scale")
            k.values = [1, 0.65, 1.12, 1]
            k.duration = 0.22
            tip.add(k, forKey: "tap")
            let grow = CABasicAnimation(keyPath: "transform.scale"), fade = CABasicAnimation(keyPath: "opacity")
            grow.fromValue = 0.2
            grow.toValue = 1.2
            fade.fromValue = 0.9
            fade.toValue = 0
            for (a, n) in [(grow, "grow"), (fade, "fade")] {
                a.duration = 0.45
                a.timingFunction = CAMediaTimingFunction(name: .easeOut)
                ring.add(a, forKey: n)
            }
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
                    else if line.hasPrefix("app "), let pid = pid_t(line.dropFirst(4)) { owner = pid }
                    else if line == "tap" { tap() }
                    else if line == "rest" { rest() }
                    else if line == "done" { tip.opacity = 0 }
                    else if line == "quit" { exit(0) }
                }
            }
        }
        app.run()
        exit(0)
    }
}
