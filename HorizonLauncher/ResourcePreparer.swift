import CryptoKit
import Foundation

/// LEC启动器自己的资源准备：从 Mojang 官方地址下载玩家自己的游戏文件，
/// 逐个校验 SHA-1，再交给我们自己的 Rust 组装器（lec_prepare_assemble）。
///
/// 定位：根据 horizon-rust/horizon 开发移植的 iOS 启动器；除必要移植外
/// 从零自写，只借鉴思路。启动器不分发任何 Mojang 文件；下载只发生在
/// 用户设备上。上游要求下载前验证正版所有权——正版登录还没接，
/// 界面会如实说明并要求用户确认已拥有 Java 版。
@MainActor
final class ResourcePreparer: ObservableObject {

    enum Phase: Equatable {
        case idle
        case downloading
        case assembling
        case partial(missing: Int)
        case complete
        case failed(String)
        case cancelled
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var fraction: Double = 0
    @Published private(set) var stage = ""
    @Published private(set) var detail = ""

    private var task: Task<Void, Never>?

    // 上游 research-lock.json 固定的 26.3 文件指纹（校验用）。
    private enum Pin {
        static let version = "26.3"
        static let manifestSHA1 = "11f1aefe473eefba0af62e3286c33b692807b2eb"
        static let clientSHA1 = "e877b6a07acd633fb3bb475002175cec036e7b87"
        static let serverSHA1 = "33680f5f2ac32864d6d7cf5e56a705fdb3e05f4c"
    }

    private var gameFiles: URL {
        EngineBridge.documents.appendingPathComponent("game-files", isDirectory: true)
    }

    var isRunning: Bool {
        phase == .downloading || phase == .assembling
    }

    func start() {
        guard !isRunning else { return }
        phase = .downloading
        fraction = 0
        stage = "正在连接 Mojang 官方服务器…"
        detail = ""
        task = Task { await run() }
    }

    func cancel() {
        task?.cancel()
    }

    // MARK: - 主流程

    private func run() async {
        do {
            try FileManager.default.createDirectory(
                at: gameFiles, withIntermediateDirectories: true)
            let versionJSON = try await fetchVersionJSON()
            let downloads = try parseDownloads(versionJSON)

            stage = "正在下载游戏文件…"
            var doneBytes: Int64 = 0
            let jarTotal = downloads.client.size + downloads.server.size
            for jar in [downloads.client, downloads.server] {
                try await downloadVerified(
                    url: jar.url, sha1: jar.sha1,
                    to: gameFiles.appendingPathComponent(jar.name),
                    progress: { [weak self] written in
                        guard let self else { return }
                        let total = max(jarTotal, 1)
                        self.fraction = 0.55 * Double(doneBytes + written) / Double(total)
                        self.detail = "\(jar.label) · \(Self.megabytes(doneBytes + written)) / \(Self.megabytes(jarTotal))"
                    })
                doneBytes += jar.size
            }

            stage = "正在下载声音和界面文件…"
            let objects = try await fetchAssetIndex(downloads.assetIndex)
            try await downloadObjects(objects)

            try Task.checkCancellation()
            phase = .assembling
            stage = "正在组装游戏资源…"
            detail = ""
            let result = await EngineBridge.assembleResources { [weak self] value, message in
                Task { @MainActor [weak self] in
                    self?.fraction = 0.85 + 0.15 * value
                    self?.stage = message
                }
            }
            switch result.code {
            case 0:
                fraction = 1
                stage = "资源准备完成"
                phase = .complete
            case 5:
                fraction = 1
                stage = "下载和组装完成"
                phase = .partial(missing: result.missing)
            default:
                phase = .failed(result.message.isEmpty
                    ? "组装失败，请重试。" : result.message)
            }
        } catch is CancellationError {
            phase = .cancelled
            stage = "已取消，已下载的部分会保留，下次继续。"
        } catch let error as PrepareError {
            phase = .failed(error.message)
        } catch {
            if Task.isCancelled {
                phase = .cancelled
                stage = "已取消，已下载的部分会保留，下次继续。"
            } else {
                phase = .failed("下载失败：\(error.localizedDescription)。检查网络后重试，已下载的部分会保留。")
            }
        }
    }

    // MARK: - 版本 JSON

    private struct JarDownload {
        let name: String
        let label: String
        let url: URL
        let sha1: String
        let size: Int64
    }

    private struct Downloads {
        let client: JarDownload
        let server: JarDownload
        let assetIndex: (url: URL, sha1: String)
    }

    private func fetchVersionJSON() async throws -> [String: Any] {
        let target = gameFiles.appendingPathComponent("26.3.json")
        if let data = try? Data(contentsOf: target),
           Self.sha1Hex(data) == Pin.manifestSHA1,
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return json
        }
        let url = URL(string:
            "https://piston-meta.mojang.com/v1/packages/\(Pin.manifestSHA1)/\(Pin.version).json")!
        let data = try await fetchData(url)
        guard Self.sha1Hex(data) == Pin.manifestSHA1 else {
            throw PrepareError("版本信息校验不过，文件可能损坏，请重试。")
        }
        try data.write(to: target, options: .atomic)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw PrepareError("版本信息读不懂，请重试。")
        }
        return json
    }

    private func parseDownloads(_ json: [String: Any]) throws -> Downloads {
        guard let downloads = json["downloads"] as? [String: Any],
              let client = downloads["client"] as? [String: Any],
              let server = downloads["server"] as? [String: Any],
              let assetIndex = json["assetIndex"] as? [String: Any],
              let clientURL = (client["url"] as? String).flatMap(URL.init(string:)),
              let serverURL = (server["url"] as? String).flatMap(URL.init(string:)),
              let indexURL = (assetIndex["url"] as? String).flatMap(URL.init(string:)),
              let indexSHA1 = assetIndex["sha1"] as? String
        else {
            throw PrepareError("版本信息不完整，请重试。")
        }
        // 指纹必须和上游固定的 26.3 一致，不对就不下。
        guard (client["sha1"] as? String) == Pin.clientSHA1,
              (server["sha1"] as? String) == Pin.serverSHA1 else {
            throw PrepareError("游戏文件版本对不上（需要 26.3），已停止下载。")
        }
        return Downloads(
            client: JarDownload(
                name: "client.jar", label: "客户端",
                url: clientURL, sha1: Pin.clientSHA1,
                size: (client["size"] as? NSNumber)?.int64Value ?? 0),
            server: JarDownload(
                name: "server.jar", label: "服务端数据",
                url: serverURL, sha1: Pin.serverSHA1,
                size: (server["size"] as? NSNumber)?.int64Value ?? 0),
            assetIndex: (indexURL, indexSHA1))
    }

    // MARK: - Asset objects（只下引擎需要的种类）

    private struct AssetObject {
        let hash: String
        let size: Int64
    }

    private func wantedAsset(_ name: String) -> Bool {
        name.hasPrefix("minecraft/textures/gui/title/background/panorama")
            || name.hasPrefix("minecraft/font/")
            || name.hasPrefix("minecraft/resourcepacks/")
            || name.hasPrefix("minecraft/lang/")
            || name == "pack.mcmeta"
            || name == "minecraft/sounds.json"
            || name.hasPrefix("minecraft/sounds/")
    }

    private func fetchAssetIndex(
        _ index: (url: URL, sha1: String)
    ) async throws -> [AssetObject] {
        let target = gameFiles.appendingPathComponent("asset-index.json")
        var data: Data?
        if let cached = try? Data(contentsOf: target),
           Self.sha1Hex(cached) == index.sha1 {
            data = cached
        } else {
            let fetched = try await fetchData(index.url)
            guard Self.sha1Hex(fetched) == index.sha1 else {
                throw PrepareError("资源清单校验不过，请重试。")
            }
            try fetched.write(to: target, options: .atomic)
            data = fetched
        }
        guard let data,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let objects = json["objects"] as? [String: Any] else {
            throw PrepareError("资源清单读不懂，请重试。")
        }
        var seen = Set<String>()
        var wanted: [AssetObject] = []
        for (name, value) in objects where wantedAsset(name) {
            guard let entry = value as? [String: Any],
                  let hash = entry["hash"] as? String,
                  seen.insert(hash).inserted else { continue }
            wanted.append(AssetObject(
                hash: hash,
                size: (entry["size"] as? NSNumber)?.int64Value ?? 0))
        }
        return wanted
    }

    private func downloadObjects(_ objects: [AssetObject]) async throws {
        let objectsDir = gameFiles.appendingPathComponent("objects", isDirectory: true)
        let totalBytes = max(objects.reduce(Int64(0)) { $0 + $1.size }, 1)
        var doneBytes: Int64 = 0
        var doneCount = 0
        // 六路并发；已校验存在的直接跳过（断点续传）。
        let pending = objects.filter { object in
            let path = objectsDir
                .appendingPathComponent(String(object.hash.prefix(2)))
                .appendingPathComponent(object.hash)
            if Self.fileSHA1(path) == object.hash {
                doneBytes += object.size
                doneCount += 1
                return false
            }
            return true
        }
        updateObjectProgress(doneBytes, totalBytes, doneCount, objects.count)
        let filesRoot = gameFiles
        try await withThrowingTaskGroup(of: AssetObject.self) { group in
            var iterator = pending.makeIterator()
            func enqueueNext() {
                guard let object = iterator.next() else { return }
                group.addTask {
                    let prefix = String(object.hash.prefix(2))
                    let url = URL(string:
                        "https://resources.download.minecraft.net/\(prefix)/\(object.hash)")!
                    let target = filesRoot
                        .appendingPathComponent("objects/\(prefix)/\(object.hash)")
                    try await Self.downloadVerifiedFile(
                        url: url, sha1: object.hash, to: target)
                    return object
                }
            }
            for _ in 0..<6 { enqueueNext() }
            while let object = try await group.next() {
                try Task.checkCancellation()
                doneBytes += object.size
                doneCount += 1
                updateObjectProgress(doneBytes, totalBytes, doneCount, objects.count)
                enqueueNext()
            }
        }
    }

    private func updateObjectProgress(
        _ done: Int64, _ total: Int64, _ count: Int, _ all: Int
    ) {
        fraction = 0.55 + 0.30 * Double(done) / Double(total)
        detail = "\(count) / \(all) 个文件 · \(Self.megabytes(done)) / \(Self.megabytes(total))"
    }

    // MARK: - 下载与校验

    private func fetchData(_ url: URL) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw PrepareError("服务器返回异常，请稍后重试。")
        }
        return data
    }

    private func downloadVerified(
        url: URL, sha1: String, to target: URL,
        progress: @escaping (Int64) -> Void
    ) async throws {
        if Self.fileSHA1(target) == sha1 {
            progress((try? FileManager.default.attributesOfItem(
                atPath: target.path)[.size] as? NSNumber)?.int64Value ?? 0)
            return
        }
        try await Self.downloadVerifiedFile(
            url: url, sha1: sha1, to: target, progress: progress)
    }

    /// 下到临时文件、校验 SHA-1、再改名落位；校验不过就删掉报错。
    nonisolated private static func downloadVerifiedFile(
        url: URL, sha1: String, to target: URL,
        progress: ((Int64) -> Void)? = nil
    ) async throws {
        try FileManager.default.createDirectory(
            at: target.deletingLastPathComponent(),
            withIntermediateDirectories: true)
        let (temporary, response) = try await URLSession.shared.download(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw PrepareError("服务器返回异常，请稍后重试。")
        }
        defer { try? FileManager.default.removeItem(at: temporary) }
        guard fileSHA1(temporary) == sha1 else {
            throw PrepareError("文件校验不过（\(target.lastPathComponent)），已丢弃，请重试。")
        }
        if let progress,
           let size = (try? FileManager.default.attributesOfItem(
               atPath: temporary.path)[.size] as? NSNumber)?.int64Value {
            progress(size)
        }
        try? FileManager.default.removeItem(at: target)
        try FileManager.default.moveItem(at: temporary, to: target)
    }

    nonisolated static func sha1Hex(_ data: Data) -> String {
        Insecure.SHA1.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    nonisolated static func fileSHA1(_ url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = Insecure.SHA1()
        while let chunk = try? handle.read(upToCount: 256 * 1024), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func megabytes(_ bytes: Int64) -> String {
        String(format: "%.1f MB", Double(bytes) / 1_000_000)
    }
}

struct PrepareError: Error {
    let message: String
    init(_ message: String) { self.message = message }
}
