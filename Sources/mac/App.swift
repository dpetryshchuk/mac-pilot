import Cocoa
/// the app being driven: any running app, found by name; its controls, menus, text and windows
enum App {
    private(set) static var target: NSRunningApplication!
    private(set) static var root: AXUIElement!
    static var pid: pid_t { target.processIdentifier }

    static func use(_ a: NSRunningApplication) {
        if target?.processIdentifier == a.processIdentifier { return }
        target = a
        root = AXUIElementCreateApplication(a.processIdentifier)
        AXUIElementSetMessagingTimeout(root, 3)
        Hand.send("app \(a.processIdentifier)")
        if Logic.ids.contains(a.bundleIdentifier ?? "") { return }
        // Electron and browser apps hide their page from accessibility until asked
        let web = AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, true as CFTypeRef) == .success
        if web { until(1.5) { windows.first.map { first($0, 30) { role($0) == "WebArea" } != nil } ?? true } }
    }
    static func running() -> [NSRunningApplication] { NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular } }
    static func on(_ n: String) {
        use(match(n, running(), { $0.localizedName ?? "" }, "open app"))
        print("on \(target.localizedName ?? n)")
    }
    static func launch(_ what: String) {
        let url: URL? = what.contains("://") ? URL(string: what) : what.hasPrefix("/") ? URL(fileURLWithPath: what) : nil
        if let url, !url.isFileURL || url.pathExtension != "app" {
            Hand.send("say Open \(url.lastPathComponent)")
            if !NSWorkspace.shared.open(url) { fail("cannot open \(what)") }
            print("opened \(what)")
            return
        }
        let dirs = ["/Applications", "/System/Applications", "/System/Applications/Utilities", "/Applications/Utilities", "/System/Library/CoreServices", FileManager.default.homeDirectoryForCurrentUser.path + "/Applications"]
        guard let app = url ?? dirs.map({ URL(fileURLWithPath: "\($0)/\(what).app") }).first(where: { FileManager.default.fileExists(atPath: $0.path) }) else { fail("no app called \(what)") }
        Hand.send("say Open \(app.deletingPathExtension().lastPathComponent)")
        let how = NSWorkspace.OpenConfiguration()
        var up: NSRunningApplication?, done = false
        NSWorkspace.shared.openApplication(at: app, configuration: how) { a, _ in up = a; done = true }
        until(15) { done }
        guard let up else { fail("\(what) did not open") }
        use(up)
        until(8) { !windows.isEmpty }
        print("on \(up.localizedName ?? what)")
    }
    /// asked of the app itself, since NSRunningApplication goes stale without a run loop
    static var inFront: Bool { (attr(root, "AXFrontmost") as? Bool) == true }
    static func front() {
        if inFront { return }
        AXUIElementSetAttributeValue(root, "AXFrontmost" as CFString, true as CFTypeRef)
        if !until(1.5, { inFront }) { fail("\(target.localizedName ?? "the app") would not come to the front") }
    }

    /// focused window first
    static var windows: [AXUIElement] {
        let all = (attr(root, "AXWindows") as? [AXUIElement]) ?? []
        guard let f = attr(root, "AXFocusedWindow") else { return all }
        return [f as! AXUIElement] + all.filter { !CFEqual($0, f) }
    }
    static var window: AXUIElement { windows.first ?? { fail("\(target.localizedName ?? "the app") has no window open") }() }
    static func pick(_ title: String?) -> AXUIElement { title.map { match($0, windows, { text($0, "AXTitle") }, "window") } ?? window }
    static func listWindows() {
        for w in windows { let f = frame(w); print("\(text(w, "AXTitle").isEmpty ? "(no title)" : text(w, "AXTitle"))  \(Int(f.width))x\(Int(f.height)) at \(Int(f.minX)),\(Int(f.minY))") }
    }
    static func place(_ a: [String]) {
        let w = window, s = NSScreen.screens[0], v = s.visibleFrame
        let r = CGRect(x: v.minX, y: s.frame.height - v.maxY, width: v.width, height: v.height), h = r.width / 2
        let to: CGRect
        switch a[0] {
        case "left": to = CGRect(x: r.minX, y: r.minY, width: h, height: r.height)
        case "right": to = CGRect(x: r.minX + h, y: r.minY, width: h, height: r.height)
        case "full": to = r
        default:
            let n = a.compactMap(Double.init)
            guard n.count == 4 else { fail("place needs left, right, full, or X Y WIDTH HEIGHT") }
            to = CGRect(x: n[0], y: n[1], width: n[2], height: n[3])
        }
        let was = frame(w)
        Hand.fly(CGPoint(x: was.midX, y: was.minY + 12), "Move window")
        Hand.send("tap")
        var p = to.origin, z = to.size
        // size again after the move, since a window is held to the screen it was on
        for _ in 0..<2 {
            AXUIElementSetAttributeValue(w, "AXSize" as CFString, AXValueCreate(.cgSize, &z)!)
            AXUIElementSetAttributeValue(w, "AXPosition" as CFString, AXValueCreate(.cgPoint, &p)!)
        }
        let f = frame(w)
        Hand.fly(CGPoint(x: f.midX, y: f.minY + 12))
        let say = { (r: CGRect) in "\(Int(r.minX)),\(Int(r.minY)) \(Int(r.width))x\(Int(r.height))" }
        print("window: \(say(was)) -> \(say(f))")
    }

    // controls
    struct Item { let e: AXUIElement; let role, name, value, window: String; let box: CGRect }
    static let keys = ["AXRole", "AXDescription", "AXTitle", "AXValue", "AXPosition", "AXSize", "AXPlaceholderValue", "AXHelp", "AXSubrole"]
    static let frames: Set<String> = ["Group", "SplitGroup", "ScrollArea", "Splitter", "Window", "Toolbar", "List", "LayoutArea", "Sheet", "WebArea", "Table", "Outline", "Column", "ScrollBar", "Unknown"]
    static let fields: Set<String> = ["TextField", "TextArea", "ComboBox", "SearchField"]

    /// one pass over every window, all attributes of a control in a single question
    static func items(_ only: AXUIElement? = nil) -> [Item] {
        var out = [Item](), left = 12000
        let logic = Logic.ids.contains(target.bundleIdentifier ?? "")
        let str = { (v: AnyObject?) -> String in v is String || v is NSNumber ? tidy("\(v!)") : "" }
        func walk(_ e: AXUIElement, _ title: String, _ depth: Int) -> String {
            guard depth > 0, left > 0 else { return "" }
            left -= 1
            var raw: CFArray?
            AXUIElementCopyMultipleAttributeValues(e, keys as CFArray, AXCopyMultipleAttributeOptions(rawValue: 0), &raw)
            guard let v = raw as? [AnyObject], v.count == keys.count else { return "" }
            let r = String(str(v[0]).dropFirst(2)), secret = str(v[8]) == "AXSecureTextField"
            var p = CGPoint.zero, z = CGSize.zero
            if CFGetTypeID(v[4]) == AXValueGetTypeID() { AXValueGetValue(v[4] as! AXValue, .cgPoint, &p) }
            if CFGetTypeID(v[5]) == AXValueGetTypeID() { AXValueGetValue(v[5] as! AXValue, .cgSize, &z) }
            let held = secret ? "(hidden)" : str(v[3]), at = out.count
            // long tables answer with the rows on screen, not thousands
            let rows = r == "Table" || r == "Outline" ? attr(e, "AXVisibleRows") as? [AXUIElement] : nil
            let inside = (rows ?? children(e)).map { walk($0, title, depth - 1) }.filter { !$0.isEmpty }.joined(separator: " ")
            var n = [str(v[1]), str(v[2])].first { !$0.isEmpty } ?? ""
            if n.isEmpty { n = r == "StaticText" ? held : logic ? clue(str(v[7])) : ["AXCloseButton": "close window", "AXMinimizeButton": "minimize window", "AXFullScreenButton": "full screen", "AXZoomButton": "zoom window"][str(v[8])] ?? "" }
            if n.isEmpty, !logic {
                if fields.contains(r) || r == "PopUpButton" || r == "CheckBox" || r == "Slider" {
                    n = attr(e, "AXTitleUIElement").map { t in let t = t as! AXUIElement; return [value(t), text(t, "AXTitle")].first { !$0.isEmpty } ?? "" } ?? ""
                    if n.isEmpty { n = str(v[6]) }
                    if n.isEmpty { n = "(no name)" }
                }
                else if ["Row", "Cell", "Link", "Button", "MenuItem", "RadioButton", "Tab"].contains(r) { n = String(inside.prefix(120)) }
                if n.isEmpty { n = str(v[7]) }
            }
            if !n.isEmpty, !frames.contains(r), z.width >= 2 { out.insert(Item(e: e, role: r, name: n, value: held == n ? "" : held, window: title, box: CGRect(origin: p, size: z)), at: at) }
            return inside.isEmpty ? (r == "StaticText" ? held : "") : inside
        }
        for w in only.map({ [$0] }) ?? windows { _ = walk(w, text(w, "AXTitle"), logic ? 18 : 60) }
        return out
    }
    /// the "Ratio" of a help text that opens "Ratio knob and field."
    static func clue(_ h: String) -> String {
        for w in [" knob", " slider", " button", " pop-up"] { if let r = h.range(of: w), h.distance(from: h.startIndex, to: r.lowerBound) < 40 { return String(h[..<r.lowerBound]) } }
        return ""
    }
    static func label(_ e: AXUIElement) -> String {
        for k in ["AXDescription", "AXTitle"] { let t = text(e, k); if !t.isEmpty { return t } }
        return clue(text(e, "AXHelp"))
    }
    static func list(_ q: String) {
        for i in items() where q.isEmpty || i.name.localizedCaseInsensitiveContains(q) { print("\(i.role) | \(i.name.prefix(80)) | \(i.value.prefix(60)) | \(i.window.suffix(30))") }
    }
    /// everything readable in a window, in order
    static func read(_ title: String?) {
        let w = pick(title)
        var last = "", size = 0
        for i in items(w) where ["StaticText", "TextArea", "TextField", "Heading"].contains(i.role) {
            let t = i.value.isEmpty ? i.name : i.value
            if t == last || t == "(no name)" { continue }
            last = t
            size += t.count
            if size > 12000 { print("... more, not shown"); return }
            print(t)
        }
    }
    /// things you press win over rows, rows over plain text
    static func rank(_ r: String) -> Int { r == "StaticText" || r == "Image" || r == "Heading" ? 3 : r == "Cell" ? 2 : r == "Row" ? 1 : 0 }
    static func find(_ raw: String, _ fit: (Item) -> Bool = { _ in true }) -> Item {
        var q = raw, nth: Int?
        if let h = q.range(of: "#", options: .backwards), let n = Int(q[h.upperBound...]) { nth = n; q = String(q[..<h.lowerBound]) }
        let all = items().filter(fit)
        var hit = all.filter { $0.name.caseInsensitiveCompare(q) == .orderedSame }
        if hit.isEmpty { hit = all.filter { $0.name.localizedCaseInsensitiveContains(q) } }
        let best = hit.map { rank($0.role) }.min()
        hit = hit.filter { rank($0.role) == best }
        if hit.isEmpty { fail("nothing called \(q) in \(target.localizedName ?? "this app")") }
        if hit.count > 1, nth == nil {
            fail("\(hit.count) controls match, add #N:\n" + hit.prefix(15).enumerated().map { "  #\($0 + 1) \($1.role) \($1.name.prefix(80)) \($1.value.prefix(40)) (\($1.window.suffix(24)))" }.joined(separator: "\n"))
        }
        let n = nth ?? 1
        if n < 1 || n > hit.count { fail("only \(hit.count) matches") }
        return hit[n - 1]
    }
    static func click(_ raw: String) {
        let i = find(raw), title = windows.first.map { text($0, "AXTitle") }, count = windows.count
        var a: CFArray?, can = DarwinBoolean(false)
        AXUIElementCopyActionNames(i.e, &a)
        AXUIElementIsAttributeSettable(i.e, "AXSelected" as CFString, &can)
        // off screen web and list content has to be scrolled in before the arrow can point at it
        act(i.e, "AXScrollToVisible")
        // an open menu draws above every window, even when its own is covered
        if ["PopUpButton", "MenuButton"].contains(i.role), !Hand.shows(pid, middle(i.e)) { fail("\(i.name) opens a menu over the window in front; use front first, or set it from the command line") }
        // a press that opens a dialog does not answer until the dialog closes
        AXUIElementSetMessagingTimeout(i.e, 0.5)
        let name = String(i.name.prefix(60))
        if (a as? [String])?.contains("AXPress") == true { Hand.press(i.e, name) }
        else if can.boolValue {
            Hand.fly(middle(i.e), name)
            Hand.send("tap")
            AXUIElementSetAttributeValue(i.e, "AXSelected" as CFString, true as CFTypeRef)
        }
        else { Hand.touch(i.e, name) }
        until(0.25) { value(i.e) != i.value }
        let now = windows.first.map { text($0, "AXTitle") }
        let moved = now != title || windows.count != count ? ", window now: \(now ?? "none")" : ""
        print("click \(name)" + (i.value.isEmpty ? "" : ": \(i.value) -> \(value(i.e))") + moved)
    }
    static func fill(_ name: String, _ words: String) {
        let i = find(name) { fields.contains($0.role) }, secret = text(i.e, "AXSubrole") == "AXSecureTextField"
        act(i.e, "AXScrollToVisible")
        Hand.fly(middle(i.e), "Fill \(i.name.prefix(40))")
        Hand.send("tap")
        AXUIElementSetAttributeValue(i.e, "AXFocused" as CFString, true as CFTypeRef)
        AXUIElementSetAttributeValue(i.e, "AXValue" as CFString, words as CFString)
        if secret { print("filled \(i.name)"); return }
        if !until(0.6, { value(i.e) == tidy(words) }) { fail("\(i.name) did not take the text, it holds: \(value(i.e).prefix(80)). Click it, then use type") }
        print("filled \(i.name): \(value(i.e).prefix(80))")
    }
    static func waitFor(_ name: String, _ secs: Double) {
        Hand.send("say Waiting for \(name)")
        let began = Date()
        if !until(secs, { items().contains { $0.name.localizedCaseInsensitiveContains(name) } }) { fail("\(name) did not appear in \(Int(secs)) s") }
        print(String(format: "%@ is there after %.1f s", name, -began.timeIntervalSinceNow))
    }
    static func scroll(_ way: String, _ pages: Double) {
        let f = frame(window), p = CGPoint(x: f.midX, y: f.midY)
        guard let d = ["up": 1.0, "down": -1.0][way], pages > 0 else { fail("scroll up or down, then a number of pages") }
        Hand.fly(p, "Scroll \(way)")
        for _ in 0..<Int(min(pages, 50) * 10) {
            let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: Int32(d * f.height * 0.08), wheel2: 0, wheel3: 0)!
            e.location = p
            e.postToPid(pid)
            usleep(8000)
        }
        print("scrolled \(way): sent")
    }

    // menus
    /// the last step may be the user's own, so undo only the one that was named
    static func undo(_ step: String) {
        front()
        let edit = children(attr(root, "AXMenuBar") as! AXUIElement).first { text($0, "AXTitle") == "Edit" } ?? { fail("no Edit menu") }()
        // the title is only brought up to date while the menu is open
        AXUIElementSetMessagingTimeout(edit, 0.15)
        Hand.press(edit, "Undo \(step)?")
        usleep(250000)
        let item = children(edit).first.flatMap { children($0).first }
        let title = item.map { text($0, "AXTitle") } ?? ""
        guard let item, title.hasPrefix("Undo"), !step.isEmpty, title.localizedCaseInsensitiveContains(step) else {
            children(edit).first.map { _ = act($0, "AXCancel") }
            fail("the last step is \"\(title)\", nothing undone")
        }
        Hand.fly(middle(item))
        Hand.send("tap")
        act(item)
        print("\(title): done")
    }
    static func findMenu(_ q: String) {
        func walk(_ e: AXUIElement, _ path: String) {
            for c in children(e) {
                if role(c) == "Menu" { walk(c, path); continue }
                let n = text(c, "AXTitle")
                if n.isEmpty || n == "Apple" { continue }
                let full = path.isEmpty ? n : path + " > " + n
                if n.localizedCaseInsensitiveContains(q) { print(full) }
                walk(c, full)
            }
        }
        walk(attr(root, "AXMenuBar") as! AXUIElement, "")
    }
    static func menu(_ path: String) {
        let parts = path.components(separatedBy: ">").map(tidy)
        if parts.count == 2, parts[1].lowercased() != "undo history", ["undo", "redo"].contains(where: { parts[1].lowercased().hasPrefix($0) }) { fail("use: undo \"STEP\"") }
        var chain = [AXUIElement](), at = attr(root, "AXMenuBar") as! AXUIElement
        for p in parts {
            var k = children(at)
            if let m = k.first, role(m) == "Menu" { k = children(m) }
            guard let hit = k.first(where: { text($0, "AXTitle").caseInsensitiveCompare(p) == .orderedSame })
                ?? k.first(where: { text($0, "AXTitle").localizedCaseInsensitiveContains(p) }) else { fail("no menu item \(p)") }
            chain.append(hit)
            at = hit
        }
        let leaf = chain.last!, name = text(leaf, "AXTitle")
        if (attr(leaf, "AXEnabled") as? Bool) == false { fail("\(name) is greyed out right now") }
        // the menu bar only shows an app's menus while it is in front
        if inFront {
            let top = chain[0]
            AXUIElementSetMessagingTimeout(top, 0.15)
            Hand.press(top, parts.joined(separator: " > "))
            until(0.5) { frame(chain[1]).width > 1 && frame(chain[1]).minY > 0 }
            Hand.fly(middle(chain[1]))
            Hand.send("tap")
            if chain.count == 2 { AXUIElementSetMessagingTimeout(leaf, 1); act(leaf) }
            else { children(top).first.map { _ = act($0, "AXCancel") }; usleep(60000); act(leaf) }
        } else {
            Hand.fly(CGPoint(x: frame(window).midX, y: frame(window).minY + 40), parts.joined(separator: " > "))
            act(leaf)
        }
        print("menu \(name): sent")
    }
}
