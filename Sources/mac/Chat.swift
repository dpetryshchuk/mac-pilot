import Cocoa
import SwiftUI
/// the box that drops out of the notch on hover and sends a message to a T3 Code chat
final class ChatModel: ObservableObject {
    @Published var open = false
    @Published var draft = ""
    @Published var chats: [T3.Chat] = []
    @Published var note = ""
    @Published var reply = ""
    @Published var focus = 0
    /// "new" starts a chat; otherwise a thread id
    @Published var pick = Hand.store.string(forKey: "t3.chat") ?? "" { didSet { Hand.store.set(pick, forKey: "t3.chat"); reply = ""; note = "" } }
    var tell: (String) -> Void = { _ in }

    var title: String { pick == "new" ? "New chat" : chats.first { $0.id == pick }?.title ?? "Choose a chat" }

    func refresh() {
        DispatchQueue.global().async {
            let r = T3.chats()
            DispatchQueue.main.async {
                if let e = r.error { self.note = e; return }
                self.chats = r.list
                if self.pick != "new", !r.list.contains(where: { $0.id == self.pick }) { self.pick = r.list.first?.id ?? "new" }
            }
        }
    }
    func send() {
        // a new chat needs a model named, so it takes the latest chat's
        let like = chats.first.flatMap { c in c.providerInstanceId.flatMap { p in c.model.map { ["--provider", p, "--model", $0] } } } ?? []
        let words = draft.trimmingCharacters(in: .whitespacesAndNewlines), to = pick
        guard !words.isEmpty, to == "new" || chats.contains(where: { $0.id == to }) else { return }
        draft = ""
        reply = ""
        note = "Sent, waiting for the reply"
        DispatchQueue.global().async {
            let r = T3.run(to == "new" ? ["thread", "start", T3.project ?? "", "-", "--generate-title", "--wait", "--json"] + like : ["thread", "send", to, "-", "--wait", "--json"], words)
            DispatchQueue.main.async {
                guard self.pick == to else { return }
                let a = try? JSONDecoder().decode(T3.Answer.self, from: Data(r.out.utf8))
                // what comes next belongs to the chat that was just started
                if to == "new", let a { self.pick = a.threadId; self.refresh() }
                switch r.code {
                case 0: self.reply = a?.reply ?? ""; self.note = "Reply"; if !self.open { self.tell("Reply is ready, hover here") }
                case 2: self.note = "The chat needs an answer, open T3 Code"; if !self.open { self.tell("A chat needs your answer") }
                default:
                    self.note = "Not finished: " + (a?.error ?? (r.error.isEmpty ? r.out : r.error)).prefix(200)
                    // give the words back so nothing typed is lost
                    if self.draft.isEmpty { self.draft = words }
                    if !self.open { self.tell("Message problem, hover here") }
                }
            }
        }
    }
}
struct ChatView: View {
    @ObservedObject var m: ChatModel
    @FocusState private var typing: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Menu {
                ForEach(m.chats) { c in Button(c.title) { m.pick = c.id } }
                Divider()
                Button("New chat") { m.pick = "new" }
            } label: { Text(m.title).lineLimit(1) }
                .menuStyle(.borderlessButton).fixedSize(horizontal: false, vertical: true)
                .font(.system(size: 12, weight: .medium)).tint(.white.opacity(0.7))
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Message", text: $m.draft, axis: .vertical).lineLimit(1...6).fixedSize(horizontal: false, vertical: true)
                    .textFieldStyle(.plain).font(.system(size: 14)).foregroundStyle(.white)
                    .focused($typing).onSubmit { m.send() }
                Button { m.send() } label: { Image(systemName: "arrow.up").font(.system(size: 11, weight: .bold)).foregroundStyle(.black).frame(width: 22, height: 22).background(Circle().fill(.white)) }
                    .buttonStyle(.plain).opacity(m.draft.isEmpty ? 0.3 : 1).accessibilityLabel("Send")
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.12)))
            if !m.note.isEmpty { Text(m.note).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6)).lineLimit(3) }
            if !m.reply.isEmpty {
                ScrollView { Text(m.reply).font(.system(size: 13)).foregroundStyle(.white.opacity(0.92)).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
                    .frame(maxHeight: 220).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, Hand.dock.height + 8).padding(.horizontal, 16).padding(.bottom, 14)
        .frame(width: 440).fixedSize(horizontal: false, vertical: true)
        .background(UnevenRoundedRectangle(bottomLeadingRadius: 22, bottomTrailingRadius: 22).fill(.black))
        .environment(\.colorScheme, .dark)
        .ignoresSafeArea()
        .onChange(of: m.focus) { typing = true }
        .onAppear { typing = true }
    }
}
/// takes typing without bringing its app forward
final class ChatPanel: NSPanel { override var canBecomeKey: Bool { true } }

final class ChatBox {
    let m = ChatModel(), panel: ChatPanel, host: NSHostingView<ChatView>
    private var left: Date?
    /// the whole notch and the dock beside it
    private let door: NSRect

    init(tell: @escaping (String) -> Void) {
        let s = NSScreen.screens[0]
        let start = s.safeAreaInsets.top > 0 ? s.auxiliaryTopLeftArea?.maxX ?? s.frame.minX + Hand.dock.minX : s.frame.minX + Hand.dock.minX
        door = NSRect(x: start, y: s.frame.maxY - Hand.dock.height, width: s.frame.minX + Hand.dock.maxX - start, height: Hand.dock.height + 2)
        panel = ChatPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        host = NSHostingView(rootView: ChatView(m: m))
        // above the menu bar, below pop-up menus
        panel.level = .init(Int(CGWindowLevelForKey(.statusWindow)) + 1)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.title = "Mac Pilot chat"
        panel.contentView = host
        m.tell = tell
        // copy, paste and undo reach a text field only through a menu
        let menu = NSMenu(), item = NSMenuItem(), edit = NSMenu(title: "Edit")
        for (n, a, k) in [("Undo", "undo:", "z"), ("Cut", "cut:", "x"), ("Copy", "copy:", "c"), ("Paste", "paste:", "v"), ("Select All", "selectAll:", "a")] { edit.addItem(withTitle: n, action: Selector((a)), keyEquivalent: k) }
        item.submenu = edit
        menu.addItem(item)
        NSApp.mainMenu = menu
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] e in
            if e.keyCode == 53, let self, self.m.open { self.close(); return nil }
            return e
        }
        Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in self?.watch() }
        m.refresh()
    }
    private var since: Date?
    private func watch() {
        let p = NSEvent.mouseLocation
        if !m.open {
            guard door.contains(p), NSEvent.pressedMouseButtons == 0 else { since = nil; return }
            // a pause, so a pass across the top edge does not open it
            if since == nil { since = Date() } else if -since!.timeIntervalSinceNow > 0.18 { show() }
            return
        }
        fit()
        let inside = panel.frame.insetBy(dx: -14, dy: -14).contains(p) || door.contains(p) || RunLoop.main.currentMode == .eventTracking
        // a click in another window closes it; the draft is kept
        if inside || (!m.draft.isEmpty && panel.isKeyWindow) { left = nil; return }
        if left == nil { left = Date() } else if -left!.timeIntervalSinceNow > 0.5 { close() }
    }
    private func fit() {
        let z = host.fittingSize, s = NSScreen.screens[0].frame
        let r = NSRect(x: door.midX - z.width / 2, y: s.maxY - z.height + 1, width: z.width, height: z.height)
        if r != panel.frame { panel.setFrame(r, display: true) }
    }
    func show() {
        since = nil
        left = nil
        m.open = true
        m.refresh()
        fit()
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { $0.duration = 0.12; panel.animator().alphaValue = 1 }
        m.focus += 1
    }
    func close() {
        m.open = false
        panel.orderOut(nil)
    }
}
