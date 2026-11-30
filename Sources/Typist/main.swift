import AppKit
import Carbon.HIToolbox

// The typist, for `make latency AUTO=1` (decision 84): types Support/typing-list.txt into Pith at a set pace, the same
// on every run, so on-screen latencies before and after a change compare. It presses keys as a keyboard
// does, through macOS's event system, which needs Accessibility access for the app it runs in. Before every key it
// checks that Pith's panel is up, so no key lands in another app, and using the mouse stops it.

/// How fast the keys come. By default an average person's (Dhakal et al., "Observations on Typing from 136 Million
/// Keystrokes", CHI 2018): 52 words a minute, each key held for 116 ms. Its fast typists, about 90 words a minute, hold
/// a key for 104 ms. The key after a hotkey comes at the same pace.
struct Pace {
    /// Words of five characters a minute.
    var wordsPerMinute = 52.0
    var hold = 0.116
    /// From one line's esc to the next hotkey: not measured, it only keeps the lines apart.
    var pause = 1.0

    /// From one key press to the next.
    var interval: Double { 60 / (wordsPerMinute * 5) }
}

/// A line of the list: the hotkey that opens the panel, then the keys typed, then esc.
struct Line {
    enum Mode { case launcher, clipboard }
    let mode: Mode
    let text: String

    /// The keys typed: `⇥` is Tab.
    var keys: [Character] { Array(text.replacing(" ⇥", with: "⇥")) }
}

/// A key with the modifiers held for it.
struct Press {
    let code: CGKeyCode
    let flags: CGEventFlags
}

struct Stop: Error {
    let reason: String
}

/// The list as `Support/typing-list.txt` writes it: a section per mode, then numbered lines. A range of numbers (`1–10`)
/// is that many lines with nothing typed.
func readList(_ text: String) -> [Line] {
    var mode: Line.Mode?
    var lines: [Line] = []
    for row in text.split(separator: "\n") {
        if row.hasPrefix("Launcher") {
            mode = .launcher
        } else if row.hasPrefix("Clipboard") {
            mode = .clipboard
        } else if let mode, let match = row.wholeMatch(of: /\s+(\d+)(?:–(\d+))?  (.+)/) {
            if let last = match.2.flatMap({ Int($0) }), let first = Int(match.1) {
                lines += Array(repeating: Line(mode: mode, text: ""), count: last - first + 1)
            } else {
                lines.append(Line(mode: mode, text: String(match.3)))
            }
        }
    }
    return lines
}

/// The keyboard layout in use: which key types each character, as a person types it, so the keys go through the same
/// translation as real ones.
struct Layout {
    private let data: Data

    init?() {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
            let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
        else { return nil }
        data = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
    }

    /// Plain, then with ⇧, ⌥, and both: the first that types a character is the one a person would use.
    private static let modifiers: [(carbon: Int, flags: CGEventFlags)] = [
        (0, []), (shiftKey, .maskShift), (optionKey, .maskAlternate),
        (shiftKey | optionKey, [.maskShift, .maskAlternate]),
    ]

    /// The key that types `character`, leaving out the keypad (codes 65–92, with F keys among them) and dead keys.
    func press(typing character: Character) -> Press? {
        if character == "⇥" { return Press(code: CGKeyCode(kVK_Tab), flags: []) }
        for (carbon, flags) in Self.modifiers {
            for code in 0..<128 where !(65...92).contains(code) && typed(by: code, with: carbon) == character {
                return Press(code: CGKeyCode(code), flags: flags)
            }
        }
        return nil
    }

    /// A hotkey's letter, found with ⌘ held as Pith registers it (`KeyLayout`).
    func hotkey(_ letter: Character, flags: CGEventFlags) -> Press? {
        (0..<128).first { typed(by: $0, with: cmdKey)?.lowercased() == String(letter) }
            .map { Press(code: CGKeyCode($0), flags: flags) }
    }

    /// What a key types with these Carbon modifiers: nil for a dead key, or a key that types nothing.
    private func typed(by code: Int, with modifiers: Int) -> Character? {
        data.withUnsafeBytes { bytes in
            guard let layout = bytes.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return nil }
            var deadKeys: UInt32 = 0
            var length = 0
            var characters = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(
                layout, UInt16(code), UInt16(kUCKeyActionDown), UInt32(modifiers >> 8) & 0xFF,
                UInt32(LMGetKbdType()), 0, &deadKeys, characters.count, &length, &characters)
            guard status == noErr, deadKeys == 0, length == 1 else { return nil }
            return Character(String(utf16CodeUnits: characters, count: length))
        }
    }
}

/// Whether Pith's panel is on screen: asked of the window server, never of Pith, so the check doesn't touch what's
/// measured.
func panelIsShown(_ pith: pid_t) -> Bool {
    let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
    let level = Int(CGWindowLevelForKey(.modalPanelWindow))
    return windows.contains { window in
        window[kCGWindowOwnerPID as String] as? Int == Int(pith) && window[kCGWindowLayer as String] as? Int == level
    }
}

/// Types the lines into Pith, checking before each key that it's still safe to.
struct Typist {
    let pith: pid_t
    let pace: Pace
    /// When typing started, and where the pointer was: a click since then, or the pointer moved further than a nudge or
    /// a jittery mouse would move it, is someone at the Mac.
    let started = ProcessInfo.processInfo.systemUptime
    let pointer = CGEvent(source: nil)?.location ?? .zero
    private static let nudge = 50.0
    private let source = CGEventSource(stateID: .hidSystemState)
    private static let escape = Press(code: CGKeyCode(kVK_Escape), flags: [])

    func type(_ presses: [Press], after hotkey: Press) throws(Stop) {
        try waitForPanelToClose()
        try checkMouse()
        press(hotkey)
        for key in presses {
            try checkPanel()
            press(key)
        }
        try checkPanel()
        press(Self.escape)
        wait(pace.pause)
    }

    private func press(_ key: Press) {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: key.code, keyDown: down)
            event?.flags = key.flags
            event?.post(tap: .cghidEventTap)
            wait(down ? pace.hold : pace.interval - pace.hold)
        }
    }

    private func checkPanel() throws(Stop) {
        try checkMouse()
        guard panelIsShown(pith) else { throw Stop(reason: "Pith's panel isn't on screen") }
    }

    private func waitForPanelToClose() throws(Stop) {
        for _ in 0..<20 where panelIsShown(pith) { wait(0.05) }
        guard !panelIsShown(pith) else { throw Stop(reason: "Pith's panel didn't close after esc") }
    }

    private func checkMouse() throws(Stop) {
        let clicks: [CGEventType] = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let idle = clicks.map { CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: $0) }.min() ?? 0
        guard idle > ProcessInfo.processInfo.systemUptime - started else { throw Stop(reason: "the mouse clicked") }
        let now = CGEvent(source: nil)?.location ?? pointer
        guard hypot(now.x - pointer.x, now.y - pointer.y) < Self.nudge else { throw Stop(reason: "the mouse moved") }
    }
}

func wait(_ seconds: Double) {
    if seconds > 0 { Thread.sleep(forTimeInterval: seconds) }
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

/// The command line's options.
struct Options {
    static let usage = """
        typist [--check] [--list FILE] [--wpm WORDS] [--hold SECONDS] [--pause SECONDS] [--countdown SECONDS]
          --check   print the keys each line presses, and whether macOS lets the typist press them; type nothing
        """
    var pace = Pace()
    var listFile = "Support/typing-list.txt"
    var checkOnly = false
    var countdown = 10.0

    init(_ arguments: [String]) {
        var arguments = arguments.makeIterator()
        func number() -> Double {
            guard let text = arguments.next(), let number = Double(text), number >= 0 else { fail(Self.usage) }
            return number
        }
        while let argument = arguments.next() {
            switch argument {
            case "--check": checkOnly = true
            case "--list":
                guard let file = arguments.next() else { fail(Self.usage) }
                listFile = file
            case "--wpm": pace.wordsPerMinute = number()
            case "--hold": pace.hold = number()
            case "--pause": pace.pause = number()
            case "--countdown": countdown = number()
            default: fail(Self.usage)
            }
        }
        guard pace.wordsPerMinute > 0, pace.hold < pace.interval else { fail("A key must be let go before the next.") }
    }
}

setvbuf(stdout, nil, _IOLBF, 0)
let options = Options(Array(CommandLine.arguments.dropFirst()))
let pace = options.pace
let listFile = options.listFile

guard let text = try? String(contentsOfFile: listFile, encoding: .utf8) else { fail("Can't read \(listFile).") }
let lines = readList(text)
guard lines.contains(where: { $0.mode == .launcher }), lines.contains(where: { $0.mode == .clipboard }) else {
    fail("\(listFile) has no launcher or no clipboard lines.")
}
guard let layout = Layout() else { fail("Can't read the keyboard layout in use.") }
guard let commandP = layout.hotkey("p", flags: .maskCommand),
    let commandShiftV = layout.hotkey("v", flags: [.maskCommand, .maskShift])
else { fail("The keyboard layout in use has no P or V.") }
var presses: [[Press]] = []
for line in lines {
    var keys: [Press] = []
    for character in line.keys {
        guard let key = layout.press(typing: character) else {
            fail("No key types \"\(character)\" in the keyboard layout in use.")
        }
        keys.append(key)
    }
    presses.append(keys)
}
let keyCount = presses.map(\.count).reduce(0, +) + 2 * lines.count
let duration = Int(Double(keyCount) * pace.interval + Double(lines.count) * pace.pause)

if options.checkOnly {
    for (line, keys) in zip(lines, presses) {
        let hotkey = line.mode == .launcher ? "⌘P " : "⌘⇧V"
        let codes = keys.map { "\($0.code)" + ($0.flags.isEmpty ? "" : "/\($0.flags.rawValue)") }
        print(hotkey, line.text.isEmpty ? "(nothing)" : line.text, "→", codes.joined(separator: " "))
    }
    print("\(lines.count) lines, \(keyCount) keys with the hotkeys and esc, about \(duration) s.")
    print("⌘P is key \(commandP.code), ⌘⇧V key \(commandShiftV.code).")
    print("Allowed to press keys:", CGPreflightPostEventAccess() ? "yes" : "no, it needs Accessibility access")
    exit(0)
}

let running = NSRunningApplication.runningApplications(withBundleIdentifier: "dev.edoardo.pith")
guard running.count == 1, let pith = running.first?.processIdentifier else {
    fail(running.isEmpty ? "Pith isn't running." : "More than one Pith is running: quit all but one.")
}
guard CGPreflightPostEventAccess() else {
    _ = CGRequestPostEventAccess()
    fail(
        """
        macOS lets the typist press keys only with Accessibility access for the app it runs in (Terminal, say): turn it \
        on in System Settings › Privacy & Security › Accessibility, then run it again.
        """)
}
guard !panelIsShown(pith) else { fail("Close Pith's panel, then run it again.") }

print(
    "Typing \(lines.count) lines into Pith at \(Int(pace.wordsPerMinute)) words a minute",
    "(a key every \(Int(pace.interval * 1000)) ms), about \(duration) s.")
print("Stay away from the keyboard and mouse: using the mouse stops it. Starting in \(Int(options.countdown)) s.")
wait(options.countdown)
let typist = Typist(pith: pith, pace: pace)
do throws(Stop) {
    for (number, (line, keys)) in zip(lines, presses).enumerated() {
        print("\(number + 1)/\(lines.count)", line.mode == .launcher ? "⌘P " : "⌘⇧V", line.text)
        try typist.type(keys, after: line.mode == .launcher ? commandP : commandShiftV)
    }
} catch {
    fail("Stopped: \(error.reason).")
}
print("Done.")
