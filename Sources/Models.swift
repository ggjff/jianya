import Foundation

struct Album: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var cover: String
    var anchor: String
    var intro: String
    var isPaid: Bool
    var playCount: Int64
    var trackCount: Int
}

struct Track: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var duration: Int
    var albumId: String
    var albumTitle: String
    var cover: String
    var playURL: String?
    var isPaid: Bool
    var isFree: Bool
    var isAuthorized: Bool

    var locked: Bool { isPaid && !isFree && !isAuthorized && (playURL ?? "").isEmpty }
}

struct Category: Identifiable, Hashable {
    var id: Int
    var title: String
}

struct HistoryItem: Identifiable, Codable {
    var id: String { track.id }
    var track: Track
    var playedAt: Date
    var position: Double
}

enum Fmt {
    static func count(_ n: Int64) -> String {
        if n >= 100_000_000 { return String(format: "%.1f亿", Double(n) / 100_000_000) }
        if n >= 10_000 { return String(format: "%.1f万", Double(n) / 10_000) }
        return "\(n)"
    }
    static func duration(_ s: Int) -> String {
        if s >= 3600 { return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) }
        return String(format: "%d:%02d", s / 60, s % 60)
    }
    static func time(_ t: Double) -> String {
        guard t.isFinite, t >= 0 else { return "0:00" }
        return duration(Int(t))
    }
}
