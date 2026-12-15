import SwiftUI

struct SearchView: View {
    @State private var keyword = ""
    @State private var kind = 0 // 0 专辑 1 声音
    @State private var albums: [Album] = []
    @State private var tracks: [Track] = []
    @State private var page = 1
    @State private var total = 0
    @State private var loading = false
    @State private var searched = false
    @ObservedObject private var player = Player.shared

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $kind) {
                Text("专辑").tag(0)
                Text("声音").tag(1)
            }
            .pickerStyle(.segmented)
            .padding()
            .onChange(of: kind) { _, _ in
                if searched { Task { await search(reset: true) } }
            }
            if loading && albums.isEmpty && tracks.isEmpty {
                ProgressView().padding(.top, 40)
                Spacer()
            } else if searched && albums.isEmpty && tracks.isEmpty {
                Text("没有结果").foregroundStyle(.secondary).padding(.top, 40)
                Spacer()
            } else {
                List {
                    if kind == 0 {
                        ForEach(albums) { album in
                            NavigationLink {
                                AlbumView(album: album)
                            } label: {
                                AlbumRow(album: album)
                            }
                            .onAppear {
                                if album.id == albums.last?.id { Task { await search(reset: false) } }
                            }
                        }
                    } else {
                        ForEach(Array(tracks.enumerated()), id: \.element.id) { i, track in
                            Button {
                                player.play(queue: tracks, startAt: i)
                            } label: {
                                TrackRow(track: track, isCurrent: player.current?.id == track.id)
                            }
                            .buttonStyle(.plain)
                            .onAppear {
                                if track.id == tracks.last?.id { Task { await search(reset: false) } }
                            }
                        }
                    }
                    if loading {
                        HStack { Spacer(); ProgressView(); Spacer() }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("搜索")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $keyword, prompt: "搜索专辑 / 声音")
        .onSubmit(of: .search) { Task { await search(reset: true) } }
    }

    private func search(reset: Bool) async {
        let kw = keyword.trimmingCharacters(in: .whitespaces)
        guard !kw.isEmpty, !loading else { return }
        if reset {
            page = 1
            albums = []
            tracks = []
        } else {
            guard (kind == 0 ? albums.count : tracks.count) < total else { return }
            page += 1
        }
        loading = true
        searched = true
        do {
            if kind == 0 {
                let result = try await APIClient.shared.searchAlbums(keyword: kw, page: page)
                total = result.total
                let known = Set(albums.map(\.id))
                albums += result.albums.filter { !known.contains($0.id) }
            } else {
                let result = try await APIClient.shared.searchTracks(keyword: kw, page: page)
                total = result.total
                let known = Set(tracks.map(\.id))
                tracks += result.tracks.filter { !known.contains($0.id) }
            }
        } catch {
            if reset { total = 0 }
        }
        loading = false
    }
}
