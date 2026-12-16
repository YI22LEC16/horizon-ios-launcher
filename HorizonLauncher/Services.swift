import Foundation

/// 网络层：GitHub Releases（版本/更新日志）、Modrinth（内容搜索）、
/// mcsrvstat（服务器状态）。全部为公开只读 API，无需密钥。
enum ServiceError: LocalizedError {
    case badResponse(Int)
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .badResponse(let code):
            return "服务器返回了异常状态（HTTP \(code)），请稍后重试。"
        case .invalidURL:
            return "请求地址无效。"
        }
    }
}

enum HTTPClient {
    static func get<T: Decodable>(_ type: T.Type, url: URL,
                                  headers: [String: String] = [:]) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue(AppConfig.userAgent, forHTTPHeaderField: "User-Agent")
        for (field, value) in headers {
            request.setValue(value, forHTTPHeaderField: field)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw ServiceError.badResponse(http.statusCode)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

// MARK: - GitHub Releases

struct GitHubRelease: Identifiable, Decodable {
    struct Asset: Identifiable, Decodable {
        var id: Int
        var name: String
        var size: Int64
        var downloadCount: Int
        var browserDownloadURL: String

        enum CodingKeys: String, CodingKey {
            case id, name, size
            case downloadCount = "download_count"
            case browserDownloadURL = "browser_download_url"
        }
    }

    var id: Int
    var tagName: String
    var name: String?
    var body: String?
    var draft: Bool
    var prerelease: Bool
    var publishedAt: String?
    var htmlURL: String
    var assets: [Asset]

    enum CodingKeys: String, CodingKey {
        case id, name, body, draft, prerelease, assets
        case tagName = "tag_name"
        case publishedAt = "published_at"
        case htmlURL = "html_url"
    }

    /// 通道判定与桌面启动器一致：nightly 为每夜构建，launcher@ 为启动器自身，
    /// 其余为正式版本。
    var channel: String {
        let tag = tagName.lowercased()
        if tag.contains("nightly") { return "Nightly" }
        if tag.hasPrefix("launcher") { return "启动器" }
        return "正式版"
    }

    var publishedDate: Date? {
        guard let publishedAt else { return nil }
        return ISO8601DateFormatter().date(from: publishedAt)
    }

    var totalAssetBytes: Int64 {
        assets.reduce(0) { $0 + $1.size }
    }
}

enum GitHubService {
    static func fetchReleases() async throws -> [GitHubRelease] {
        guard let url = URL(string:
            "https://api.github.com/repos/\(AppConfig.repoSlug)/releases?per_page=30")
        else { throw ServiceError.invalidURL }
        let releases = try await HTTPClient.get(
            [GitHubRelease].self, url: url,
            headers: ["Accept": "application/vnd.github+json"])
        return releases.filter { !$0.draft }
    }
}

// MARK: - Modrinth

enum ModKind: String, CaseIterable, Identifiable {
    case mod, modpack, resourcepack, shader, datapack
    var id: String { rawValue }
    var label: String {
        switch self {
        case .mod: return "模组"
        case .modpack: return "整合包"
        case .resourcepack: return "资源包"
        case .shader: return "光影"
        case .datapack: return "数据包"
        }
    }
}

struct ModrinthHit: Identifiable, Decodable {
    var projectID: String
    var slug: String
    var title: String
    var description: String
    var author: String
    var downloads: Int
    var follows: Int
    var iconURL: String?
    var projectType: String
    var categories: [String]

    var id: String { projectID }

    enum CodingKeys: String, CodingKey {
        case slug, title, description, author, downloads, follows, categories
        case projectID = "project_id"
        case iconURL = "icon_url"
        case projectType = "project_type"
    }
}

private struct ModrinthSearchResponse: Decodable {
    var hits: [ModrinthHit]
    var totalHits: Int

    enum CodingKeys: String, CodingKey {
        case hits
        case totalHits = "total_hits"
    }
}

enum ModrinthService {
    static func search(query: String, kind: ModKind) async throws -> [ModrinthHit] {
        var components = URLComponents(string: "https://api.modrinth.com/v2/search")!
        // facets 形如 [["project_type:mod"]]，与桌面启动器的 Modrinth 搜索一致。
        let facets = "[[\"project_type:\(kind.rawValue)\"]]"
        components.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "facets", value: facets),
            URLQueryItem(name: "limit", value: "30"),
            URLQueryItem(name: "index", value: query.isEmpty ? "downloads" : "relevance")
        ]
        guard let url = components.url else { throw ServiceError.invalidURL }
        let response = try await HTTPClient.get(ModrinthSearchResponse.self, url: url)
        return response.hits
    }
}

// MARK: - 服务器状态（api.mcsrvstat.us）

struct ServerStatus: Decodable {
    struct Players: Decodable {
        var online: Int
        var max: Int
    }
    struct MOTD: Decodable {
        var clean: [String]?
    }

    var online: Bool
    var players: Players?
    var version: String?
    var motd: MOTD?
    var hostname: String?
}

enum ServerStatusService {
    static func fetch(address: String) async throws -> ServerStatus {
        let encoded = address.addingPercentEncoding(
            withAllowedCharacters: .urlPathAllowed) ?? address
        guard let url = URL(string: "https://api.mcsrvstat.us/3/\(encoded)")
        else { throw ServiceError.invalidURL }
        return try await HTTPClient.get(ServerStatus.self, url: url)
    }
}
