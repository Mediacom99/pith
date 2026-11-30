import AppKit
import LauncherCore
import TestSupport
import Testing

@testable import Launcher

/// How Pith's work per keystroke and its memory grow with the files and the clips (`FEATURES.md` §1, decision 83):
/// the same typing over made-up homes of 10k to 500k files, and over 1k to 20k clips, in a real panel that's never
/// put on screen. Timings, not assertions: run with `make bench`.
@Suite(.serialized) struct GrowthBenchmark {
    /// Typed one keystroke at a time, as in the launcher: an app, words, an extension alone and with a word (decision
    /// 80), two words, and letters nothing matches; "" clears the field.
    private static let typing = [
        "s", "sa", "saf", "safa", "", "b", "bu", "bud", "budg", "budget", "", "r", "re", "rep", "repo", "", "*", "*.",
        "*.p", "*.pd", "*.pdf", "", "i", "in", "inv", "inv ", "inv *", "inv *.", "inv *.p", "inv *.pd", "inv *.pdf", "",
        "p", "pr", "pro", "pro ", "pro r", "pro re", "", "q", "qq", "qqq", "qqqz", "",
    ]
    private static let rounds = Int(ProcessInfo.processInfo.environment["UI_BENCH_ROUNDS"] ?? "30")!

    @Test func files() async {
        let apps = AppScanner.scan(AppScanner.defaultRoots, extras: AppScanner.defaultExtras)
        print("growth with files: \(apps.count) apps too, \(Self.rounds) rounds of \(Self.typing.count) keystrokes")
        let items = apps + Command.allCases.map(Item.init(command:))
        // Not counted: what the process does once (the apps' icons, fonts) would otherwise land on the smallest home.
        _ = await Self.measure(Self.typing, in: makePanel(items: items, files: FileSearchEngine()))
        var previous: (count: Int, measured: Measured)?
        for count in [10_000, 50_000, 100_000, 250_000, 500_000] {
            let before = footprint()
            let index = Self.madeUpHome(count)
            let held = footprint() - before
            let files = FileSearchEngine()
            await files.use(index)
            let panel = makePanel(items: items, files: files)
            let measured = await Self.measure(Self.typing, in: panel)
            print(
                "  \(index.count) files: index \(Self.megabytes(index.memoryBytes)), \(index.memoryBytes / index.count) bytes a file (footprint +\(Self.megabytes(held)))"
            )
            print(measured.report)
            if let previous { print("    " + Self.growth(from: previous, to: (index.count, measured))) }
            previous = (index.count, measured)
        }
    }

    @Test func clipboard() async throws {
        let typing = ["d", "do", "doc", "dock", "docker", "", "a", "ac", "acme", "acme-4", "acme-42", ""]
        print("growth with clips: 1 in 16 a screenshot, \(Self.rounds) rounds of \(typing.count) keystrokes")
        // Not counted: what the process does once, as for the files.
        let warmUp = FileManager.default.temporaryDirectory.appending(path: "PithBench-growth-\(UUID())")
        defer { try? FileManager.default.removeItem(at: warmUp) }
        let first = try await clipboardPanel(warmUp, try madeUpClips(200))
        first.launcher.prepareToShow(.clipboard)
        _ = await Self.measure(typing, in: first)
        var previous: (count: Int, measured: Measured)?
        for count in [1_000, 5_000, 20_000] {
            let folder = FileManager.default.temporaryDirectory.appending(path: "PithBench-growth-\(UUID())")
            defer { try? FileManager.default.removeItem(at: folder) }
            let panel = try await clipboardPanel(folder, try madeUpClips(count))
            // What the history holds, loaded again from the same store as at launch.
            let before = footprint()
            let reloaded = ClipboardHistory(store: ClipboardStore(folder: folder))
            await reloaded.load()
            let held = footprint() - before
            panel.launcher.prepareToShow(.clipboard)
            let measured = await Self.measure(typing, in: panel)
            print(
                "  \(reloaded.index.count) clips: \(held / count) bytes a clip (footprint +\(Self.megabytes(held)))"
            )
            print(measured.report)
            if let previous { print("    " + Self.growth(from: previous, to: (count, measured))) }
            previous = (count, measured)
        }
    }

    /// Each keystroke after a round that warms up the cell views: the update (the search, the rows, the tile and the
    /// panel's size), then drawing the whole panel, which on screen draws only what changed.
    private static func measure(_ typing: [String], in panel: LauncherPanel) async -> Measured {
        let view = panel.contentView!
        let clock = ContinuousClock()
        var measured = Measured()
        for round in 0...rounds {
            for query in typing {
                let height = panel.frame.height
                let start = clock.now
                await type(query, in: panel)
                let updated = clock.now
                panel.displayIfNeeded()
                // Forces every view to actually draw, as the screen would.
                let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
                view.cacheDisplay(in: view.bounds, to: bitmap)
                guard round > 0 else { continue }
                let update = updated - start
                measured.update.add(update)
                measured.draw.add(clock.now - updated)
                if panel.frame.height == height { measured.sameSize.add(update) } else { measured.resized.add(update) }
                measured.byQuery[query, default: Samples()].add(update)
            }
        }
        return measured
    }

    struct Measured {
        var update = Samples()
        var draw = Samples()
        /// The updates that left the panel's size alone, and those that grew or shrank it.
        var sameSize = Samples()
        var resized = Samples()
        var byQuery: [String: Samples] = [:]

        var report: String {
            let slowest = byQuery.sorted { $0.value.median > $1.value.median }.prefix(4)
                .map { "\"\($0.key)\" \(Samples.ms($0.value.median))" }
            return """
                    update: \(update.summary)
                      without resizing the panel (\(sameSize.values.count)): \(sameSize.summary)
                      resizing it (\(resized.values.count)): \(resized.summary)
                      slowest, by median: \(slowest.joined(separator: ", "))
                    drawing the whole panel: \(draw.summary)
                """
        }
    }

    /// "5.0× the count: the update's median 1.1×, 19 in 20 1.0×; without resizing, 1.2× and 1.1×"
    private static func growth(from old: (count: Int, measured: Measured), to new: (count: Int, measured: Measured))
        -> String
    {
        func times(_ new: Double, _ old: Double) -> String { String(format: "%.1f×", new / old) }
        let (was, now) = (old.measured, new.measured)
        return
            "\(times(Double(new.count), Double(old.count))) the count: the update's median \(times(now.update.median, was.update.median)), 19 in 20 \(times(now.update.p95, was.update.p95)); without resizing, \(times(now.sameSize.median, was.sameSize.median)) and \(times(now.sameSize.p95, was.sameSize.p95))"
    }

    private static func megabytes(_ bytes: Int) -> String { String(format: "%.1f MB", Double(bytes) / 1_048_576) }

    /// A made-up home folder of `count` files and folders, the same on every run: names of one to three words from a
    /// fixed list, half with a number, one entry in ten a folder, folders up to 6 deep, each changed in the two years
    /// before 20 November 2026.
    static func madeUpHome(_ count: Int) -> FileIndex {
        var random = SplitMix64(seed: 2026)
        let words = [
            "project", "report", "final", "draft", "invoice", "photo", "screen", "shot", "notes", "budget", "design",
            "spec", "meeting", "backup", "archive", "readme", "config", "index", "main", "test", "acme", "client",
            "summary", "plan", "roadmap", "brand", "logo", "slides", "contract", "receipt", "travel", "tax", "home",
            "family", "music", "video", "recording", "export", "build", "release", "source", "assets", "icons", "data",
            "results", "analysis", "quarterly", "review", "agenda", "letter", "statement", "lease", "manual", "guide",
            "Résumé", "Präsentation", "Q3", "2026", "v2",
        ]
        let extensions = [
            ".pdf", ".pdf", ".png", ".png", ".png", ".jpg", ".jpg", ".heic", ".md", ".md", ".txt", ".swift", ".swift",
            ".ts", ".ts", ".js", ".json", ".docx", ".xlsx", ".key", ".zip", ".mov", ".csv", ".html",
        ]
        let separators = [" ", "-", "_", ""]
        let newest = UInt32(
            Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 11, day: 20))!
                .timeIntervalSinceReferenceDate)
        let twoYears = UInt32(2 * 365 * 86_400)
        let home = "/Users/me"
        var index = FileIndex()
        index.addRoot(home)
        var folders = [(path: home, depth: 0)]
        for number in 0..<count {
            let parent = folders[Int.random(in: 0..<folders.count, using: &random)]
            var name = (0..<Int.random(in: 1...3, using: &random)).map { _ in words.randomElement(using: &random)! }
                .joined(separator: separators.randomElement(using: &random)!)
            if Bool.random(using: &random) { name += " \(number)" }
            let isFolder = parent.depth < 6 && Int.random(in: 0..<10, using: &random) == 0
            if !isFolder { name += extensions.randomElement(using: &random)! }
            let path = parent.path + "/" + name
            let modified = newest - UInt32.random(in: 0..<twoYears, using: &random)
            index.insert(path, isFolder: isFolder, modified: modified)
            if isFolder { folders.append((path, parent.depth + 1)) }
        }
        index.trim()
        return index
    }
}

/// `count` clips over a month, oldest first: mostly commands and settings in text, 1 in 16 a screenshot, each a
/// different size so none is a copy of another.
func madeUpClips(_ count: Int) throws -> [(content: ClipContent, source: String?, minutesAgo: Double)] {
    let minutesApart = 30 * 24 * 60 / Double(count)
    return try (0..<count).map { number in
        let minutesAgo = Double(count - number) * minutesApart
        if number % 16 == 7 {
            let png = try flatPNG(width: 2_880 - number / 16 % 1_400, height: 1_800)
            return (ClipContent(kind: .image, text: "", items: [], image: png), nil, minutesAgo)
        }
        let body =
            "docker compose -f deploy/acme-\(number).yml up --build\nservices:\n  web:\n    image: acme/site:\(number)\n"
        return (text(body), number % 3 == 0 ? "com.apple.Terminal" : nil, minutesAgo)
    }
}
