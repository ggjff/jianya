import Foundation

enum APIError: LocalizedError {
    case badResponse
    case http(Int)
    case paidLocked
    var errorDescription: String? {
        switch self {
        case .badResponse: return "数据解析失败"
        case .http(let code): return "请求失败（\(code)）"
        case .paidLocked: return "付费内容，匿名无法播放，请在官方 App 收听"
        }
    }
}

/// 只读网络层：限速、去重、退避重试、域名白名单。匿名访问，不带任何账号凭据。
actor APIClient {
    static let shared = APIClient()
    private var lastRequest = Date.distantPast
    private var inFlight: [String: Task<[String: Any], Error>] = [:]
    private let allowedHosts: Set<String> = ["www.ximalaya.com", "mobile.ximalaya.com"]

    private func throttle() async {
        let wait = 0.25 - Date().timeIntervalSince(lastRequest)
        if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
        lastRequest = Date()
    }

    func get(_ urlString: String) async throws -> [String: Any] {
        if let task = inFlight[urlString] { return try await task.value }
        let task = Task<[String: Any], Error> { try await self.perform(urlString) }
        inFlight[urlString] = task
        defer { inFlight[urlString] = nil }
        return try await task.value
    }

    private func perform(_ urlString: String) async throws -> [String: Any] {
        guard let url = URL(string: urlString), let host = url.host,
              allowedHosts.contains(host), url.scheme == "https" else {
            throw APIError.badResponse
        }
        var lastError: Error = APIError.badResponse
        for attempt in 0...2 {
            if attempt > 0 {
                try? await Task.sleep(nanoseconds: UInt64(attempt) * 1_000_000_000)
            }
            await throttle()
            var req = URLRequest(url: url)
            req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15",
                         forHTTPHeaderField: "User-Agent")
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.timeoutInterval = 20
            do {
                let (data, response) = try await URLSession.shared.data(for: req)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                if code == 429 || code >= 500 { lastError = APIError.http(code); continue }
                guard code == 200,
                      let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    throw APIError.http(code)
                }
                return obj
            } catch let e as APIError {
                throw e
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    // MARK: - 字段容错

    static func str(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let n = v as? NSNumber { return n.stringValue }
        return ""
    }
    static func int(_ v: Any?) -> Int64 {
        if let n = v as? NSNumber { return n.int64Value }
        if let s = v as? String { return Int64(s) ?? 0 }
        return 0
    }
    static func bool(_ v: Any?) -> Bool {
        if let b = v as? Bool { return b }
        if let n = v as? NSNumber { return n.boolValue }
        if let s = v as? String { return s == "true" || s == "1" }
        return false
    }
    static func cover(_ raw: String) -> String {
        var s = raw
        if s.hasPrefix("//") { s = "https:" + s }
        else if s.hasPrefix("http://") { s = "https://" + s.dropFirst(7) }
        else if !s.hasPrefix("http") && !s.isEmpty { s = "https://imagev2.xmcdn.com/" + s }
        if let bang = s.firstIndex(of: "!") { s = String(s[..<bang]) }
        return s
    }
    static func dict(_ v: Any?) -> [String: Any] { v as? [String: Any] ?? [:] }
    static func list(_ v: Any?) -> [[String: Any]] { v as? [[String: Any]] ?? [] }

    static func album(fromCategoryRow r: [String: Any]) -> Album {
        Album(id: str(r["albumId"]), title: str(r["albumTitle"]),
              cover: cover(str(r["albumCoverPath"])), anchor: str(r["albumUserNickName"]),
              intro: "", isPaid: bool(r["isPaid"]),
              playCount: int(r["albumPlayCount"]), trackCount: Int(int(r["albumTrackCount"])))
    }
    static func album(fromSearchDoc r: [String: Any]) -> Album {
        Album(id: str(r["id"]), title: str(r["title"]),
              cover: cover(str(r["cover_path"])), anchor: "",
              intro: str(r["intro"]), isPaid: bool(r["is_paid"]),
              playCount: int(r["play"]), trackCount: 0)
    }
    static func track(fromAlbumRow r: [String: Any], album: Album) -> Track {
        let url = str(r["playUrl64"])
        return Track(id: str(r["trackId"]), title: str(r["title"]),
                     duration: Int(int(r["duration"])),
                     albumId: str(r["albumId"]).isEmpty ? album.id : str(r["albumId"]),
                     albumTitle: album.title, cover: album.cover,
                     playURL: url.isEmpty ? nil : url,
                     isPaid: bool(r["isPaid"]), isFree: bool(r["isFree"]),
                     isAuthorized: bool(r["isAuthorized"]))
    }
    static func track(fromSearchDoc r: [String: Any]) -> Track {
        let url = str(r["play_path_64"])
        return Track(id: str(r["id"]), title: str(r["title"]),
                     duration: Int(int(r["duration"])),
                     albumId: str(r["album_id"]), albumTitle: str(r["album_title"]),
                     cover: cover(str(r["cover_path"])),
                     playURL: url.isEmpty ? nil : url,
                     isPaid: bool(r["is_paid"]), isFree: bool(r["is_free"]),
                     isAuthorized: bool(r["is_authorized"]))
    }

    // MARK: - 接口

    func categories() async throws -> [Category] {
        let root = try await get("https://www.ximalaya.com/revision/category/v2/allCategory")
        let rows = Self.list(Self.dict(root["data"])["categories"])
        return rows.filter { Self.int($0["parentId"]) == 0 && Self.bool($0["isDisplay"]) }
            .map { Category(id: Int(Self.int($0["id"])), title: Self.str($0["title"])) }
            .filter { !$0.title.isEmpty }
    }

    func categoryAlbums(categoryId: Int, page: Int) async throws -> [Album] {
        let root = try await get("https://www.ximalaya.com/revision/category/v2/albums?categoryId=\(categoryId)&pageNum=\(page)&pageSize=30&sort=0")
        return Self.list(Self.dict(root["data"])["albums"]).map(Self.album(fromCategoryRow:))
    }

    func searchAlbums(keyword: String, page: Int) async throws -> (albums: [Album], total: Int) {
        let (docs, total) = try await search(keyword: keyword, core: "album", page: page)
        return (docs.map(Self.album(fromSearchDoc:)), total)
    }
    func searchTracks(keyword: String, page: Int) async throws -> (tracks: [Track], total: Int) {
        let (docs, total) = try await search(keyword: keyword, core: "track", page: page)
        return (docs.map(Self.track(fromSearchDoc:)), total)
    }
    private func search(keyword: String, core: String, page: Int) async throws -> ([[String: Any]], Int) {
        let kw = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        let root = try await get("https://www.ximalaya.com/revision/search?kw=\(kw)&core=\(core)&page=\(page)&rows=20&device=iPhone&condition=relation&spellchecker=true")
        let response = Self.dict(Self.dict(Self.dict(root["data"])["result"])["response"])
        return (Self.list(response["docs"]), Int(Self.int(response["numFound"])))
    }

    func albumInfo(id: String) async throws -> Album {
        let root = try await get("https://mobile.ximalaya.com/mobile/v1/album/info?albumId=\(id)&device=android")
        return Album(id: Self.str(root["albumId"]).isEmpty ? id : Self.str(root["albumId"]),
                     title: Self.str(root["title"]),
                     cover: Self.cover(Self.str(root["coverLarge"])),
                     anchor: Self.str(root["nickname"]),
                     intro: Self.str(root["intro"]),
                     isPaid: Self.bool(root["isPaid"]),
                     playCount: Self.int(root["playTimes"]),
                     trackCount: Int(Self.int(root["tracks"])))
    }

    func albumTracks(album: Album, page: Int, ascending: Bool) async throws -> (tracks: [Track], total: Int) {
        let asc = ascending ? "true" : "false"
        let root = try await get("https://mobile.ximalaya.com/mobile/v1/album/track/v2?albumId=\(album.id)&pageId=\(page)&pageSize=30&isAsc=\(asc)&device=android")
        let data = Self.dict(root["data"])
        let tracks = Self.list(data["list"]).map { Self.track(fromAlbumRow: $0, album: album) }
        return (tracks, Int(Self.int(data["totalCount"])))
    }

    /// 播放前刷新地址（列表里的签名地址会过期）。
    func freshPlayURL(trackId: String) async throws -> String {
        let root = try await get("https://mobile.ximalaya.com/mobile/track/\(trackId)?device=android")
        let url = Self.str(root["playUrl64"])
        if url.isEmpty { throw APIError.paidLocked }
        return url
    }
}
