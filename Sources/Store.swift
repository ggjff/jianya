import Foundation
import Combine

@MainActor
final class Store: ObservableObject {
    static let shared = Store()
    @Published var history: [HistoryItem] = []
    @Published var favorites: [Album] = []

    private let historyKey = "jianya.history"
    private let favoritesKey = "jianya.favorites"

    init() {
        if let data = UserDefaults.standard.data(forKey: historyKey),
           let items = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            history = items
        }
        if let data = UserDefaults.standard.data(forKey: favoritesKey),
           let items = try? JSONDecoder().decode([Album].self, from: data) {
            favorites = items
        }
    }

    func record(track: Track, position: Double) {
        history.removeAll { $0.track.id == track.id }
        history.insert(HistoryItem(track: track, playedAt: Date(), position: position), at: 0)
        if history.count > 100 { history = Array(history.prefix(100)) }
        save(history, key: historyKey)
    }
    func clearHistory() {
        history = []
        UserDefaults.standard.removeObject(forKey: historyKey)
    }
    func isFavorite(_ album: Album) -> Bool { favorites.contains { $0.id == album.id } }
    func toggleFavorite(_ album: Album) {
        if isFavorite(album) { favorites.removeAll { $0.id == album.id } }
        else { favorites.insert(album, at: 0) }
        save(favorites, key: favoritesKey)
    }
    private func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
