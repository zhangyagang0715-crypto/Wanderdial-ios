import Foundation

/// Client for the public Radio Browser directory (https://www.radio-browser.info).
/// No API key or registration is required. Several mirror servers are tried in turn.
actor RadioBrowserService {
    static let shared = RadioBrowserService()

    private let servers = [
        "https://de1.api.radio-browser.info",
        "https://de2.api.radio-browser.info",
        "https://fi1.api.radio-browser.info",
        "https://all.api.radio-browser.info"
    ]

    private struct RawStation: Decodable {
        var stationuuid: String?
        var name: String?
        var url: String?
        var url_resolved: String?
        var homepage: String?
        var favicon: String?
        var tags: String?
        var country: String?
        var countrycode: String?
        var state: String?
        var language: String?
        var codec: String?
        var bitrate: Int?
        var votes: Int?
        var clickcount: Int?

        var station: Station? {
            let stream = (url_resolved?.isEmpty == false) ? url_resolved! : (url ?? "")
            guard !stream.isEmpty, let name, !name.isEmpty else { return nil }
            return Station(
                id: stationuuid ?? UUID().uuidString,
                name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                streamURL: stream,
                homepage: homepage ?? "",
                favicon: favicon ?? "",
                tags: tags ?? "",
                country: country ?? "",
                countryCode: countrycode ?? "",
                state: state ?? "",
                language: language ?? "",
                codec: codec ?? "",
                bitrate: bitrate ?? 0,
                votes: votes ?? 0,
                clickCount: clickcount ?? 0,
                isCustom: false
            )
        }
    }

    private struct RawCountry: Decodable {
        var name: String
        var iso_3166_1: String?
        var stationcount: Int?
    }

    enum ServiceError: LocalizedError {
        case allServersFailed
        var errorDescription: String? { "电台目录暂时无法连接，请稍后再试。" }
    }

    private func fetch<T: Decodable>(_ path: String, query: [URLQueryItem]) async throws -> T {
        var lastError: Error?
        for server in servers {
            var components = URLComponents(string: server + path)
            components?.queryItems = query
            guard let url = components?.url else { continue }
            var request = URLRequest(url: url)
            request.setValue("WanderDial-iOS/2.0", forHTTPHeaderField: "User-Agent")
            request.timeoutInterval = 20
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                    throw ServiceError.allServersFailed
                }
                return try JSONDecoder().decode(T.self, from: data)
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError ?? ServiceError.allServersFailed
    }

    func search(
        name: String = "",
        country: String = "",
        state: String = "",
        tag: String = "",
        limit: Int = 100,
        offset: Int = 0
    ) async throws -> [GroupedStation] {
        var query: [URLQueryItem] = [
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "offset", value: String(offset)),
            URLQueryItem(name: "hidebroken", value: "true"),
            URLQueryItem(name: "order", value: "votes"),
            URLQueryItem(name: "reverse", value: "true")
        ]
        if !name.isEmpty { query.append(URLQueryItem(name: "name", value: name)) }
        if !country.isEmpty { query.append(URLQueryItem(name: "country", value: country)) }
        if !state.isEmpty { query.append(URLQueryItem(name: "state", value: state)) }
        if !tag.isEmpty { query.append(URLQueryItem(name: "tag", value: tag)) }
        let raw: [RawStation] = try await fetch("/json/stations/search", query: query)
        return GroupedStation.group(raw.compactMap(\.station))
    }

    func topStations(limit: Int = 100, offset: Int = 0) async throws -> [GroupedStation] {
        try await search(limit: limit, offset: offset)
    }

    func randomStation() async throws -> GroupedStation? {
        let query = [
            URLQueryItem(name: "limit", value: "50"),
            URLQueryItem(name: "hidebroken", value: "true"),
            URLQueryItem(name: "order", value: "random")
        ]
        let raw: [RawStation] = try await fetch("/json/stations/search", query: query)
        return GroupedStation.group(raw.compactMap(\.station)).randomElement()
    }

    func countries() async throws -> [Country] {
        let query = [
            URLQueryItem(name: "order", value: "name"),
            URLQueryItem(name: "hidebroken", value: "true")
        ]
        let raw: [RawCountry] = try await fetch("/json/countries", query: query)
        return raw
            .filter { ($0.stationcount ?? 0) > 0 }
            .map { Country(name: $0.name, code: $0.iso_3166_1 ?? "", stationCount: $0.stationcount ?? 0) }
    }
}
