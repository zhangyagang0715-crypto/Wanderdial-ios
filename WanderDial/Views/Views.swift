import SwiftUI
import UniformTypeIdentifiers

enum Theme {
    // Deep teal + sunset orange, matching the web player.
    static let teal = Color(red: 0.05, green: 0.23, blue: 0.22)
    static let deep = Color(red: 0.03, green: 0.14, blue: 0.14)
    static let orange = Color(red: 0.98, green: 0.51, blue: 0.30)
    static let cream = Color(red: 0.96, green: 0.93, blue: 0.86)
    static let brass = Color(red: 0.85, green: 0.68, blue: 0.42)
    static let walnut = Color(red: 0.04, green: 0.17, blue: 0.17)
}

struct ContentView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @State private var showAdd = false
    @State private var showSettings = false
    @State private var showPlayer = false

    var body: some View {
        TabView {
            DiscoverView()
                .tabItem { Label(library.chinese ? "发现电台" : "Discover", systemImage: "safari") }
            RecommendationView()
                .tabItem { Label(library.chinese ? "为你推荐" : "For You", systemImage: "sparkles") }
            StationListTab(
                title: library.chinese ? "我的收藏" : "Favorites",
                stations: library.favorites,
                emptyText: library.chinese ? "收藏的电台会显示在这里，点电台旁的爱心就能收藏。" : "Favorite stations will appear here."
            )
            .tabItem { Label(library.chinese ? "我的收藏" : "Favorites", systemImage: "heart") }
            StationListTab(
                title: library.chinese ? "最近收听" : "Recent",
                stations: library.recent,
                emptyText: library.chinese ? "收听过的电台会显示在这里。" : "Stations you listen to will appear here."
            )
            .tabItem { Label(library.chinese ? "最近收听" : "Recent", systemImage: "clock.arrow.circlepath") }
            CustomStationsView(showAdd: $showAdd)
                .tabItem { Label(library.chinese ? "自建电台" : "My Stations", systemImage: "radio") }
        }
        .tint(Theme.orange)
        .preferredColorScheme(.dark)
        .safeAreaInset(edge: .bottom) {
            if player.current != nil {
                MiniPlayer { showPlayer = true }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 88)
            }
        }
        .sheet(isPresented: $showAdd) { AddStationView() }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showPlayer) { PlayerSheet() }
        .alert(library.chinese ? "暂时无法收听" : "Can't play right now", isPresented: $player.showFailure) {
            Button(library.chinese ? "重新连接" : "Reconnect") { player.reconnect() }
            Button(library.chinese ? "关闭" : "Close", role: .cancel) {}
        } message: {
            Text(player.current.map {
                library.chinese
                    ? "\($0.name)\n该电台的播放源暂时不可用，或不支持播放。"
                    : "\($0.name)\nThis station's streams are unavailable right now."
            } ?? "")
        }
        .onAppear {
            player.onPlayed = { [weak library] station in library?.recordPlayed(station) }
        }
    }
}

// MARK: Discover

struct DiscoverView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @State private var stations: [GroupedStation] = []
    @State private var countries: [Country] = []
    @State private var searchText = ""
    @State private var country = ""
    @State private var category: RadioCategory = .all
    @State private var loading = false
    @State private var errorText: String?
    @State private var offset = 0
    @State private var searchTask: Task<Void, Never>?
    @State private var showAdd = false
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                if let current = player.current {
                    HeroPlayerCard(station: current)
                }
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField(library.chinese ? "搜索电台" : "Search stations", text: $searchText)
                        .autocorrectionDisabled()
                    if !stations.isEmpty {
                        Text("\(stations.count) \(library.chinese ? "个电台" : "stations")")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

                HStack(spacing: 8) {
                    Menu {
                        Button(library.chinese ? "全球" : "Worldwide") { country = "" }
                        ForEach(countries) { item in
                            Button("\(item.name) (\(item.stationCount))") { country = item.name }
                        }
                    } label: {
                        Label(country.isEmpty ? (library.chinese ? "全球" : "Worldwide") : country,
                              systemImage: "globe")
                            .font(.subheadline)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(Theme.teal.opacity(0.12), in: Capsule())
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(RadioCategory.allCases) { item in
                                Button(item.title(chinese: library.chinese)) { category = item }
                                    .font(.subheadline)
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .background(category == item ? Theme.orange : Color(.secondarySystemBackground),
                                                in: Capsule())
                                    .foregroundStyle(category == item ? .white : .primary)
                            }
                        }
                    }
                }

                if loading && stations.isEmpty {
                    Spacer()
                    ProgressView(library.chinese ? "正在加载电台目录…" : "Loading stations…")
                    Spacer()
                } else if stations.isEmpty {
                    Spacer()
                    ContentUnavailableView(
                        library.chinese ? "没有找到电台" : "No stations found",
                        systemImage: "radio",
                        description: Text(errorText ?? (library.chinese ? "换个关键词或筛选条件试试。" : "Try another keyword or filter."))
                    )
                    Spacer()
                } else {
                    List {
                        ForEach(stations) { station in
                            StationRow(station: station) {
                                player.play(station, queue: stations)
                            }
                            .onAppear {
                                if station.id == stations.last?.id { loadMore() }
                            }
                        }
                        if loading {
                            HStack { Spacer(); ProgressView(); Spacer() }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .navigationTitle("Jachinradio")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Image(systemName: "plus") }
                    Button { showSettings = true } label: { Image(systemName: "slider.horizontal.3") }
                }
            }
            .sheet(isPresented: $showAdd) { AddStationView() }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .task {
                if countries.isEmpty {
                    countries = (try? await RadioBrowserService.shared.countries()) ?? []
                }
                if stations.isEmpty { await reload() }
                if library.autoUpdateSources,
                   library.cacheUpdatedAt.map({ Date().timeIntervalSince($0) > 86400 }) ?? true,
                   let fresh = try? await RadioBrowserService.shared.search(
                       name: "", country: "", tag: "", limit: 500, offset: 0) {
                    library.updateDirectoryCache(fresh)
                }
            }
            .onChange(of: searchText) { _, _ in scheduleReload() }
            .onChange(of: country) { _, _ in scheduleReload() }
            .onChange(of: category) { _, _ in scheduleReload() }
            .refreshable { await reload() }
        }
    }

    private func scheduleReload() {
        searchTask?.cancel()
        searchTask = Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            await reload()
        }
    }

    private func reload() async {
        loading = true
        offset = 0
        do {
            stations = try await RadioBrowserService.shared.search(
                name: searchText.trimmingCharacters(in: .whitespaces),
                country: country,
                tag: category.tag ?? "",
                limit: 100,
                offset: 0
            )
            library.updateDirectoryCache(stations)
            errorText = nil
        } catch {
            errorText = error.localizedDescription
            stations = library.cachedDirectory
        }
        loading = false
    }

    private func loadMore() {
        guard !loading else { return }
        loading = true
        offset += 100
        Task {
            let more = (try? await RadioBrowserService.shared.search(
                name: searchText.trimmingCharacters(in: .whitespaces),
                country: country,
                tag: category.tag ?? "",
                limit: 100,
                offset: offset
            )) ?? []
            let known = Set(stations.map(\.id))
            stations += more.filter { !known.contains($0.id) }
            loading = false
        }
    }
}

// MARK: Local recommendations

struct RecommendationView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerManager

    private var recommendations: [GroupedStation] {
        RecommendationEngine.recommend(from: library.cachedDirectory,
                                       favorites: library.favorites, recent: library.recent)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(library.chinese ? "今晚，听点世界" : "A little world, on air")
                                .font(.title2.bold()).foregroundStyle(Theme.cream)
                            Text(library.chinese ? "根据你的收藏与收听习惯，在本机为你挑选。" : "Picked on this device from your favorites and listening history.")
                                .font(.caption).foregroundStyle(Theme.cream.opacity(0.78))
                        }
                        Spacer()
                        Image(systemName: "radio.fill").font(.system(size: 38)).foregroundStyle(Theme.brass)
                    }
                    HStack(spacing: 4) {
                        ForEach(0..<17, id: \.self) { index in
                            Capsule().fill(Theme.brass.opacity(index.isMultiple(of: 4) ? 1 : 0.45))
                                .frame(width: 2, height: index.isMultiple(of: 4) ? 16 : 8)
                        }
                        Spacer()
                        Text("FM  ·  WORLDWIDE").font(.system(size: 9, weight: .bold, design: .monospaced)).tracking(1.2).foregroundStyle(Theme.brass)
                    }
                }
                .padding(18)
                .background(LinearGradient(colors: [Theme.teal, Theme.walnut], startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 8)

                if recommendations.isEmpty {
                    ContentUnavailableView(
                        library.chinese ? "正在认识你的电台口味" : "Getting to know your radio taste",
                        systemImage: "sparkles",
                        description: Text(library.cachedDirectory.isEmpty
                            ? (library.chinese ? "先联网打开「发现电台」加载目录，再收藏或收听几台电台。目录缓存后可离线查看。" : "Open Discover while online to cache the directory, then favorite or listen to a few stations.")
                            : (library.chinese ? "多收藏或收听几台电台，推荐会逐渐贴近你的喜好。" : "Favorite or listen to a few stations to shape your recommendations."))
                    )
                } else {
                    List {
                        Section {
                            ForEach(recommendations) { station in
                                StationRow(station: station) { player.play(station, queue: recommendations) }
                            }
                        } header: {
                            Text(library.chinese ? "为你挑选 · 本机智能推荐" : "Picked for you · On-device")
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(library.chinese ? "为你推荐" : "For You")
            .toolbar {
            }
        }
    }
}

// MARK: Station rows and lists

struct StationRow: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerManager
    let station: GroupedStation
    var onRemove: (() -> Void)?
    let action: () -> Void
    @State private var showSources = false

    var body: some View {
        HStack(spacing: 12) {
            StationArtwork(station: station.primary, size: 48)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(station.name).font(.body).lineLimit(1)
                    if player.current?.id == station.id && player.isPlaying {
                        Image(systemName: "waveform").foregroundStyle(Theme.orange)
                    }
                }
                Text(station.isCustom ? (library.chinese ? "自建电台" : "My station") : station.subtitle)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Button {
                library.toggleFavorite(station)
            } label: {
                Image(systemName: library.isFavorite(station) ? "heart.fill" : "heart")
                    .foregroundStyle(library.isFavorite(station) ? Theme.orange : .secondary)
            }
            .buttonStyle(.plain)
            Menu {
                Button(library.chinese ? "选择播放源（共 \(station.lines.count) 条线路）" : "Choose stream (\(station.lines.count))") {
                    showSources = true
                }
                if let onRemove {
                    Button(library.chinese ? "移除自建电台" : "Remove station", role: .destructive) { onRemove() }
                }
            } label: {
                Image(systemName: "ellipsis").foregroundStyle(.secondary).padding(.leading, 4)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { action() }
        .sheet(isPresented: $showSources) {
            SourcePicker(station: station)
        }
    }
}

struct StationArtwork: View {
    let station: Station
    var size: CGFloat = 48

    var body: some View {
        Group {
            if let url = URL(string: station.favicon), !station.favicon.isEmpty {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    placeholder
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22))
    }

    private var placeholder: some View {
        ZStack {
            Theme.teal
            Text(station.initials)
                .font(.system(size: size * 0.32, weight: .bold))
                .foregroundStyle(.white)
        }
    }
}

struct StationListTab: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerManager
    let title: String
    let stations: [GroupedStation]
    let emptyText: String

    var body: some View {
        NavigationStack {
            Group {
                if stations.isEmpty {
                    ContentUnavailableView(title, systemImage: "radio", description: Text(emptyText))
                } else {
                    List {
                        ForEach(stations) { station in
                            StationRow(station: station) {
                                player.play(station, queue: stations)
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(title)
        }
    }
}

struct CustomStationsView: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @Binding var showAdd: Bool

    var body: some View {
        NavigationStack {
            Group {
                if library.custom.isEmpty {
                    VStack(spacing: 16) {
                        ContentUnavailableView(
                            library.chinese ? "自建电台" : "My Stations",
                            systemImage: "radio",
                            description: Text(library.chinese ? "添加你自己的直播地址，或导入 M3U 播放列表。" : "Add your own stream URL or import an M3U playlist.")
                        )
                        Button(library.chinese ? "添加电台" : "Add station") { showAdd = true }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.orange)
                    }
                } else {
                    List {
                        ForEach(library.custom) { station in
                            StationRow(station: station, onRemove: { library.removeCustom(station) }) {
                                player.play(station, queue: library.custom)
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(library.chinese ? "自建电台" : "My Stations")
        }
    }
}

// MARK: Player UI

struct HeroPlayerCard: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerManager
    let station: GroupedStation

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Circle().fill(Theme.orange).frame(width: 8, height: 8)
                Text("\(player.statusText) · \(player.lineIndex + 1)/\(station.lines.count)")
                    .font(.caption).foregroundStyle(Theme.cream.opacity(0.85))
                Spacer()
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .foregroundStyle(Theme.orange)
            }
            Text(station.name).font(.title.bold()).foregroundStyle(Theme.cream).lineLimit(1)
            Text(station.subtitle).font(.subheadline).foregroundStyle(Theme.cream.opacity(0.8)).lineLimit(1)
            HStack(spacing: 22) {
                Button { player.previous() } label: { Image(systemName: "backward.fill") }
                Button { player.toggle() } label: {
                    ZStack {
                        Circle().fill(Theme.orange).frame(width: 56, height: 56)
                        if player.isBuffering {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: player.isPlaying ? "stop.fill" : "play.fill")
                                .font(.title2).foregroundStyle(.white)
                        }
                    }
                }
                Button { player.next() } label: { Image(systemName: "forward.fill") }
                Button { library.toggleFavorite(station) } label: {
                    Image(systemName: library.isFavorite(station) ? "heart.fill" : "heart")
                        .foregroundStyle(library.isFavorite(station) ? Theme.orange : Theme.cream)
                }
                Spacer()
            }
            .font(.title3)
            .foregroundStyle(Theme.cream)
        }
        .padding(16)
        .background(LinearGradient(colors: [Theme.teal, Theme.deep], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 20))
    }
}

struct MiniPlayer: View {
    @EnvironmentObject var player: PlayerManager
    let expand: () -> Void

    var body: some View {
        if let current = player.current {
            HStack(spacing: 12) {
                StationArtwork(station: current.primary, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(current.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(player.statusText).font(.caption).foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
                Button { player.previous() } label: {
                    Image(systemName: "backward.fill").foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                Button { player.toggle() } label: {
                    if player.isBuffering {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: player.isPlaying ? "stop.fill" : "play.fill")
                            .font(.title3).foregroundStyle(.white)
                    }
                }
                Button { player.next() } label: {
                    Image(systemName: "forward.fill").foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .padding(12)
            .background(Theme.teal, in: RoundedRectangle(cornerRadius: 18))
            .contentShape(Rectangle())
            .onTapGesture { expand() }
        }
    }
}

struct PlayerSheet: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @State private var showSources = false
    @State private var showSleep = false

    var body: some View {
        VStack(spacing: 22) {
            if let current = player.current {
                HStack(spacing: 6) {
                    Circle().fill(Theme.orange).frame(width: 8, height: 8)
                    Text(player.statusText).font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                }
                StationArtwork(station: current.primary, size: 150)
                VStack(spacing: 6) {
                    Text(current.name).font(.title2.bold()).multilineTextAlignment(.center)
                    Text(current.subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                HStack(spacing: 26) {
                    Button { player.previous() } label: { Image(systemName: "backward.fill").font(.title2) }
                    Button { player.toggle() } label: {
                        ZStack {
                            Circle().fill(Theme.orange).frame(width: 72, height: 72)
                            if player.isBuffering {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: player.isPlaying ? "stop.fill" : "play.fill")
                                    .font(.title).foregroundStyle(.white)
                            }
                        }
                    }
                    Button { player.next() } label: { Image(systemName: "forward.fill").font(.title2) }
                }
                HStack(spacing: 30) {
                    Button {
                        library.toggleFavorite(current)
                    } label: {
                        Image(systemName: library.isFavorite(current) ? "heart.fill" : "heart")
                            .foregroundStyle(library.isFavorite(current) ? Theme.orange : .primary)
                    }
                    Button { showSources = true } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "arrow.left.arrow.right")
                            Text("\(player.lineIndex + 1)/\(current.lines.count)").font(.caption2)
                        }
                    }
                    Button {
                        Task {
                            if let random = try? await RadioBrowserService.shared.randomStation() {
                                player.play(random, queue: [random])
                            }
                        }
                    } label: {
                        Image(systemName: "shuffle")
                    }
                    ShareLink(item: "\(current.name) · \(current.subtitle)\n\(current.lines[player.lineIndex].streamURL)") {
                        Image(systemName: "square.and.arrow.up")
                    }
                    Button { showSleep = true } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "moon.fill")
                                .foregroundStyle(player.sleepMinutes == nil ? .primary : Theme.orange)
                            if let text = player.sleepRemainingText {
                                Text(text).font(.caption2).foregroundStyle(Theme.orange)
                            }
                        }
                    }
                }
                .font(.title3)
            } else {
                Text(library.chinese ? "准备收听" : "Ready to listen")
            }
            Spacer()
        }
        .padding(24)
        .presentationDetents([.medium, .large])
        .sheet(isPresented: $showSources) {
            if let current = player.current { SourcePicker(station: current) }
        }
        .confirmationDialog(library.chinese ? "睡眠定时" : "Sleep timer", isPresented: $showSleep) {
            ForEach([15, 30, 45, 60, 120], id: \.self) { minutes in
                Button(minutes < 60 ? "\(minutes) \(library.chinese ? "分钟" : "min")" : "\(minutes / 60) \(library.chinese ? "小时" : "hr")") {
                    player.setSleepTimer(minutes: minutes)
                }
            }
            Button(library.chinese ? "关闭定时" : "Turn off", role: .destructive) {
                player.setSleepTimer(minutes: nil)
            }
            Button(library.chinese ? "取消" : "Cancel", role: .cancel) {}
        } message: {
            Text(library.chinese ? "到点后自动停止播放" : "Playback stops when the timer ends")
        }
    }
}

struct SourcePicker: View {
    @EnvironmentObject var library: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @Environment(\.dismiss) var dismiss
    let station: GroupedStation

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(station.lines.enumerated()), id: \.offset) { index, line in
                    Button {
                        if player.current?.id == station.id {
                            player.switchLine(to: index)
                        } else {
                            player.play(station, queue: [station], line: index)
                        }
                        dismiss()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(library.chinese ? "线路" : "Stream") \(index + 1)")
                                Text([line.codec.uppercased(), line.bitrate > 0 ? "\(line.bitrate) kbps" : ""]
                                    .filter { !$0.isEmpty }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if player.current?.id == station.id && player.lineIndex == index {
                                Image(systemName: "checkmark").foregroundStyle(Theme.orange)
                            }
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }
            .navigationTitle(library.chinese ? "选择播放源" : "Choose stream")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium])
    }
}

// MARK: Add station and settings

struct AddStationView: View {
    @EnvironmentObject var library: LibraryStore
    @Environment(\.dismiss) var dismiss
    @State private var name = ""
    @State private var url = ""
    @State private var showImporter = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(library.chinese ? "电台名称，例如：我的爵士电台" : "Station name", text: $name)
                    TextField("https://…/stream.mp3", text: $url)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Button(library.chinese ? "添加电台" : "Add station") { add() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty
                                  || !(url.lowercased().hasPrefix("http://") || url.lowercased().hasPrefix("https://")))
                }
                Section {
                    Button(library.chinese ? "导入 M3U / M3U8 播放列表" : "Import M3U / M3U8 playlist") {
                        showImporter = true
                    }
                    Text(library.chinese ? "支持 .m3u / .m3u8 文件，导入的电台只保存在这台设备上。" : "Imported stations stay on this device.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let message {
                    Section { Text(message).font(.subheadline) }
                }
            }
            .navigationTitle(library.chinese ? "添加电台" : "Add station")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(library.chinese ? "关闭" : "Close") { dismiss() }
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [UTType(filenameExtension: "m3u") ?? .data,
                                      UTType(filenameExtension: "m3u8") ?? .data,
                                      .plainText, .data]
            ) { result in
                importFile(result)
            }
        }
    }

    private func add() {
        library.addCustom([.custom(
            name: name.trimmingCharacters(in: .whitespaces),
            url: url.trimmingCharacters(in: .whitespaces)
        )])
        dismiss()
    }

    private func importFile(_ result: Result<URL, Error>) {
        guard case .success(let fileURL) = result else { return }
        let accessed = fileURL.startAccessingSecurityScopedResource()
        defer { if accessed { fileURL.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: fileURL), data.count <= 1_000_000,
              let text = String(data: data, encoding: .utf8)
        else {
            message = library.chinese ? "文件读取失败，或超过 1 MB。" : "Could not read the file, or it is over 1 MB."
            return
        }
        let stations = M3UParser.parse(text)
        if stations.isEmpty {
            message = library.chinese ? "文件里没有找到电台地址。" : "No station URLs found in the file."
        } else {
            library.addCustom(stations)
            message = library.chinese ? "已导入 \(stations.count) 个电台。" : "Imported \(stations.count) stations."
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var library: LibraryStore
    @Environment(\.dismiss) var dismiss
    @State private var updating = false
    @State private var updateMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section(library.chinese ? "界面语言" : "Language") {
                    Picker(library.chinese ? "语言" : "Language", selection: $library.chinese) {
                        Text("简体中文").tag(true)
                        Text("English").tag(false)
                    }
                    .pickerStyle(.segmented)
                }
                Section(library.chinese ? "播放源更新" : "Station sources") {
                    LabeledContent(library.chinese ? "本地目录" : "Local directory",
                                   value: "\(library.cachedDirectory.count) \(library.chinese ? "个电台" : "stations")")
                    if let updated = library.cacheUpdatedAt {
                        LabeledContent(library.chinese ? "上次更新" : "Last updated",
                                       value: updated.formatted(date: .abbreviated, time: .shortened))
                    }
                    Toggle(library.chinese ? "每天自动检查一次" : "Check daily automatically",
                           isOn: $library.autoUpdateSources)
                    Button {
                        updating = true
                        updateMessage = nil
                        Task {
                            do {
                                let stations = try await RadioBrowserService.shared.search(
                                    name: "", country: "", tag: "", limit: 500, offset: 0)
                                library.updateDirectoryCache(stations)
                                updateMessage = library.chinese
                                    ? "已是最新，目录已更新（\(stations.count) 个电台）。"
                                    : "Up to date (\(stations.count) stations)."
                            } catch {
                                updateMessage = library.chinese
                                    ? "更新失败，继续使用本地目录。"
                                    : "Update failed; using local directory."
                            }
                            updating = false
                        }
                    } label: {
                        if updating {
                            HStack { ProgressView(); Text(library.chinese ? "正在更新…" : "Updating…") }
                        } else {
                            Text(library.chinese ? "立即更新" : "Update now")
                        }
                    }
                    .disabled(updating)
                    if let updateMessage {
                        Text(updateMessage).font(.caption).foregroundStyle(.secondary)
                    }
                    Text(library.chinese
                         ? "播放源来自 Radio Browser 公开目录，更新后离线也能浏览已缓存电台，收听直播需要联网。"
                         : "Sources come from the public Radio Browser directory. Cached stations stay browsable offline; live listening needs internet.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section(library.chinese ? "关于" : "About") {
                    LabeledContent(library.chinese ? "版本" : "Version", value: "2.0.0 (development)")
                    Text(library.chinese
                         ? "电台目录来自 Radio Browser 公开社区数据，播放源归各电台所有，仅供个人收听。收藏、最近收听与自建电台只保存在这台设备上。"
                         : "Station data comes from the public Radio Browser community directory. Streams belong to their stations, for personal listening only. Favorites, recent and custom stations stay on this device.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(library.chinese ? "设置与更新" : "Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(library.chinese ? "关闭" : "Close") { dismiss() }
                }
            }
        }
    }
}
