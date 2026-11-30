import Foundation

/// A query that's a path, as in a terminal (decision 81): it starts with `/` or `~/`. What's typed up to the last
/// slash is the folder to list, and what follows narrows it.
public struct PathQuery: Sendable, Equatable {
    /// The folder as typed, `~` kept, with its last slash: "~/Documents/". Tab completes after it.
    public let typedFolder: String
    /// The folder on disk, `~` expanded and doubled slashes made one, with its last slash: "/Users/me/Documents/".
    public let folder: String
    /// What's typed after the last slash: the names that start with it are listed.
    public let prefix: String

    public init?(_ query: String, home: String = NSHomeDirectory()) {
        guard Self.isPath(query), let slash = query.lastIndex(of: "/") else { return nil }
        typedFolder = String(query[...slash])
        prefix = String(query[query.index(after: slash)...])
        var folder = typedFolder.hasPrefix("~/") ? home + "/" + typedFolder.dropFirst(2) : typedFolder
        while let doubled = folder.range(of: "//") { folder.replaceSubrange(doubled, with: "/") }
        self.folder = folder
    }

    /// Whether `query` is a path, without taking it apart.
    public static func isPath(_ query: String) -> Bool {
        query.hasPrefix("/") || query.hasPrefix("~/")
    }

    /// The query with `name` in place of the prefix, as Tab fills it in: a folder ends in `/`, so its contents show.
    public func completed(with name: String, isFolder: Bool) -> String {
        typedFolder + name + (isFolder ? "/" : "")
    }
}

/// A folder's contents, read once and narrowed as the name after the last slash is typed (decision 81).
public struct FolderListing: Sendable {
    public struct Entry: Sendable, Equatable {
        public let name: String
        /// A folder, or a link to one; a package (an app, a bundle) is a file, as in the index.
        public let isFolder: Bool
        /// The name lowercased and without accents, for the prefix to match.
        let folded: String
    }

    /// Why a folder has nothing to list: the launcher says so in place of its rows, so a typo doesn't look like a
    /// folder with no match, nor like one macOS keeps from Pith.
    public enum Problem: Sendable, Equatable {
        /// Nothing at that path.
        case missing
        /// A file, not a folder.
        case notAFolder
        /// macOS keeps it private (Mail, Messages, or a folder whose prompt was answered no): Full Disk Access opens it.
        case keptPrivate
        /// Its permissions don't let the user read it.
        case notPermitted
    }

    /// As `PathQuery.folder` gives it, with its last slash.
    public let folder: String
    /// Sorted as Finder sorts.
    public let entries: [Entry]
    /// Why it couldn't be read, if it couldn't.
    public let problem: Problem?

    /// Reads `folder`. Blocks on the disk (and on macOS's prompt for a protected folder): call it on a worker. A folder
    /// that's missing or can't be read has no entries, and its problem.
    ///
    /// `readdir` names each entry with its type, so only a link (or an entry of unknown type) needs a `stat`: 2,500
    /// entries take a few ms, where `FileManager` took 45.
    public init(reading folder: String) {
        self.folder = folder
        guard let directory = opendir(folder) else {
            entries = []
            problem = Self.problem(errno: errno)
            return
        }
        defer { closedir(directory) }
        var packages = PackageCache()
        var found: [Entry] = []
        while let entry = readdir(directory) {
            let name = withUnsafeBytes(of: entry.pointee.d_name) { bytes in
                String(decoding: bytes.prefix(Int(entry.pointee.d_namlen)), as: UTF8.self)
            }
            guard name != ".", name != ".." else { continue }
            var isFolder: Bool
            switch Int32(entry.pointee.d_type) {
            case DT_DIR:
                isFolder = true
            case DT_LNK, DT_UNKNOWN:
                // A link counts as what it points to.
                var info = stat()
                isFolder = stat(folder + name, &info) == 0 && info.st_mode & S_IFMT == S_IFDIR
            default:
                isFolder = false
            }
            if isFolder, packages.isPackage(name: name) { isFolder = false }
            found.append(Entry(name: name, isFolder: isFolder, folded: Self.fold(name)))
        }
        entries = found.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        problem = nil
    }

    /// A listing already known, in the order given: the snapshots' made-up folders.
    public init(folder: String, entries: [(name: String, isFolder: Bool)], problem: Problem? = nil) {
        self.folder = folder
        self.entries = entries.map { Entry(name: $0.name, isFolder: $0.isFolder, folded: Self.fold($0.name)) }
        self.problem = problem
    }

    /// The problem behind a failed read, from its error code: macOS's privacy protection answers `EPERM`, a
    /// folder's own permissions `EACCES`.
    static func problem(errno code: Int32) -> Problem {
        switch code {
        case ENOENT: .missing
        case ENOTDIR: .notAFolder
        case EPERM: .keptPrivate
        default: .notPermitted
        }
    }

    /// The first `limit` entries whose names start with `prefix`, ignoring case and accents. Hidden names (a leading
    /// dot) only once the prefix starts with one, as in a terminal.
    public func matching(_ prefix: String, limit: Int) -> [Entry] {
        let folded = Self.fold(prefix)
        let showsHidden = prefix.hasPrefix(".")
        var found: [Entry] = []
        for entry in entries where entry.folded.hasPrefix(folded) && (showsHidden || !entry.name.hasPrefix(".")) {
            found.append(entry)
            if found.count == limit { break }
        }
        return found
    }

    /// Where `entry` is on disk.
    public func path(of entry: Entry) -> String {
        folder + entry.name
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
