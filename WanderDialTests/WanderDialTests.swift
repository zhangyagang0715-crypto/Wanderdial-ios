import XCTest
@testable import WanderDial

final class WanderDialTests: XCTestCase {
    func testGroupingMergesLinesForSameStation() {
        let a = Station.custom(name: "Jazz24", url: "https://example.com/a.mp3")
        var b = Station.custom(name: "Jazz24", url: "https://example.com/b.aac")
        b.id = "other"
        let grouped = GroupedStation.group([a, b])
        XCTAssertEqual(grouped.count, 1)
        XCTAssertEqual(grouped.first?.lines.count, 2)
    }

    func testGroupingDeduplicatesSameURL() {
        let a = Station.custom(name: "FIP", url: "https://example.com/fip.mp3")
        var b = Station.custom(name: "FIP", url: "https://example.com/fip.mp3")
        b.id = "dup"
        XCTAssertEqual(GroupedStation.group([a, b]).first?.lines.count, 1)
    }

    func testM3UParserReadsNamesAndURLs() {
        let text = """
        #EXTM3U
        #EXTINF:-1,我的爵士电台
        https://example.com/jazz.mp3
        #EXTINF:-1,BBC World Service
        https://example.com/bbc.m3u8
        # a comment
        not-a-url
        """
        let stations = M3UParser.parse(text)
        XCTAssertEqual(stations.count, 2)
        XCTAssertEqual(stations.first?.name, "我的爵士电台")
        XCTAssertEqual(stations.last?.codec, "HLS")
    }

    func testM3UParserRespectsLimit() {
        let text = (1...10).map { "#EXTINF:-1,Station \($0)\nhttps://example.com/\($0).mp3" }
            .joined(separator: "\n")
        XCTAssertEqual(M3UParser.parse(text, limit: 3).count, 3)
    }

    func testInitialsForChineseAndEnglishNames() {
        XCTAssertEqual(Station.custom(name: "北京交通广播", url: "https://e.com/a").initials, "北京")
        XCTAssertEqual(Station.custom(name: "BBC World Service", url: "https://e.com/a").initials, "BW")
    }

    func testLocalRecommendationsPreferMatchingTagsAndCountry() {
        var seed = Station.custom(name: "Tokyo Jazz", url: "https://example.com/seed.mp3")
        seed.countryCode = "JP"
        seed.tags = "jazz, instrumental"
        let favorite = GroupedStation.group([seed])[0]

        var match = Station.custom(name: "Osaka Jazz", url: "https://example.com/match.mp3")
        match.countryCode = "JP"
        match.tags = "jazz"
        var unrelated = Station.custom(name: "News World", url: "https://example.com/news.mp3")
        unrelated.countryCode = "GB"
        unrelated.tags = "news"
        let catalog = GroupedStation.group([unrelated, match])

        let result = RecommendationEngine.recommend(from: catalog, favorites: [favorite], recent: [])
        XCTAssertEqual(result.first?.name, "Osaka Jazz")
        XCTAssertFalse(result.contains(where: { $0.id == favorite.id }))
    }

    func testCategoriesHaveTagsExceptAll() {
        XCTAssertNil(RadioCategory.all.tag)
        XCTAssertEqual(RadioCategory.jazz.tag, "jazz")
        XCTAssertEqual(RadioCategory.allCases.count, 9)
    }
}
