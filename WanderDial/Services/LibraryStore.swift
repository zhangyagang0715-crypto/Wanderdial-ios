import Foundation

/// Local-only storage for favorites, recent stations, custom stations and settings.
/// Mirrors the web player: nothing leaves the device.
@MainActor
final class LibraryStore: ObservableObject {
    @Published var favorites: [GroupedStation] = [] { didSet { save(favorites, key: "favorites") } }
    @Published var recent: [GroupedStation] = [] { didSet { save(recent, key: "recent") } }
    @Published var custom: [GroupedStation] = [] { didSet { save(custom, key: "custom") } }
    /// Last successful directory snapshot, available when the device is offline.
    @Published private(set) var cachedDirectory: [GroupedStation] = [] { didSet { save(cachedDirectory, key: "cachedDirectory") } }
    @Published private(set) var cacheUpdatedAt: Date?
    @Published var autoUpdateSources: Bool = true {
        didSet { UserDefaults.standard.set(autoUpdateSources, forKey: "autoUpdateSources") }
    }
    @Published var chinese: Bool = true {
        didSet { UserDefaults.standard.set(chinese, forKey: "chinese") }
    }

    private var loading = true

    init() {
        if let saved = UserDefaults.standard.object(forKey: "chinese") as? Bool {
            chinese = saved
        } else {
            chinese = Locale.current.language.languageCode?.identifier.hasPrefix("zh") ?? false
        }
        if let savedAuto = UserDefaults.standard.object(forKey: "autoUpdateSources") as? Bool {
            autoUpdateSources = savedAuto
        }
        favorites = load(key: "favorites")
        recent = load(key: "recent")
        custom = load(key: "custom")
        cachedDirectory = load(key: "cachedDirectory")
        cacheUpdatedAt = UserDefaults.standard.object(forKey: "cacheUpdatedAt") as? Date
        loading = false
    }

    private func save(_ value: [GroupedStation], key: String) {
        guard !loading else { return }
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load(key: String) -> [GroupedStation] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let value = try? JSONDecoder().decode([GroupedStation].self, from: data)
        else { return [] }
        return value
    }

    func updateDirectoryCache(_ stations: [GroupedStation]) {
        guard !stations.isEmpty else { return }
        cachedDirectory = Array(stations.prefix(1500))
        cacheUpdatedAt = Date()
        UserDefaults.standard.set(cacheUpdatedAt, forKey: "cacheUpdatedAt")
    }

    func isFavorite(_ station: GroupedStation) -> Bool {
        favorites.contains { $0.id == station.id }
    }

    func toggleFavorite(_ station: GroupedStation) {
        if isFavorite(station) {
            favorites.removeAll { $0.id == station.id }
        } else {
            favorites.insert(station, at: 0)
        }
    }

    /// Only stations that actually started playing are recorded, like the web player.
    func recordPlayed(_ station: GroupedStation) {
        recent.removeAll { $0.id == station.id }
        recent.insert(station, at: 0)
        if recent.count > 100 { recent = Array(recent.prefix(100)) }
    }

    func addCustom(_ stations: [Station]) {
        let grouped = GroupedStation.group(stations)
        for station in grouped where !custom.contains(where: { $0.id == station.id }) {
            custom.insert(station, at: 0)
        }
    }

    func removeCustom(_ station: GroupedStation) {
        custom.removeAll { $0.id == station.id }
        favorites.removeAll { $0.id == station.id }
    }
}
