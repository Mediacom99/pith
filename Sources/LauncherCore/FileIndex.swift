import Dispatch
import Foundation

/// A file or folder that matched a search.
public struct FileHit: Sendable, Equatable {
    public let path: String
    public let isFolder: Bool
    /// Match score plus history boost, comparable with `SearchIndex` scores.
    public let score: Int32
    /// When it was last modified, for files listed newest first (an extension alone, decision 80); nil otherwise.
    public let modified: Date?
}

/// The in-memory index of files and folders, matched by name.
///
/// Stored as a tree in flat arrays: each entry has its name (original UTF-8, in one shared buffer), its parent and
/// its search key, and folders list their children. A hash table finds a child by (parent, name) in O(1), so a path
/// resolves in one step per component. Full paths are rebuilt only for the results shown, so 35k entries take a few
/// MB. Removed entries are marked and skipped, and compacted away once they pile up. Not
/// thread-safe: one owner (`FileSearchEngine`) uses it from one queue.
public struct FileIndex: Sendable {
    private var names: [UInt8] = []
    /// Entry `i`'s name is `names[nameStarts[i] ..< nameStarts[i + 1]]`. A root's name is its absolute path.
    private var nameStarts: [UInt32] = [0]
    private var parents: [Int32] = []
    private var depths: [UInt8] = []
    private var flags: [UInt8] = []
    private var keys = KeyStore()
    /// The history's ranking boost per entry.
    private var boosts: [Int32] = []
    /// When each entry last changed, in seconds since 2001 (`seconds(_:)`), 0 when unknown: an extension asked for
    /// alone lists its files newest first (decision 80).
    private var modified: [UInt32] = []
    /// Children of each folder (and root) that has any. May still list removed entries, which are skipped and
    /// dropped at the next compaction, so removing is O(1).
    private var children: [Int32: [Int32]] = [:]
    /// Live entries by parent and name hash, so a path resolves in O(1) per component.
    private var lookup: [ChildKey: Int32] = [:]
    /// Keys two live children have shared (a hash collision, never seen in practice): only these fall back to
    /// scanning `children`.
    private var collisions: Set<ChildKey> = []
    private var roots: [(path: String, entry: Int32)] = []
    private var removedCount = 0
    private var rootCount = 0

    private static let folder: UInt8 = 1
    private static let removed: UInt8 = 2
    private static let root: UInt8 = 4
    private static let cores = ProcessInfo.processInfo.activeProcessorCount

    public init() {}

    /// Live entries, not counting roots.
    public var count: Int { flags.count - removedCount - rootCount }

    // MARK: Building

    /// Adds a folder to index under: not an entry of its own, never a result.
    @discardableResult
    public mutating func addRoot(_ path: String) -> Int32 {
        if let existing = roots.first(where: { $0.path == path }) { return existing.entry }
        let entry = append(name: path, parent: -1, depth: 0, flag: Self.root | Self.folder, searchable: false)
        roots.append((path, entry))
        rootCount += 1
        return entry
    }

    /// Adds `name` under `parent`, for scans of a folder whose children aren't indexed yet.
    @discardableResult
    mutating func add(name: String, parent: Int32, isFolder: Bool, modified: UInt32 = 0) -> Int32 {
        let entry = append(
            name: name, parent: parent, depth: depths[Int(parent)] &+ 1, flag: isFolder ? Self.folder : 0,
            searchable: true)
        self.modified[Int(entry)] = modified
        children[parent, default: []].append(entry)
        let key = ChildKey(parent: parent, name: name.utf8)
        if lookup[key] == nil { lookup[key] = entry } else { collisions.insert(key) }
        return entry
    }

    /// Adds `path`, or updates whether it's a folder and when it changed. Returns false if `path` is outside the
    /// index: not under a root, its parent folder isn't indexed (ignored, or a file), or it would be deeper than
    /// `maxDepth`.
    @discardableResult
    public mutating func insert(_ path: String, isFolder: Bool, maxDepth: Int = .max, modified: UInt32 = 0) -> Bool {
        if let entry = entry(at: path) {
            guard flags[Int(entry)] & Self.root == 0 else { return true }
            flags[Int(entry)] = (flags[Int(entry)] & ~Self.folder) | (isFolder ? Self.folder : 0)
            self.modified[Int(entry)] = modified
            return true
        }
        guard let slash = path.lastIndex(of: "/"), let parent = entry(at: String(path[..<slash])),
            flags[Int(parent)] & Self.folder != 0, depth(of: parent) < maxDepth
        else { return false }
        add(name: String(path[path.index(after: slash)...]), parent: parent, isFolder: isFolder, modified: modified)
        return true
    }

    /// Records when `path` changed, if it's indexed.
    public mutating func setModified(_ path: String, _ seconds: UInt32) {
        if let entry = entry(at: path) { modified[Int(entry)] = seconds }
    }

    /// A file system time as the index keeps it: whole seconds since 2001, which fit 32 bits until 2137.
    public static func seconds(_ time: timespec) -> UInt32 {
        UInt32(clamping: time.tv_sec - 978_307_200)
    }

    /// Removes `path` and, if it's a folder, everything under it.
    public mutating func remove(_ path: String) {
        guard let entry = entry(at: path), flags[Int(entry)] & Self.root == 0 else { return }
        removeDescendants(of: entry)
        markRemoved(entry)
        compactIfNeeded()
    }

    /// Marks an entry removed and drops it from the lookup table.
    private mutating func markRemoved(_ entry: Int32) {
        guard flags[Int(entry)] & Self.removed == 0 else { return }
        flags[Int(entry)] |= Self.removed
        removedCount += 1
        let parent = parents[Int(entry)]
        let key = ChildKey(parent: parent, name: name(of: entry))
        guard lookup[key] == entry else { return }
        lookup[key] = nil
        // Another live child with the same key takes its place.
        if collisions.contains(key),
            let other = liveChildren(of: parent).first(where: { ChildKey(parent: parent, name: name(of: $0)) == key })
        {
            lookup[key] = other
        }
    }

    private func liveChildren(of folder: Int32) -> some Sequence<Int32> {
        (children[folder] ?? []).lazy.filter { flags[Int($0)] & Self.removed == 0 }
    }

    /// Removes everything under `folder`, but not the folder itself.
    public mutating func removeDescendants(of folder: String) {
        guard let entry = entry(at: folder) else { return }
        removeDescendants(of: entry)
        compactIfNeeded()
    }

    private mutating func removeDescendants(of entry: Int32) {
        guard let kids = children.removeValue(forKey: entry) else { return }
        for kid in kids {
            removeDescendants(of: kid)
            markRemoved(kid)
        }
    }

    /// Replaces every boost: `byPath` gives the boost for each path that has one.
    public mutating func setBoosts(_ byPath: [String: Int32]) {
        for index in boosts.indices { boosts[index] = 0 }
        for (path, boost) in byPath {
            if let entry = entry(at: path) { boosts[Int(entry)] = boost }
        }
    }

    // MARK: Looking up

    /// The entry for an absolute path, walking down from its root one name at a time.
    public func entry(at path: String) -> Int32? {
        guard
            let root = roots.filter({ path == $0.path || path.hasPrefix($0.path + "/") })
                .max(by: { $0.path.count < $1.path.count })
        else { return nil }
        var current = root.entry
        for component in path.dropFirst(root.path.count).split(separator: "/") {
            let utf8 = component.utf8
            let key = ChildKey(parent: current, name: utf8)
            if let match = lookup[key], name(of: match).elementsEqual(utf8) {
                current = match
            } else if collisions.contains(key),
                let match = liveChildren(of: current).first(where: { name(of: $0).elementsEqual(utf8) })
            {
                current = match
            } else {
                return nil
            }
        }
        return current
    }

    public func contains(_ path: String) -> Bool {
        entry(at: path).map { flags[Int($0)] & Self.root == 0 } ?? false
    }

    public func isFolder(_ path: String) -> Bool? {
        entry(at: path).flatMap { flags[Int($0)] & Self.root == 0 ? flags[Int($0)] & Self.folder != 0 : nil }
    }

    /// How many folders below its root an entry is: 1 for a root's direct contents.
    func depth(of entry: Int32) -> Int {
        Int(depths[Int(entry)])
    }

    public func path(of entry: Int32) -> String {
        var chain: [Int32] = []
        var current = entry
        while current >= 0 {
            chain.append(current)
            current = parents[Int(current)]
        }
        var bytes: [UInt8] = []
        for (offset, link) in chain.reversed().enumerated() {
            if offset > 0 { bytes.append(UInt8(ascii: "/")) }
            bytes.append(contentsOf: name(of: link))
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    private func name(of entry: Int32) -> ArraySlice<UInt8> {
        names[Int(nameStarts[Int(entry)])..<Int(nameStarts[Int(entry) + 1])]
    }

    // MARK: Searching

    /// The best `limit` matches for `query`, best first: score plus boost, then shorter name, then index order. Spread
    /// over the cores once the index is big enough to be worth it.
    ///
    /// The query's last word (`QueryTerms`) must match the name. Each earlier word must match the name too, or a
    /// folder above it, which counts half: a match in the name says more than one in the path.
    ///
    /// Extensions asked for (`*.pdf`, decision 80) keep only files with one of them. Asked for alone, they list those
    /// files newest first, their score their time.
    public func search(_ query: String, limit: Int) -> [FileHit] {
        let terms = QueryTerms(query)
        let words = terms.nameWords
        let extensions = terms.extensions.map { SearchKey($0).bytes }
        // No path has that many words, and each word before the last takes a score per entry: a pasted paragraph
        // finds no file, at once.
        guard limit > 0, !words.isEmpty || !extensions.isEmpty, !flags.isEmpty, words.count <= Self.maxWords else {
            return []
        }
        let pathWords = Array(words.dropLast())
        let above = scoresAbove(pathWords)
        let total = flags.count
        let chunks = min(max(1, total / 4096), Self.cores)
        var tops = [[Candidate]](repeating: [], count: chunks)
        withBuffers(above: above) { buffers in
            tops.withUnsafeMutableBufferPointer { tops in
                // Each chunk reads the shared, unchanging buffers and writes only its own slot.
                nonisolated(unsafe) let tops = tops
                DispatchQueue.concurrentPerform(iterations: chunks) { chunk in
                    let range = (chunk * total / chunks)..<((chunk + 1) * total / chunks)
                    tops[chunk] =
                        if let lastWord = words.last {
                            Self.bestMatches(
                                in: range, of: buffers, lastWord: lastWord, pathWords: pathWords,
                                extensions: extensions, limit: limit)
                        } else {
                            Self.newest(in: range, of: buffers, extensions: extensions, limit: limit)
                        }
                }
            }
        }

        var merged = TopMatches(limit: limit)
        for candidate in tops.joined() { merged.insert(candidate) }
        let byDate = words.isEmpty
        return merged.items.map {
            FileHit(
                path: path(of: Int32($0.index)), isFolder: flags[$0.index] & Self.folder != 0, score: $0.score,
                modified: byDate && modified[$0.index] != 0
                    ? Date(timeIntervalSinceReferenceDate: TimeInterval(modified[$0.index])) : nil)
        }
    }

    /// The index's flat arrays, pinned as buffers for one search. `@unchecked Sendable`: the search's chunks read
    /// them at once, and nothing writes to them while `withBuffers` holds them.
    private struct Buffers: @unchecked Sendable {
        let bytes: UnsafeBufferPointer<UInt8>
        let bonus: UnsafeBufferPointer<UInt8>
        let starts: UnsafeBufferPointer<UInt32>
        let masks: UnsafeBufferPointer<UInt64>
        let flags: UnsafeBufferPointer<UInt8>
        let boosts: UnsafeBufferPointer<Int32>
        let parents: UnsafeBufferPointer<Int32>
        let modified: UnsafeBufferPointer<UInt32>
        /// `scoresAbove`'s scores for the query's earlier words.
        let above: UnsafeBufferPointer<Int32>
    }

    /// Calls `body` with the arrays pinned: the buffers are valid only inside it.
    private func withBuffers(above: [Int32], _ body: (Buffers) -> Void) {
        keys.bytes.withUnsafeBufferPointer { bytes in
            keys.bonus.withUnsafeBufferPointer { bonus in
                keys.starts.withUnsafeBufferPointer { starts in
                    keys.masks.withUnsafeBufferPointer { masks in
                        flags.withUnsafeBufferPointer { flags in
                            boosts.withUnsafeBufferPointer { boosts in
                                parents.withUnsafeBufferPointer { parents in
                                    modified.withUnsafeBufferPointer { modified in
                                        above.withUnsafeBufferPointer { above in
                                            body(
                                                Buffers(
                                                    bytes: bytes, bonus: bonus, starts: starts, masks: masks,
                                                    flags: flags, boosts: boosts, parents: parents, modified: modified,
                                                    above: above))
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// The best `limit` entries in `range`: the last word scored on the name, plus each earlier word's best on the
    /// name or, at half, on a folder above it. An entry that one of the words doesn't match is left out.
    private static func bestMatches(
        in range: Range<Int>, of buffers: Buffers, lastWord: String, pathWords: [String], extensions: [[UInt8]],
        limit: Int
    ) -> [Candidate] {
        var last = FuzzyMatcher(query: lastWord)
        var others = pathWords.map(FuzzyMatcher.init(query:))
        var top = TopMatches(limit: limit)
        let total = buffers.flags.count
        let skip = removed | root
        entries: for index in range where buffers.flags[index] & skip == 0 {
            let start = Int(buffers.starts[index])
            let end = Int(buffers.starts[index + 1])
            let text = UnsafeBufferPointer(rebasing: buffers.bytes[start..<end])
            if !extensions.isEmpty, buffers.flags[index] & folder != 0 || !hasExtension(text, extensions) { continue }
            let textBonus = UnsafeBufferPointer(rebasing: buffers.bonus[start..<end])
            guard var score = last.score(text: text, bonus: textBonus, mask: buffers.masks[index]) else { continue }
            let parent = Int(buffers.parents[index])
            for word in others.indices {
                let inName = others[word].score(text: text, bonus: textBonus, mask: buffers.masks[index])
                let inPath = parent >= 0 ? buffers.above[word * total + parent] : none
                let best = max(inName ?? none, inPath == none ? none : inPath / 2)
                guard best != none else { continue entries }
                score += best
            }
            top.insert(Candidate(score: score + buffers.boosts[index], length: end - start, index: index))
        }
        return top.items
    }

    /// The newest `limit` files in `range` with one of `extensions`.
    private static func newest(in range: Range<Int>, of buffers: Buffers, extensions: [[UInt8]], limit: Int)
        -> [Candidate]
    {
        var top = TopMatches(limit: limit)
        let skip = removed | root | folder
        for index in range where buffers.flags[index] & skip == 0 {
            let start = Int(buffers.starts[index])
            let end = Int(buffers.starts[index + 1])
            guard hasExtension(UnsafeBufferPointer(rebasing: buffers.bytes[start..<end]), extensions) else { continue }
            top.insert(Candidate(score: Int32(clamping: buffers.modified[index]), length: end - start, index: index))
        }
        return top.items
    }

    /// Whether a folded name ends in one of the folded `extensions`, after a dot with something before it, with only
    /// the extension's last part possibly unfinished: `pd` takes `report.pdf`, `tar.g` takes `logs.tar.gz`, `tar`
    /// doesn't (decisions 80, 85).
    static func hasExtension(_ name: UnsafeBufferPointer<UInt8>, _ extensions: [[UInt8]]) -> Bool {
        let dotByte = UInt8(ascii: ".")
        guard let dot = name.lastIndex(of: dotByte), dot > 0 else { return false }
        let own = name[(dot + 1)...]
        return extensions.contains { ext in
            let split = ext.lastIndex(of: dotByte)
            guard own.starts(with: split.map { ext[($0 + 1)...] } ?? ext[...]) else { return false }
            guard let split else { return true }
            // The parts before the last are whole, after a dot with something before it.
            let head = ext[..<split]
            let before = name[..<dot]
            return before.count > head.count + 1 && before[before.endIndex - head.count - 1] == dotByte
                && before.suffix(head.count).elementsEqual(head)
        }
    }

    private static let none = Int32.min
    /// The most words a file search takes.
    static let maxWords = 16

    /// For each word and each folder, the best the word scores on that folder's name or any folder above it, laid
    /// out as `word * count + entry`; `none` where it matches none. One pass in index order, since parents always
    /// come before their children. Empty when there are no such words.
    private func scoresAbove(_ words: [String]) -> [Int32] {
        guard !words.isEmpty else { return [] }
        let total = flags.count
        var scores = [Int32](repeating: Self.none, count: words.count * total)
        var matchers = words.map(FuzzyMatcher.init(query:))
        keys.bytes.withUnsafeBufferPointer { bytes in
            keys.bonus.withUnsafeBufferPointer { bonus in
                for entry in flags.indices
                where flags[entry] & Self.folder != 0 && flags[entry] & Self.removed == 0 {
                    let parent = Int(parents[entry])
                    let start = Int(keys.starts[entry])
                    let end = Int(keys.starts[entry + 1])
                    for word in words.indices {
                        var best = parent >= 0 ? scores[word * total + parent] : Self.none
                        if flags[entry] & Self.root == 0,
                            let score = matchers[word].score(
                                text: UnsafeBufferPointer(rebasing: bytes[start..<end]),
                                bonus: UnsafeBufferPointer(rebasing: bonus[start..<end]), mask: keys.masks[entry])
                        {
                            best = max(best, score)
                        }
                        scores[word * total + entry] = best
                    }
                }
            }
        }
        return scores
    }

    /// What the index holds in memory, from its arrays' and tables' capacities: an estimate that ignores allocator
    /// overhead.
    public var memoryBytes: Int {
        func size<T>(_ array: [T]) -> Int { array.capacity * MemoryLayout<T>.stride }
        let childLists = children.values.reduce(0) { $0 + size($1) + 32 }
        return size(names) + size(nameStarts) + size(parents) + size(depths) + size(flags) + size(boosts)
            + size(modified)
            + keys.memoryBytes + childLists
            + children.capacity * (MemoryLayout<Int32>.stride + MemoryLayout<[Int32]>.stride + 1)
            + lookup.capacity * (MemoryLayout<ChildKey>.stride + MemoryLayout<Int32>.stride + 1)
    }

    /// Reallocates every array at its exact size: after a full scan they can hold up to twice what they need.
    public mutating func trim() {
        func exact<T>(_ array: inout [T]) { array = array.withUnsafeBufferPointer { Array($0) } }
        exact(&names)
        exact(&nameStarts)
        exact(&parents)
        exact(&depths)
        exact(&flags)
        exact(&boosts)
        exact(&modified)
        keys.trim()
    }

    // MARK: Storage

    private mutating func append(name: String, parent: Int32, depth: UInt8, flag: UInt8, searchable: Bool) -> Int32 {
        let entry = Int32(flags.count)
        names.append(contentsOf: name.utf8)
        nameStarts.append(UInt32(names.count))
        parents.append(parent)
        depths.append(depth)
        flags.append(flag)
        boosts.append(0)
        modified.append(0)
        keys.append(searchable ? name : "")
        return entry
    }

    /// Rebuilds the arrays without removed entries once they're more than a quarter of the index.
    private mutating func compactIfNeeded() {
        guard removedCount > 1024, removedCount * 4 > flags.count else { return }
        var compacted = FileIndex()
        compacted.keys.reserveCapacity(keys: count + rootCount, bytes: keys.bytes.count)
        var renumbered = [Int32](repeating: -1, count: flags.count)
        // Parents always come before their children, so one pass in order rebuilds the tree.
        for index in flags.indices where flags[index] & Self.removed == 0 {
            let entry = Int32(index)
            let name = String(decoding: name(of: entry), as: UTF8.self)
            if flags[index] & Self.root != 0 {
                renumbered[index] = compacted.addRoot(name)
            } else if parents[index] >= 0, renumbered[Int(parents[index])] >= 0 {
                let new = compacted.add(
                    name: name, parent: renumbered[Int(parents[index])], isFolder: flags[index] & Self.folder != 0,
                    modified: modified[index])
                compacted.boosts[Int(new)] = boosts[index]
                renumbered[index] = new
            }
        }
        self = compacted
    }
}

/// A child's slot in `FileIndex.lookup`: its parent and a 64-bit FNV-1a hash of its name.
private struct ChildKey: Hashable {
    let parent: Int32
    let name: UInt64

    init(parent: Int32, name: some Sequence<UInt8>) {
        self.parent = parent
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in name { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        self.name = hash
    }
}

struct Candidate {
    let score: Int32
    /// Name length, the first tie-breaker: shorter wins.
    let length: Int
    let index: Int

    /// Better first: higher score, then shorter name, then earlier in the index.
    func isBetter(than other: Candidate) -> Bool {
        if score != other.score { return score > other.score }
        if length != other.length { return length < other.length }
        return index < other.index
    }
}

/// The best `limit` candidates seen so far, kept sorted best first. Inserting a candidate that can't make the list
/// costs one comparison.
struct TopMatches {
    let limit: Int
    private(set) var items: [Candidate] = []

    init(limit: Int) {
        self.limit = limit
        items.reserveCapacity(limit)
    }

    mutating func insert(_ candidate: Candidate) {
        if items.count == limit {
            guard let worst = items.last, candidate.isBetter(than: worst) else { return }
            items.removeLast()
        }
        var low = 0
        var high = items.count
        while low < high {
            let middle = (low + high) / 2
            if items[middle].isBetter(than: candidate) { low = middle + 1 } else { high = middle }
        }
        items.insert(candidate, at: low)
    }
}

extension FileIndex {
    /// A name's last path component, for paths given as strings.
    static func name(of path: String) -> Substring {
        path.lastIndex(of: "/").map { path[path.index(after: $0)...] } ?? path[...]
    }
}
