import SwiftUI

struct CoverImage: View {
    let url: String
    var size: CGFloat = 56
    var body: some View {
        AsyncImage(url: URL(string: url)) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                Color.secondary.opacity(0.15)
                    .overlay { Image(systemName: "headphones").foregroundStyle(.secondary) }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct AlbumRow: View {
    let album: Album
    var body: some View {
        HStack(spacing: 12) {
            CoverImage(url: album.cover)
            VStack(alignment: .leading, spacing: 4) {
                Text(album.title).font(.subheadline).lineLimit(2)
                HStack(spacing: 8) {
                    if !album.anchor.isEmpty {
                        Text(album.anchor).lineLimit(1)
                    }
                    if album.playCount > 0 {
                        Label(Fmt.count(album.playCount), systemImage: "play.fill")
                    }
                    if album.trackCount > 0 {
                        Text("\(album.trackCount)集")
                    }
                    if album.isPaid {
                        Text("付费").foregroundStyle(.orange)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .contentShape(Rectangle())
    }
}

struct TrackRow: View {
    let track: Track
    var isCurrent: Bool = false
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: track.locked ? "lock.fill" : (isCurrent ? "speaker.wave.2.fill" : "play.circle"))
                .foregroundStyle(isCurrent ? Color.accentColor : .secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.subheadline)
                    .lineLimit(2)
                    .foregroundStyle(isCurrent ? Color.accentColor : .primary)
                HStack(spacing: 8) {
                    Text(Fmt.duration(track.duration))
                    if track.isPaid && track.isFree { Text("试听").foregroundStyle(.orange) }
                    else if track.locked { Text("付费").foregroundStyle(.orange) }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .contentShape(Rectangle())
    }
}

struct LoadStateView: View {
    var message: String
    var retry: () -> Void
    var body: some View {
        VStack(spacing: 12) {
            Text(message).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("重试", action: retry)
        }
        .padding()
    }
}
