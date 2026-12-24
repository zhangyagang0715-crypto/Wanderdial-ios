import Foundation

struct Station: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var streamURL: String
    var homepage: String
    var favicon: String
    var tags: String
    var country: String
    var countryCode: String
    var state: String
    var language: String
    var codec: String
    var bitrate: Int
    var votes: Int
    var clickCount: Int
    var isCustom: Bool

    var groupKey: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            + "|" + countryCode.uppercased()
    }

    var subtitle: String {
        var parts: [String] = []
        if !country.isEmpty { parts.append(country) }
        if !state.isEmpty, state != country { parts.append(state) }
        let firstTag = tags.split(separator: ",").first.map(String.init) ?? ""
        if !firstTag.isEmpty { parts.append(firstTag) }
        if !codec.isEmpty { parts.append(codec.uppercased()) }
        return parts.joined(separator: " · ")
    }

    var initials: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "♪" }
        let hasCJK = trimmed.unicodeScalars.contains { $0.value >= 0x4E00 && $0.value <= 0x9FFF }
        if hasCJK { return String(trimmed.prefix(2)) }
        let words = trimmed.split(separator: " ").prefix(2)
        return words.map { String($0.prefix(1)).uppercased() }.joined()
    }

    static func custom(name: String, url: String) -> Station {
        Station(
            id: "custom-" + UUID().uuidString,
            name: name,
            streamURL: url,
            homepage: "",
            favicon: "",
            tags: "",
            country: "",
            countryCode: "",
            state: "",
            language: "",
            codec: url.lowercased().contains(".m3u8") ? "HLS" : "",
            bitrate: 0,
            votes: 0,
            clickCount: 0,
            isCustom: true
        )
    }
}

/// One station with every stream line found for it, like the web player.
struct GroupedStation: Identifiable, Hashable, Codable {
    var lines: [Station]

    var id: String { primary.groupKey }
    var primary: Station { lines[0] }
    var name: String { primary.name }
    var subtitle: String { primary.subtitle }
    var isCustom: Bool { primary.isCustom }

    static func group(_ stations: [Station]) -> [GroupedStation] {
        var order: [String] = []
        var buckets: [String: [Station]] = [:]
        for station in stations where !station.streamURL.isEmpty {
            let key = station.groupKey
            if buckets[key] == nil {
                order.append(key)
                buckets[key] = []
            }
            if !(buckets[key]?.contains(where: { $0.streamURL == station.streamURL }) ?? false) {
                buckets[key]?.append(station)
            }
        }
        return order.compactMap { key in
            guard let lines = buckets[key], !lines.isEmpty else { return nil }
            return GroupedStation(lines: lines)
        }
    }
}

struct Country: Identifiable, Codable, Hashable {
    var name: String
    var code: String
    var stationCount: Int
    var id: String { code.isEmpty ? name : code }
}

enum RadioCategory: String, CaseIterable, Identifiable {
    case all, music, news, traffic, talk, jazz, classical, sports, general

    var id: String { rawValue }

    var tag: String? {
        switch self {
        case .all: return nil
        case .music: return "music"
        case .news: return "news"
        case .traffic: return "traffic"
        case .talk: return "talk"
        case .jazz: return "jazz"
        case .classical: return "classical"
        case .sports: return "sports"
        case .general: return "general"
        }
    }

    func title(chinese: Bool) -> String {
        switch self {
        case .all: return chinese ? "全部" : "All"
        case .music: return chinese ? "音乐" : "Music"
        case .news: return chinese ? "新闻" : "News"
        case .traffic: return chinese ? "交通" : "Traffic"
        case .talk: return chinese ? "谈话" : "Talk"
        case .jazz: return chinese ? "爵士" : "Jazz"
        case .classical: return chinese ? "古典" : "Classical"
        case .sports: return chinese ? "体育" : "Sports"
        case .general: return chinese ? "综合" : "General"
        }
    }
}

enum M3UParser {
    /// Parses M3U/M3U8 playlist text into custom stations.
    static func parse(_ text: String, limit: Int = 1000) -> [Station] {
        var stations: [Station] = []
        var pendingName: String?
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if line.uppercased().hasPrefix("#EXTINF") {
                if let comma = line.firstIndex(of: ",") {
                    pendingName = String(line[line.index(after: comma)...])
                        .trimmingCharacters(in: .whitespaces)
                }
                continue
            }
            if line.hasPrefix("#") { continue }
            guard line.lowercased().hasPrefix("http://") || line.lowercased().hasPrefix("https://") else {
                continue
            }
            let name = (pendingName?.isEmpty == false) ? pendingName! : (URL(string: line)?.host ?? "电台")
            stations.append(.custom(name: name, url: line))
            pendingName = nil
            if stations.count >= limit { break }
        }
        return stations
    }
}
