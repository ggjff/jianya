import SwiftUI

struct AlbumView: View {
    @State var album: Album
    @State private var tracks: [Track] = []
    @State private var page = 1
    @State private var total = 0
    @State private var ascending = true
    @State private var loading = false
    @State private var error: String?
    @ObservedObject private var player = Player.shared
    @ObservedObject private var store = Store.shared

    var body: some View {
        List {
            Section {
                header
            }
            Section {
                ForEach(Array(tracks.enumerated()), id: \.element.id) { i, track in
                    Button {
                        player.play(queue: tracks, startAt: i)
                    } label: {
                        TrackRow(track: track, isCurrent: player.current?.id == track.id)
                    }
                    .buttonStyle(.plain)
                    .onAppear {
                        if track.id == tracks.last?.id { Task { await loadMore() } }
                    }
                }
                if loading {
                    HStack { Spacer(); ProgressView(); Spacer() }
                }
                if let error {
                    LoadStateView(message: error) { Task { await reload() } }
                }
            } header: {
                HStack {
                    Text(total > 0 ? "共 \(total) 集" : "曲目")
                    Spacer()
                    Button(ascending ? "正序" : "倒序") {
                        ascending.toggle()
                        Task { await reload() }
                    }
                    .font(.caption)
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(album.title)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 14) {
                CoverImage(url: album.cover, size: 96)
                VStack(alignment: .leading, spacing: 6) {
                    Text(album.title).font(.headline).lineLimit(3)
                    if !album.anchor.isEmpty {
                        Text(album.anchor).font(.subheadline).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        if album.playCount > 0 {
                            Label(Fmt.count(album.playCount), systemImage: "play.fill")
                        }
                        if album.isPaid { Text("付费专辑").foregroundStyle(.orange) }
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            if !album.intro.isEmpty {
                Text(album.intro)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(6)
            }
            HStack(spacing: 12) {
                Button {
                    if let first = tracks.firstIndex(where: { !$0.locked }) {
                        player.play(queue: tracks, startAt: first)
                    }
                } label: {
                    Label("播放全部", systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(tracks.isEmpty)
                Button {
                    store.toggleFavorite(album)
                } label: {
                    Label(store.isFavorite(album) ? "已收藏" : "收藏",
                          systemImage: store.isFavorite(album) ? "star.fill" : "star")
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.vertical, 4)
    }

    private func load() async {
        if album.intro.isEmpty || album.anchor.isEmpty {
            if let info = try? await APIClient.shared.albumInfo(id: album.id) {
                album = info
            }
        }
        await reload()
    }
    private func reload() async {
        page = 1
        loading = true
        error = nil
        do {
            let result = try await APIClient.shared.albumTracks(album: album, page: 1, ascending: ascending)
            tracks = result.tracks
            total = result.total
        } catch {
            self.error = "曲目加载失败"
        }
        loading = false
    }
    private func loadMore() async {
        guard !loading, tracks.count < total else { return }
        loading = true
        let next = page + 1
        if let result = try? await APIClient.shared.albumTracks(album: album, page: next, ascending: ascending),
           !result.tracks.isEmpty {
            let known = Set(tracks.map(\.id))
            tracks += result.tracks.filter { !known.contains($0.id) }
            page = next
        }
        loading = false
    }
}
