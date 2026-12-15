import SwiftUI

struct HomeView: View {
    @State private var categories: [Category] = []
    @State private var selected: Category?
    @State private var albums: [Album] = []
    @State private var page = 1
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !categories.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(categories) { cat in
                                Button(cat.title) { select(cat) }
                                    .font(.subheadline)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(selected?.id == cat.id ? Color.accentColor : Color.secondary.opacity(0.12))
                                    .foregroundStyle(selected?.id == cat.id ? .white : .primary)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 8)
                    }
                }
                content
            }
            .navigationTitle("简雅")
            .toolbar {
                NavigationLink {
                    SearchView()
                } label: {
                    Image(systemName: "magnifyingglass")
                }
            }
            .task { await loadCategories() }
        }
    }

    @ViewBuilder private var content: some View {
        if let error, albums.isEmpty {
            LoadStateView(message: error) { Task { await reload() } }
            Spacer()
        } else if albums.isEmpty && loading {
            ProgressView().padding(.top, 40)
            Spacer()
        } else {
            List {
                ForEach(albums) { album in
                    NavigationLink {
                        AlbumView(album: album)
                    } label: {
                        AlbumRow(album: album)
                    }
                    .onAppear {
                        if album.id == albums.last?.id { Task { await loadMore() } }
                    }
                }
                if loading {
                    HStack { Spacer(); ProgressView(); Spacer() }
                }
            }
            .listStyle(.plain)
            .refreshable { await reload() }
        }
    }

    private func loadCategories() async {
        guard categories.isEmpty else { return }
        do {
            categories = try await APIClient.shared.categories()
            if let first = categories.first { select(first) }
        } catch {
            self.error = "分类加载失败"
        }
    }
    private func select(_ cat: Category) {
        selected = cat
        albums = []
        page = 1
        Task { await reload() }
    }
    private func reload() async {
        guard let selected else { return }
        page = 1
        loading = true
        error = nil
        do {
            albums = try await APIClient.shared.categoryAlbums(categoryId: selected.id, page: 1)
        } catch {
            self.error = "加载失败，下拉重试"
        }
        loading = false
    }
    private func loadMore() async {
        guard let selected, !loading else { return }
        loading = true
        let next = page + 1
        if let more = try? await APIClient.shared.categoryAlbums(categoryId: selected.id, page: next),
           !more.isEmpty {
            let known = Set(albums.map(\.id))
            albums += more.filter { !known.contains($0.id) }
            page = next
        }
        loading = false
    }
}
