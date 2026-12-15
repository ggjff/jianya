import SwiftUI

struct MeView: View {
    @ObservedObject private var store = Store.shared
    @ObservedObject private var player = Player.shared
    @AppStorage("appearance") private var appearance = "system"

    var body: some View {
        NavigationStack {
            List {
                Section("收藏专辑") {
                    if store.favorites.isEmpty {
                        Text("暂无收藏").foregroundStyle(.secondary)
                    }
                    ForEach(store.favorites) { album in
                        NavigationLink {
                            AlbumView(album: album)
                        } label: {
                            AlbumRow(album: album)
                        }
                    }
                    .onDelete { offsets in
                        for i in offsets { store.toggleFavorite(store.favorites[i]) }
                    }
                }
                Section {
                    if store.history.isEmpty {
                        Text("暂无记录").foregroundStyle(.secondary)
                    }
                    ForEach(Array(store.history.enumerated()), id: \.element.id) { i, item in
                        Button {
                            player.play(queue: store.history.map(\.track), startAt: i)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.track.title).font(.subheadline).lineLimit(1)
                                Text("\(item.track.albumTitle) · \(item.playedAt.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    if !store.history.isEmpty {
                        Button("清空历史", role: .destructive) { store.clearHistory() }
                    }
                } header: {
                    Text("播放历史")
                }
                Section("设置") {
                    Picker("外观", selection: $appearance) {
                        Text("跟随系统").tag("system")
                        Text("浅色").tag("light")
                        Text("深色").tag("dark")
                    }
                }
                Section("关于") {
                    LabeledContent("版本", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-")
                    Text("简雅是只听不发的喜马拉雅第三方客户端：无评论、无上传、无登录，收藏与历史只存本地。付费内容匿名无法播放，请在官方 App 收听。")
                        .font(.caption).foregroundStyle(.secondary)
                    Link("Telegram 频道「叶子🍃」", destination: URL(string: "https://t.me/shuyezit")!)
                    Link("GitHub 仓库", destination: URL(string: "https://github.com/ggjff/jianya")!)
                }
            }
            .navigationTitle("我的")
        }
    }
}
