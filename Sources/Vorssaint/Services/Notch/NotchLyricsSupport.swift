// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct NotchMusicIdentity: Equatable {
    let title: String
    let artist: String
    let album: String
    let duration: Double
    let bundle: String?
    let pid: Int32?
    let itemIdentifier: String?

    init(_ playback: NotchPlayback) {
        title = playback.track.title ?? ""
        artist = playback.track.artist ?? ""
        album = playback.track.album ?? ""
        duration = playback.duration.rounded()
        bundle = playback.track.appBundleIdentifier
        pid = playback.track.appPID
        itemIdentifier = playback.itemIdentifier
    }
}

struct NotchLyricLine: Equatable, Identifiable {
    let time: Double
    let text: String
    var id: Double { time }
}

struct NotchLyrics: Equatable {
    let lines: [NotchLyricLine]
    let plain: String
    let instrumental: Bool

    /// Highlighting changes only at lyric boundaries. Rebuild this schedule
    /// when playback or the user's offset changes, with no clock while paused.
    func changeDates(for playback: NotchPlayback, offset: Double, from now: Date) -> [Date] {
        var dates = [now]
        guard playback.isPlaying, playback.hasPosition, playback.rate.isFinite, playback.rate > 0,
              offset.isFinite else { return dates }
        let position = playback.position(at: now)
        for line in lines {
            let target = line.time + offset
            guard target > position, target <= playback.duration else { continue }
            let time = playback.sampledAt.timeIntervalSinceReferenceDate
                + (target - playback.elapsed) / playback.rate
            guard time.isFinite else { continue }
            // Round toward the new verse: inverse rate/date arithmetic must
            // not leave the highlight just before its boundary until the next verse.
            dates.append(Date(timeIntervalSinceReferenceDate: max(now.timeIntervalSinceReferenceDate, time).nextUp))
        }
        // SwiftUI can omit the last entry of a finite explicit timeline.
        // Leave a terminal entry beyond playback so the final verse is delivered,
        // without recurring wakeups or any scheduled work while paused.
        if dates.count > 1 { dates.append(.distantFuture) }
        return dates
    }

    func activeIndex(at position: Double, offset: Double = 0) -> Int? {
        guard position.isFinite, offset.isFinite else { return nil }
        let time = position - offset
        var lower = 0
        var upper = lines.count
        while lower < upper {
            let middle = lower + (upper - lower) / 2
            if lines[middle].time <= time { lower = middle + 1 } else { upper = middle }
        }
        return lower == 0 ? nil : lower - 1
    }
}

/// At most one recording's lyrics and adjustment remain in memory. Hiding the
/// view does not alter this cache; a different or absent playback clears it.
struct NotchLyricsMemory {
    private(set) var track: NotchMusicIdentity?
    private(set) var lyrics: NotchLyrics?
    private(set) var offset = 0.0

    mutating func select(_ next: NotchMusicIdentity?) {
        guard next != track else { return }
        track = next
        lyrics = nil
        offset = 0
    }

    @discardableResult mutating func replace(_ lyrics: NotchLyrics?, for expected: NotchMusicIdentity) -> Bool {
        guard track == expected else { return false }
        self.lyrics = lyrics
        offset = 0
        return true
    }

    mutating func adjustOffset(by amount: Double) {
        guard track != nil, amount.isFinite else { return }
        offset = min(10, max(-10, ((offset + amount) * 4).rounded() / 4))
    }

    mutating func resetOffset() { offset = 0 }
    mutating func clear() { self = Self() }
}

struct NotchLyricsLookup: Equatable {
    enum Kind: Equatable { case get, search }
    enum Outcome: Equatable {
        case data(Data)
        /// The service has no such record, or answered with something unusable.
        case missing
        /// A server error, rate limit, timeout or lost connection: worth asking again.
        case transient

        init(status: Int?, accepted: Bool, failed: Bool, data: Data) {
            if accepted && !failed { self = .data(data); return }
            guard let status else { self = .transient; return }
            if status >= 500 || status == 429 { self = .transient; return }
            // A 200 refused past its bound is unusable; one cut off by the network is not.
            self = status == 200 && accepted ? .transient : .missing
        }
    }
    let url: URL
    let kind: Kind
    var maximumBytes: Int { kind == .search ? NotchLyricsSupport.maximumSearchBytes : NotchLyricsSupport.maximumBytes }

    func decode(_ data: Data, for track: NotchMusicIdentity) -> NotchLyrics? {
        kind == .search ? NotchLyricsSupport.decodeSearch(data, for: track) : NotchLyricsSupport.decode(data, for: track)
    }
}

enum NotchLyricsSupport {
    static let maximumBytes = 128 * 1024
    static let maximumLines = 2000
    /// A search lists up to twenty recordings, each with its full lyrics.
    static let maximumSearchBytes = 1024 * 1024
    static let maximumSearchResults = 20

    static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        NotchSupport.isEnabled(in: defaults) && AppFeature.notchLyrics.isAvailable(in: defaults)
            && defaults.bool(forKey: DefaultsKey.notchLyricsEnabled)
            && NotchSupport.modules(in: defaults).contains(.music)
    }

    static func onlineEnabled(in defaults: UserDefaults = .standard) -> Bool {
        isEnabled(in: defaults) && defaults.bool(forKey: DefaultsKey.notchLyricsOnline)
    }

    static func lookupURL(for track: NotchMusicIdentity) -> URL? {
        let album = catalogAlbum(track.album)
        guard [track.title, track.artist].allSatisfy({ !$0.isEmpty && $0.utf8.count <= 1024 }),
              album.isEmpty || album.utf8.count <= 1024,
              track.duration.isFinite, (1...3600).contains(track.duration) else { return nil }
        var url = URLComponents(string: "https://lrclib.net/api/get")!
        // The release only separates two recordings of one song, and a player
        // that reports none has nothing to send: the request leaves the field
        // out rather than naming a release the service has no record of. A
        // reported album stays inside the same byte bound as the other fields.
        var items = [URLQueryItem(name: "track_name", value: track.title),
                     URLQueryItem(name: "artist_name", value: track.artist)]
        if !album.isEmpty { items.append(URLQueryItem(name: "album_name", value: album)) }
        items.append(URLQueryItem(name: "duration", value: String(track.duration)))
        url.queryItems = items
        return url.url
    }

    /// The requests tried in order until one names this recording. The exact
    /// lookup comes first; players and LRCLIB disagree on edition tags
    /// ("[Explicit]", "(Remastered)"), joint artists and releases, so a miss
    /// retries with the cleaned title and lead artist and no album, then a search.
    static func lookups(for track: NotchMusicIdentity) -> [NotchLyricsLookup] {
        guard let exact = lookupURL(for: track) else { return [] }
        var result = [NotchLyricsLookup(url: exact, kind: .get)]
        let title = editionless(track.title)
        let artist = leadArtist(track.artist)
        let loose = URLComponents(string: "https://lrclib.net/api/get").flatMap { url -> URL? in
            var url = url
            url.queryItems = [URLQueryItem(name: "track_name", value: title),
                              URLQueryItem(name: "artist_name", value: artist),
                              URLQueryItem(name: "duration", value: String(track.duration))]
            return url.url
        }
        if let loose, loose != exact { result.append(NotchLyricsLookup(url: loose, kind: .get)) }
        if var search = URLComponents(string: "https://lrclib.net/api/search") {
            search.queryItems = [URLQueryItem(name: "track_name", value: title),
                                 URLQueryItem(name: "artist_name", value: artist)]
            if let url = search.url { result.append(NotchLyricsLookup(url: url, kind: .search)) }
        }
        return result
    }

    static func decode(_ data: Data, for track: NotchMusicIdentity) -> NotchLyrics? {
        guard data.count <= maximumBytes,
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              matches(object, track) else { return nil }
        return lyrics(from: object, for: track)
    }

    /// A search lists every recording LRCLIB holds under the title and artist.
    /// Among those naming this recording, timed lyrics win, then the player's
    /// release, then the closest length.
    static func decodeSearch(_ data: Data, for track: NotchMusicIdentity) -> NotchLyrics? {
        guard data.count <= maximumSearchBytes,
              let objects = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
        let album = editionless(catalogAlbum(track.album))
        func rank(_ object: [String: Any]) -> (Int, Int, Double) {
            let synced = (object["syncedLyrics"] as? String).map { !$0.isEmpty } == true
            let sameAlbum = !album.isEmpty && editionless(catalogAlbum(object["albumName"] as? String ?? "")) == album
            return (synced ? 0 : 1, sameAlbum ? 0 : 1, abs((object["duration"] as? Double ?? 0) - track.duration))
        }
        return objects.prefix(maximumSearchResults)
            .filter { matches($0, track) }
            .sorted { rank($0) < rank($1) }
            .lazy.compactMap { lyrics(from: $0, for: track) }.first
    }

    private static func lyrics(from object: [String: Any], for track: NotchMusicIdentity) -> NotchLyrics? {
        let plain = (object["plainLyrics"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let instrumental = object["instrumental"] as? Bool == true
        let parsed = parse(object["syncedLyrics"] as? String ?? "", duration: track.duration)
        guard instrumental || !plain.isEmpty || !parsed.isEmpty else { return nil }
        return NotchLyrics(lines: instrumental ? [] : parsed, plain: instrumental ? "" : plain,
                           instrumental: instrumental)
    }

    /// The same recording: its title once edition tags are dropped, its artist
    /// or lead artist, and its length within two seconds. "(Live)" and other
    /// version names stay in the title, and the length separates edits. The
    /// release is not required: a single, album and compilation share lyrics.
    static func matches(_ object: [String: Any], _ track: NotchMusicIdentity) -> Bool {
        guard let title = object["trackName"] as? String, let artist = object["artistName"] as? String,
              let duration = object["duration"] as? Double, duration.isFinite,
              abs(duration - track.duration) <= 2,
              !track.title.isEmpty, !track.artist.isEmpty else { return false }
        return comparable(editionless(title)) == comparable(editionless(track.title))
            && (comparable(artist) == comparable(track.artist)
                || comparable(leadArtist(artist)) == comparable(leadArtist(track.artist)))
    }

    /// Apple Music names singles and EPs "Title - Single" and "Title - EP",
    /// while LRCLIB stores the release title alone. Other qualifiers still count.
    static func catalogAlbum(_ album: String) -> String {
        let trimmed = album.trimmingCharacters(in: .whitespacesAndNewlines)
        for suffix in [" - Single", " - EP"] {
            guard let range = trimmed.range(of: suffix, options: [.anchored, .backwards, .caseInsensitive]),
                  range.lowerBound > trimmed.startIndex else { continue }
            return String(trimmed[..<range.lowerBound])
        }
        return trimmed
    }

    private static let editionWords: Set<String> = ["remaster", "remastered", "explicit", "clean", "deluxe",
                                                    "expanded", "anniversary", "edition", "mono", "stereo"]
    private static let creditPrefixes = ["feat.", "feat ", "ft.", "featuring ", "with "]

    /// Drops the tags stores add to one recording: "(Remastered 2011)",
    /// "[Explicit]", "- 2009 Remaster", "(feat. Someone)". Version names such
    /// as "(Live)" or "(Acoustic)" name a different recording and stay.
    static func editionless(_ value: String) -> String {
        var text = value.trimmingCharacters(in: .whitespacesAndNewlines)
        func isEdition(_ tag: Substring) -> Bool {
            let lower = tag.lowercased().trimmingCharacters(in: .whitespaces)
            return creditPrefixes.contains { lower.hasPrefix($0) }
                || lower.split(whereSeparator: { !$0.isLetter }).contains { editionWords.contains(String($0)) }
        }
        var changed = true
        while changed {
            changed = false
            for (open, close) in [("(", ")"), ("[", "]")] {
                guard text.hasSuffix(close), let start = text.range(of: open, options: .backwards),
                      start.lowerBound > text.startIndex else { continue }
                let tag = text[start.upperBound..<text.index(before: text.endIndex)]
                guard isEdition(tag) else { continue }
                text = text[..<start.lowerBound].trimmingCharacters(in: .whitespaces)
                changed = true
            }
            if let dash = text.range(of: " - ", options: .backwards), dash.lowerBound > text.startIndex,
               isEdition(text[dash.upperBound...]) {
                text = text[..<dash.lowerBound].trimmingCharacters(in: .whitespaces)
                changed = true
            }
        }
        return text.isEmpty ? value.trimmingCharacters(in: .whitespacesAndNewlines) : text
    }

    /// Players join several artists ("A, B", "A & B", "A feat. B"); LRCLIB
    /// often files the song under its lead artist alone.
    static func leadArtist(_ artist: String) -> String {
        var lead = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        for separator in [", ", " & ", " feat. ", " feat ", " ft. ", " featuring ", " with ", " x ", " X ", " / ", "; "] {
            if let range = lead.range(of: separator, options: .caseInsensitive), range.lowerBound > lead.startIndex {
                lead = String(lead[..<range.lowerBound])
            }
        }
        return lead.trimmingCharacters(in: .whitespaces)
    }

    private static func comparable(_ value: String) -> String {
        value.replacingOccurrences(of: "\u{2019}", with: "'")
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                     locale: Locale(identifier: "en_US_POSIX"))
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func parse(_ source: String, duration: Double) -> [NotchLyricLine] {
        guard source.utf8.count <= maximumBytes, duration.isFinite, duration > 0 else { return [] }
        var entries: [NotchLyricLine] = []
        var expandedBytes = 0
        var fileOffset = 0.0
        for rawLine in source.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}")))
            if line.lowercased().hasPrefix("[offset:"), line.hasSuffix("]"),
               let value = Double(line.dropFirst(8).dropLast()), value.isFinite, abs(value) <= 60_000 {
                fileOffset = value / 1000
                continue
            }
            var text = line[...]
            var times: [Double] = []
            while text.first == "[", let end = text.firstIndex(of: "]") {
                let value = text[text.index(after: text.startIndex)..<end]
                guard let time = timestamp(value) else { break }
                guard times.count < maximumLines else { return [] }
                times.append(time)
                text = text[text.index(after: end)...]
            }
            let words = text.trimmingCharacters(in: .whitespaces)
            // Repeated time tags expand one input string into many displayed
            // verses. Bound that expansion before storing or joining any copies.
            let bytesPerEntry = words.utf8.count + (words.isEmpty ? 0 : 1)
            // Empty timed lines end the preceding verse during an instrumental passage.
            for time in times {
                guard entries.count < maximumLines,
                      bytesPerEntry <= maximumBytes - expandedBytes else { return [] }
                expandedBytes += bytesPerEntry
                entries.append(NotchLyricLine(time: time, text: words))
            }
        }
        var adjusted: [(index: Int, line: NotchLyricLine)] = []
        for (index, line) in entries.enumerated() {
            let time = max(0, line.time - fileOffset)
            if time <= duration { adjusted.append((index, NotchLyricLine(time: time, text: line.text))) }
        }
        adjusted.sort { first, second in
            if first.line.time == second.line.time { return first.index < second.index }
            return first.line.time < second.line.time
        }
        var result: [NotchLyricLine] = []
        var groupTime: Double?
        var groupWords: [String] = []
        func finishGroup() {
            guard let groupTime else { return }
            result.append(NotchLyricLine(time: groupTime, text: groupWords.joined(separator: "\n")))
            groupWords.removeAll(keepingCapacity: true)
        }
        for (_, line) in adjusted {
            if line.time != groupTime { finishGroup(); groupTime = line.time }
            if !line.text.isEmpty { groupWords.append(line.text) }
        }
        finishGroup()
        return result.contains(where: { !$0.text.isEmpty }) ? result : []
    }

    private static func timestamp(_ value: Substring) -> Double? {
        let components = value.split(separator: ":", omittingEmptySubsequences: false)
        guard components.count == 2, !components[0].isEmpty,
              components[0].allSatisfy(\.isNumber), let minutes = Double(components[0]),
              let seconds = Double(components[1]), seconds.isFinite, (0..<60).contains(seconds),
              components[1].allSatisfy({ $0.isNumber || $0 == "." }),
              minutes <= 10_080 else { return nil }
        return minutes * 60 + seconds
    }
}
