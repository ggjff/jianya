import Foundation
import AVFoundation
import MediaPlayer
import Combine
import UIKit

@MainActor
final class Player: ObservableObject {
    static let shared = Player()

    @Published var queue: [Track] = []
    @Published var index: Int = -1
    @Published var isPlaying = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var rate: Float = 1.0
    @Published var errorMessage: String?
    @Published var loading = false

    var current: Track? { queue.indices.contains(index) ? queue[index] : nil }
    var hasNext: Bool { index + 1 < queue.count }
    var hasPrevious: Bool { index > 0 }

    private let avPlayer = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        avPlayer.automaticallyWaitsToMinimizeStalling = true
        timeObserver = avPlayer.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            Task { @MainActor in
                guard let self else { return }
                self.currentTime = time.seconds.isFinite ? time.seconds : 0
                if let d = self.avPlayer.currentItem?.duration.seconds, d.isFinite, d > 0 {
                    self.duration = d
                }
                self.updateNowPlaying()
            }
        }
        setupRemoteCommands()
    }

    func play(queue: [Track], startAt: Int) {
        self.queue = queue
        playAt(startAt)
    }

    func playAt(_ i: Int) {
        guard queue.indices.contains(i) else { return }
        index = i
        let track = queue[i]
        loading = true
        errorMessage = nil
        Task {
            do {
                let urlString = try await APIClient.shared.freshPlayURL(trackId: track.id)
                guard let url = URL(string: urlString) else { throw APIError.badResponse }
                guard self.index == i else { return }
                self.start(url: url, track: track)
            } catch {
                guard self.index == i else { return }
                self.loading = false
                self.isPlaying = false
                self.errorMessage = (error as? LocalizedError)?.errorDescription ?? "播放失败"
            }
        }
    }

    private func start(url: URL, track: Track) {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        let item = AVPlayerItem(url: url)
        avPlayer.replaceCurrentItem(with: item)
        avPlayer.rate = rate
        isPlaying = true
        loading = false
        currentTime = 0
        duration = Double(track.duration)
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.next(auto: true) }
        }
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            if item.status == .failed {
                Task { @MainActor in
                    self?.isPlaying = false
                    self?.errorMessage = "音频加载失败"
                }
            }
        }
        Store.shared.record(track: track, position: 0)
        updateNowPlaying(forceArtwork: true)
    }

    func toggle() {
        guard current != nil else { return }
        if isPlaying {
            avPlayer.pause()
            isPlaying = false
            if let track = current { Store.shared.record(track: track, position: currentTime) }
        } else {
            avPlayer.rate = rate
            isPlaying = true
        }
        updateNowPlaying()
    }

    func next(auto: Bool = false) {
        if hasNext { playAt(index + 1) }
        else { isPlaying = false }
    }
    func previous() {
        if currentTime > 5 { seek(to: 0); return }
        if hasPrevious { playAt(index - 1) }
    }
    func seek(to seconds: Double) {
        avPlayer.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        currentTime = seconds
        updateNowPlaying()
    }
    func setRate(_ r: Float) {
        rate = r
        if isPlaying { avPlayer.rate = r }
        updateNowPlaying()
    }

    private func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPlaying == false { self?.toggle() } }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in if self?.isPlaying == true { self?.toggle() } }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggle() }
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
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            if let e = event as? MPChangePlaybackPositionCommandEvent {
                Task { @MainActor in self?.seek(to: e.positionTime) }
            }
            return .success
        }
    }

    private var artworkTrackId: String?
    private func updateNowPlaying(forceArtwork: Bool = false) {
        guard let track = current else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.albumTitle,
            MPMediaItemPropertyPlaybackDuration: duration > 0 ? duration : Double(track.duration),
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(rate) : 0,
        ]
        if let existing = MPNowPlayingInfoCenter.default().nowPlayingInfo,
           let art = existing[MPMediaItemPropertyArtwork] {
            info[MPMediaItemPropertyArtwork] = art
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        if forceArtwork || artworkTrackId != track.id {
            artworkTrackId = track.id
            let cover = track.cover
            Task.detached {
                guard let url = URL(string: cover),
                      let (data, _) = try? await URLSession.shared.data(from: url),
                      let image = UIImage(data: data) else { return }
                let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
                await MainActor.run {
                    var current = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
                    current[MPMediaItemPropertyArtwork] = artwork
                    MPNowPlayingInfoCenter.default().nowPlayingInfo = current
                }
            }
        }
    }
}
