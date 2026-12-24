import Foundation

/// On-device recommendations. No account, network call, chat model, or tracking is used.
enum RecommendationEngine {
    static func recommend(from catalog: [GroupedStation], favorites: [GroupedStation],
                          recent: [GroupedStation], limit: Int = 40) -> [GroupedStation] {
        let seeds = favorites + Array(recent.prefix(20))
        let known = Set(seeds.map(\.id))
        let preferredCountries = Set(seeds.map { $0.primary.countryCode.lowercased() }.filter { !$0.isEmpty })
        let preferredTags = Set(seeds.flatMap { tags($0.primary.tags) })
        return catalog.filter { !known.contains($0.id) && !$0.isCustom }
            .sorted { lhs, rhs in
                score(lhs, countries: preferredCountries, tags: preferredTags)
                    > score(rhs, countries: preferredCountries, tags: preferredTags)
            }
            .prefix(limit).map { $0 }
    }

    private static func tags(_ raw: String) -> Set<String> {
        Set(raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty })
    }

    private static func score(_ station: GroupedStation, countries: Set<String>, tags preferred: Set<String>) -> Int {
        let itemTags = tags(station.primary.tags)
        let countryScore = countries.contains(station.primary.countryCode.lowercased()) ? 30 : 0
        let tagScore = itemTags.intersection(preferred).count * 12
        let qualityScore = min(station.primary.votes, 100) / 5
        return countryScore + tagScore + qualityScore
    }
}
