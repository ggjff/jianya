import SwiftUI

struct MiniPlayerView: View {
    @ObservedObject private var player = Player.shared
    @Binding var showFull: Bool

    var body: some View {
        if let track = player.current {
            HStack(spacing: 10) {
                CoverImage(url: track.cover, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title).font(.subheadline).lineLimit(1)
                    Text(track.albumTitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if player.loading {
                    ProgressView()
                } else {
                    Button {
                        player.toggle()
                    } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3)
                    }
                    .buttonStyle(.borderless)
                    Button {
                        player.next()
                    } label: {
                        Image(systemName: "forward.fill")
                    }
                    .buttonStyle(.borderless)
                    .disabled(!player.hasNext)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .shadow(radius: 6, y: 2)
            .padding(.horizontal, 10)
            .padding(.bottom, 6)
            .contentShape(Rectangle())
            .onTapGesture { showFull = true }
        }
    }
}

struct PlayerView: View {
    @ObservedObject private var player = Player.shared
    @Environment(\.dismiss) private var dismiss
    @State private var scrubbing = false
    @State private var scrubValue: Double = 0

    private let rates: [Float] = [0.75, 1.0, 1.25, 1.5, 2.0]

    var body: some View {
        VStack(spacing: 24) {
            Capsule().fill(.secondary.opacity(0.4))
                .frame(width: 40, height: 5)
                .padding(.top, 10)
            if let track = player.current {
                CoverImage(url: track.cover, size: 260)
                    .padding(.top, 12)
                VStack(spacing: 6) {
                    Text(track.title).font(.headline).multilineTextAlignment(.center).lineLimit(3)
                    Text(track.albumTitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                }
                .padding(.horizontal)
                VStack(spacing: 4) {
                    Slider(value: Binding(
                        get: { scrubbing ? scrubValue : player.currentTime },
                        set: { scrubValue = $0 }
                    ), in: 0...max(player.duration, 1)) { editing in
                        scrubbing = editing
                        if !editing { player.seek(to: scrubValue) }
                    }
                    HStack {
                        Text(Fmt.time(scrubbing ? scrubValue : player.currentTime))
                        Spacer()
                        Text(Fmt.time(player.duration))
                    }
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 28)
                HStack(spacing: 44) {
                    Button { player.previous() } label: {
                        Image(systemName: "backward.fill").font(.title2)
                    }
                    Button { player.toggle() } label: {
                        if player.loading {
                            ProgressView().controlSize(.large)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.system(size: 64))
                        }
                    }
                    Button { player.next() } label: {
                        Image(systemName: "forward.fill").font(.title2)
                    }
                    .disabled(!player.hasNext)
                }
                HStack(spacing: 8) {
                    ForEach(rates, id: \.self) { r in
                        Button(r == 1.0 ? "1x" : String(format: "%gx", r)) {
                            player.setRate(r)
                        }
                        .font(.subheadline)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(player.rate == r ? Color.accentColor : Color.secondary.opacity(0.12))
                        .foregroundStyle(player.rate == r ? .white : .primary)
                        .clipShape(Capsule())
                    }
                }
                if let message = player.errorMessage {
                    Text(message).font(.caption).foregroundStyle(.orange)
                }
            } else {
                Spacer()
                Text("未在播放").foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}
