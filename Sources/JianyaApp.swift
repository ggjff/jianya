import SwiftUI

@main
struct JianyaApp: App {
    @AppStorage("appearance") private var appearance = "system"
    @State private var showPlayer = false
    @ObservedObject private var player = Player.shared

    var body: some Scene {
        WindowGroup {
            TabView {
                HomeView()
                    .tabItem { Label("发现", systemImage: "headphones") }
                MeView()
                    .tabItem { Label("我的", systemImage: "person") }
            }
            .overlay(alignment: .bottom) {
                MiniPlayerView(showFull: $showPlayer)
                    .padding(.bottom, 52)
            }
            .sheet(isPresented: $showPlayer) {
                PlayerView()
                    .presentationDetents([.large])
            }
            .alert("播放提示", isPresented: Binding(
                get: { player.errorMessage != nil && !showPlayer },
                set: { if !$0 { player.errorMessage = nil } }
            )) {
                Button("好", role: .cancel) { player.errorMessage = nil }
            } message: {
                Text(player.errorMessage ?? "")
            }
            .preferredColorScheme(appearance == "light" ? .light : appearance == "dark" ? .dark : nil)
        }
    }
}
