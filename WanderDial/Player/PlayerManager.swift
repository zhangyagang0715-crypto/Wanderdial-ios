import AVFoundation
import Combine
import Foundation
import MediaPlayer

/// Live radio player. There is no pause for a live stream: play starts the
/// stream, stop tears it down, matching the web player.
@MainActor
final class PlayerManager: ObservableObject {
    @Published var current: GroupedStation?
    @Published var lineIndex: Int = 0
    @Published var isPlaying = false
    @Published var isBuffering = false
    @Published var statusText = "准备收听"
    @Published var showFailure = false
    @Published var sleepMinutes: Int?
    @Published var sleepRemainingText: String?

    /// Stations the previous/next buttons walk through.
    var queue: [GroupedStation] = []
    var onPlayed: ((GroupedStation) -> Void)?

    private var player: AVPlayer?
    private var cancellables: Set<AnyCancellable> = []
    private var bufferingTask: Task<Void, Never>?
    private var sleepTask: Task<Void, Never>?
    private var recordedCurrentPlay = false

    init() {
        configureAudioSession()
        configureRemoteCommands()
    }

    private func configureAudioSession() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func play(_ station: GroupedStation, queue: [GroupedStation]? = nil, line: Int = 0) {
        if let queue, !queue.isEmpty { self.queue = queue }
        current = station
        lineIndex = min(max(line, 0), station.lines.count - 1)
        recordedCurrentPlay = false
        startCurrentLine()
    }

    func toggle() {
        if isPlaying || isBuffering {
            stop()
        } else if let current {
            play(current, line: lineIndex)
        }
    }

    func stop() {
        bufferingTask?.cancel()
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        isPlaying = false
        isBuffering = false
        statusText = "准备收听"
        updateNowPlaying()
    }

    func next() { step(by: 1) }
    func previous() { step(by: -1) }

    private func step(by delta: Int) {
        guard let current, !queue.isEmpty,
              let index = queue.firstIndex(where: { $0.id == current.id })
        else { return }
        let nextIndex = (index + delta + queue.count) % queue.count
        play(queue[nextIndex])
    }

    func switchLine(to index: Int) {
        guard let current, current.lines.indices.contains(index) else { return }
        lineIndex = index
        recordedCurrentPlay = false
        startCurrentLine()
    }

    func reconnect() {
        guard current != nil else { return }
        showFailure = false
        recordedCurrentPlay = false
        startCurrentLine()
    }

    private func startCurrentLine() {
        guard let current, current.lines.indices.contains(lineIndex) else { return }
        let line = current.lines[lineIndex]
        guard let url = URL(string: line.streamURL) else {
            advanceLineOrFail()
            return
        }
        bufferingTask?.cancel()
        cancellables.removeAll()
        isBuffering = true
        isPlaying = false
        statusText = current.lines.count > 1
            ? "正在连接…（线路 \(lineIndex + 1)/\(current.lines.count)）"
            : "正在连接…"

        let item = AVPlayerItem(url: url)
        if player == nil {
            player = AVPlayer(playerItem: item)
        } else {
            player?.replaceCurrentItem(with: item)
        }
        player?.automaticallyWaitsToMinimizeStalling = true

        item.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                if status == .failed { self.advanceLineOrFail() }
            }
            .store(in: &cancellables)

        player?.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                guard let self else { return }
                switch status {
                case .playing:
                    self.isPlaying = true
                    self.isBuffering = false
                    self.statusText = "正在直播"
                    self.bufferingTask?.cancel()
                    if !self.recordedCurrentPlay, let station = self.current {
                        self.recordedCurrentPlay = true
                        self.onPlayed?(station)
                    }
                    self.updateNowPlaying()
                case .waitingToPlayAtSpecifiedRate:
                    self.isBuffering = true
                case .paused:
                    if self.isPlaying {
                        self.isPlaying = false
                        self.isBuffering = false
                    }
                @unknown default:
                    break
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime, object: item)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.advanceLineOrFail() }
            .store(in: &cancellables)

        player?.play()
        updateNowPlaying()

        // A line that produces no audio within 8 seconds counts as failed.
        bufferingTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 8_000_000_000)
            guard !Task.isCancelled, let self, self.isBuffering, !self.isPlaying else { return }
            self.advanceLineOrFail()
        }
    }

    private func advanceLineOrFail() {
        guard let current else { return }
        if lineIndex + 1 < current.lines.count {
            lineIndex += 1
            statusText = "线路连接失败，正在尝试其他播放源（\(lineIndex + 1)/\(current.lines.count)）"
            startCurrentLine()
        } else {
            bufferingTask?.cancel()
            player?.pause()
            isPlaying = false
            isBuffering = false
            statusText = "暂时无法收听"
            showFailure = true
            updateNowPlaying()
        }
    }

    // MARK: Sleep timer

    func setSleepTimer(minutes: Int?) {
        sleepTask?.cancel()
        sleepMinutes = minutes
        sleepRemainingText = minutes.map { "\($0)分" }
        guard let minutes else { return }
        sleepTask = Task { [weak self] in
            var remaining = minutes * 60
            while remaining > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                remaining -= 1
                self?.sleepRemainingText = "\(max(remaining / 60, 0))分"
            }
            self?.stop()
            self?.sleepMinutes = nil
            self?.sleepRemainingText = nil
        }
    }

    // MARK: Lock screen / Control Center

    private func updateNowPlaying() {
        var info: [String: Any] = [:]
        if let current {
            info[MPMediaItemPropertyTitle] = current.name
            info[MPMediaItemPropertyArtist] = current.subtitle
            info[MPNowPlayingInfoPropertyIsLiveStream] = true
            info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? 1.0 : 0.0
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info.isEmpty ? nil : info
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                if let station = self?.current, self?.isPlaying == false {
                    self?.play(station, line: self?.lineIndex ?? 0)
                }
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.stop() }
            return .success
        }
        center.stopCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.stop() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
    }
}
