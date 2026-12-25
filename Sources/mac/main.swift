import Cocoa

let help = """
mac COMMAND ... [ , COMMAND ... ]     a lone comma joins steps into one flight; quote names with spaces

ANY APP   on APP          the steps after it work on that open app; without it, the app in front
          launch APP|FILE|URL | apps | windows | front | place left|right|full|X Y W H
          list [TEXT] | read [WINDOW] | click NAME[#N] | fill FIELD TEXT | waitfor NAME [SECONDS]
          menus TEXT | menu "File > Save" | key cmd+s | type TEXT | scroll up|down PAGES
          undo "STEP"     only when the last step in that app is the one you name
unnamed   look [WINDOW]   saves a picture of a window, through Cua Driver
          tap X Y [front] | drag X Y X Y [front]     pixels in that picture; front brings the app forward first
flow      wait MS | say TEXT | pace NUMBER (1 normal, 0.5 twice as fast) | arrow off | doctor
T3 CODE   chat FOLDER | chat off     hover over the notch to message that project's chats

LOGIC PRO: logic is the same tool, already on Logic; these always act on Logic

look      status | show [STRIP] | tracks | knobs STRIP PLUGIN | levels TRACK|FILE
          reduction STRIP BAR BAR|SECTION aloud    plays those bars through the speakers
transport play | stop | record | goto BAR|SECTION | loop on|off|selection | metronome on|off | countin on|off
          take SECTION   stops, goes back to the start of the section and records again
sections  sections | section NAME BAR BAR   names stretches of this song, for goto, take and reduction
tracks    select TRACK | mute|solo|arm|monitor TRACK on|off
mix       fader STRIP DB | pan STRIP N | send STRIP BUS DB       BUS: reverb, delay, widener, 1, "Bus 1"
plugins   set STRIP PLUGIN KNOB VALUE | power STRIP PLUGIN on|off | open STRIP PLUGIN
          PLUGIN: Compressor#2 is the second from the top     KNOB: a name, or #3 from knobs
          a value can be a change: fader "VOX" by 2 | send "VOX" delay by 3 | set VOX Compressor#1 Threshold -13dB
mixes     snapshot NAME | restore NAME                            faders and sends only; save saves the project
"""

/// name: (how many words it needs, may it run while a take records)
let table: [String: (Int, Bool)] = [
    "status": (0, true), "show": (0, true), "tracks": (0, true), "list": (0, true), "levels": (1, true), "stop": (0, true),
    "wait": (1, true), "say": (0, true), "pace": (1, true), "arrow": (1, true), "help": (0, true),
    "knobs": (2, false), "take": (1, true), "sections": (0, true), "section": (3, true), "reduction": (3, false), "play": (0, false), "record": (0, false), "goto": (1, false), "loop": (1, false),
    "metronome": (1, false), "countin": (1, false), "select": (1, false), "mute": (2, false), "solo": (2, false), "arm": (2, false),
    "monitor": (2, false), "fader": (2, false), "pan": (2, false), "send": (3, false), "set": (4, false), "power": (3, false),
    "open": (2, false), "snapshot": (1, false), "restore": (1, false), "click": (1, false), "menu": (1, false), "key": (1, false),
    "type": (1, false), "look": (0, true), "tap": (2, false), "drag": (4, false), "doctor": (0, true), "chat": (1, true), "on": (1, true), "launch": (1, true), "apps": (0, true), "windows": (0, true), "front": (0, true), "place": (1, false), "read": (0, true), "fill": (2, false), "waitfor": (1, true), "scroll": (1, false), "undo": (1, false), "save": (0, false), "menus": (1, true),
]
/// steps that work on whatever app is chosen; the rest are Logic's own
let anywhere: Set<String> = ["on", "launch", "apps", "windows", "front", "place", "list", "read", "click", "fill", "waitfor", "menus", "menu", "key", "type", "scroll", "undo", "look", "tap", "drag"]
let plain: Set<String> = ["chat", "wait", "say", "pace", "arrow", "help", "doctor"]
func onOff(_ s: String) -> Bool {
    switch s.lowercased() { case "on": return true; case "off": return false; default: fail("say on or off, not \(s)") }
}
func steps(_ a: [String]) -> [[String]] { a.split(separator: ",").map(Array.init) }
let codes: [String: CGKeyCode] = ["return": 36, "tab": 48, "space": 49, "delete": 51, "escape": 53, "left": 123, "right": 124, "down": 125, "up": 126, ",": 43, ".": 47, "/": 44, ";": 41, "'": 39, "[": 33, "]": 30, "-": 27, "=": 24, "`": 50,
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46,
    "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25, "7": 26, "8": 28, "0": 29]
func key(_ combo: String) {
    var flags: CGEventFlags = [], code: CGKeyCode?
    for p in combo.lowercased().split(separator: "+").map(String.init) {
        switch p {
        case "cmd": flags.insert(.maskCommand)
        case "shift": flags.insert(.maskShift)
        case "opt": flags.insert(.maskAlternate)
        case "ctrl": flags.insert(.maskControl)
        default: code = codes[p] ?? { fail("unknown key \(p)") }()
        }
    }
    guard let code else { fail("no key in \(combo)") }
    if code == codes["z"], flags.contains(.maskCommand) { fail("undo by key is blind, use: undo \"STEP\"") }
    Hand.fly(CGPoint(x: frame(App.window).midX, y: frame(App.window).minY + 60), "Key \(combo)")
    App.front()
    Hand.send("tap")
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)!
        e.flags = flags
        e.postToPid(App.pid)
    }
    print("key \(combo): sent")
}
func typeText(_ t: String) {
    App.front()
    Hand.send("say Type \(t.prefix(40))")
    for c in t {
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)!
            let u = Array(String(c).utf16)
            e.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u)
            e.postToPid(App.pid)
        }
        usleep(4000)
    }
    print("typed \(t.count) characters")
}
func status() {
    let p = Logic.position
    print("\(text(Logic.main, "AXTitle"))")
    print("\(Logic.recording ? "RECORDING" : Logic.isOn("Play") ? "playing" : "stopped") at bar \(Int(p.0)) beat \(Int(p.1)), \(value(Logic.button("Tempo"))) BPM, \(value(Logic.button("Time Signature"))), \(value(Logic.button("Key Signature")))")
    print("loop \(Logic.isOn("Cycle") ? "on" : "off"), metronome \(Logic.isOn("Metronome") ? "on" : "off"), count-in \(Logic.isOn("Count In") ? "on" : "off")")
    let e = (attr(Logic.main, "IsDocumentEdited") ?? attr(Logic.main, "AXIsDocumentEdited")) as? Bool
    let alt = (try? FileManager.default.subpathsOfDirectory(atPath: Logic.project + "/Alternatives"))?.filter { $0.hasSuffix("/ProjectData") } ?? []
    let saved = alt.compactMap { (try? FileManager.default.attributesOfItem(atPath: Logic.project + "/Alternatives/" + $0))?[.modificationDate] as? Date }.max()
    if let saved { print("last saved \(saved.formatted(date: .abbreviated, time: .shortened))\(e == true ? ", has unsaved changes" : "")") }
}

/// reading moves nothing in Logic, so point at what is being read
func point(_ s: [String]) {
    let name = s.count > 1 ? s[1] : ""
    switch s[0] {
    case "status": Hand.fly(middle(Logic.button("Tempo")), "Reading the transport")
    case "tracks": Logic.tracks().first.map { Hand.fly(middle($0.e), "Reading the tracks") }
    case "levels": name.hasPrefix("/") ? Hand.send("say Reading a recording") : Hand.fly(middle(Logic.track(name).e), "Reading takes")
    case "show": (name.isEmpty ? Mixer.strips.first : Mixer.strip(name)).map { Hand.fly(middle($0), "Reading the mix") }
    case "look": Hand.fly(middle(App.window), "Looking")
    case "read", "windows": Hand.fly(middle(App.window), "Reading")
    case "list", "menus": Hand.fly(CGPoint(x: frame(App.window).midX, y: 70), "Finding \(name)")
    default: break
    }
}
func run(_ s: [String]) {
    point(s)
    let a = s.dropFirst(), x = Array(a)
    switch s[0] {
    case "help": print(help)
    case "status": status()
    case "show": Mixer.show(x.first)
    case "tracks": Logic.listTracks()
    case "chat":
        let dir = URL(fileURLWithPath: x.joined(separator: " ")).standardizedFileURL.path
        if x[0] == "off" { Hand.store.removeObject(forKey: "t3.project") }
        else if FileManager.default.fileExists(atPath: dir) { Hand.store.set(dir, forKey: "t3.project") }
        else { fail("no folder \(dir)") }
        let r = T3.chats()
        // the arrow reads the project as it starts
        Hand.send("quit")
        usleep(200000)
        Hand.pipe = -1
        Hand.connect()
        print(x[0] == "off" ? "notch chat is off" : r.error ?? "notch chat is on: \(r.list.count) open chats")
    case "on": App.on(x.joined(separator: " "))
    case "launch": App.launch(x.joined(separator: " "))
    case "apps": App.running().forEach { print("\($0.localizedName ?? "")\($0.processIdentifier == NSWorkspace.shared.frontmostApplication?.processIdentifier ? "  (in front)" : "")") }
    case "windows": App.listWindows()
    case "front": App.front(); print("\(App.target.localizedName ?? "") is in front")
    case "place": App.place(x)
    case "list": App.list(x.joined(separator: " "))
    case "read": App.read(x.isEmpty ? nil : x.joined(separator: " "))
    case "fill": App.fill(x[0], x.dropFirst().joined(separator: " "))
    case "waitfor": App.waitFor(x[0], x.count > 1 ? number(x[1]) : 10)
    case "scroll": App.scroll(x[0], x.count > 1 ? number(x[1]) : 1)
    case "levels": Takes.report(x[0])
    case "reduction":
        guard x.last == "aloud" else { fail("this plays the song out loud, end it with: aloud") }
        let b = x.count > 3 ? (number(x[1]), number(x[2])) : Sections.find(x[1])
        Mixer.reduction(x[0], b.0, b.1)
    case "play": Logic.toggle("Play", true)
    case "stop": Logic.stop()
    case "record": Logic.toggle("Record", true)
    case "goto": Logic.jump(Sections.bar(x[0]))
    case "take":
        let b = Sections.bar(x[0])
        Logic.stop()
        Logic.jump(b)
        Logic.toggle("Record", true)
    case "sections": Sections.all().sorted { $0.value[0] < $1.value[0] }.forEach { print("\($0.key): bars \(Int($0.value[0])) to \(Int($0.value[1]))") }
    case "section": Sections.add(x[0], number(x[1]), number(x[2]))
    case "loop": x[0] == "selection" ? App.menu("Navigate > Set Rounded Locators by Selection and Enable Cycle") : Logic.toggle("Cycle", onOff(x[0]))
    case "metronome": Logic.toggle("Metronome", onOff(x[0]))
    case "countin": Logic.toggle("Count In", onOff(x[0]))
    case "select": Logic.trackSwitch(x[0], "Has Focus", true)
    case "mute", "solo", "arm", "monitor":
        Logic.trackSwitch(x[0], ["mute": "Mute", "solo": "Solo", "arm": "Record Enable", "monitor": "Input Monitoring"][s[0]]!, onOff(x[1]))
    case "fader": Mixer.fader(x[0], x[1...])
    case "pan": Mixer.pan(x[0], x[1...])
    case "send": Mixer.send(x[0], x[1], x[2...])
    case "knobs": Plugins.list(x[0], x[1])
    case "set": Plugins.set(x[0], x[1], x[2], x[3...])
    case "power": Plugins.power(x[0], x[1], onOff(x[2]))
    case "open":
        _ = Plugins.open(x[0], x[1])
        Plugins.now?.wasOpen = true
        print("open \(x[0]) \(x[1])")
    case "snapshot": Mixer.snapshot(x[0])
    case "restore": Mixer.restore(x[0])
    case "click": App.click(x.joined(separator: " "))
    case "menus": App.findMenu(x.joined(separator: " "))
    case "menu": App.menu(x.joined(separator: " "))
    case "key": key(x[0])
    case "type": typeText(x.joined(separator: " "))
    case "look": Cua.look(x.isEmpty ? nil : x.joined(separator: " "))
    case "tap": Cua.tap(x)
    case "drag": Cua.drag(x)
    case "doctor": Cua.doctor()
    case "undo": App.undo(x.joined(separator: " "))
    case "save": App.menu("File > Save")
    case "wait": usleep(UInt32(max(0, number(x[0])) * 1000))
    case "say": Hand.send("say " + x.joined(separator: " "))
    case "pace": Hand.store.set(max(0.05, number(x[0])), forKey: "pace"); print("pace \(x[0])")
    case "arrow":
        let p = open(Hand.fifo, O_WRONLY | O_NONBLOCK)
        if x[0] == "off", p >= 0 { _ = write(p, "quit\n", 5); usleep(150000) }
    default: fail("unknown command \(s[0])")
    }
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "overlay" { Overlay.run() }
setvbuf(stdout, nil, _IOLBF, 0)
let plan = steps(arguments.isEmpty ? ["help"] : arguments)
// check every step before the first one moves anything
for s in plan {
    guard let t = table[s[0]] else { fail("unknown command \(s[0])") }
    if s.count - 1 < t.0 { fail("\(s[0]) needs \(t.0) words, see: logic help") }
}
let began = Date()
let asLogic = !(CommandLine.arguments[0] as NSString).lastPathComponent.hasPrefix("mac")
if !["arrow", "help", "doctor"].contains(plan.first?.first ?? "help") { Hand.connect() }
for s in plan {
    if !plain.contains(s[0]) {
        if !anywhere.contains(s[0]) { App.use(Logic.app) }
        else if App.target == nil, !["on", "launch", "apps"].contains(s[0]) {
            App.use(asLogic ? Logic.app : NSWorkspace.shared.frontmostApplication ?? Logic.app)
        }
        // a take being recorded is never disturbed
        if !table[s[0]]!.1, App.target?.processIdentifier == Logic.current?.processIdentifier { Logic.hold() }
    }
    run(s)
}
Plugins.close()
Hand.rest()
if Hand.pipe >= 0 { print(String(format: "%.2f s", -began.timeIntervalSinceNow)) }
