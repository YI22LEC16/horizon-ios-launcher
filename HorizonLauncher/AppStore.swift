import Foundation

/// 全局状态与持久化：实例、服务器、收藏与设置，
/// 以单个 JSON 文件保存在 Application Support/HorizonLauncher/store.json。
@MainActor
final class AppStore: ObservableObject {
    @Published var instances: [GameInstance] = [] { didSet { saveIfNeeded() } }
    @Published var servers: [ServerEntry] = [] { didSet { saveIfNeeded() } }
    @Published var installedItems: [InstalledItem] = [] { didSet { saveIfNeeded() } }
    @Published var selectedInstanceID: UUID? { didSet { saveIfNeeded() } }
    @Published var selectedVersionTag: String? { didSet { saveIfNeeded() } }
    @Published var settings: LauncherSettings = LauncherSettings() { didSet { saveIfNeeded() } }

    private var isLoading = true

    init() {
        load()
        isLoading = false
    }

    // MARK: - 派生状态

    var selectedInstance: GameInstance? {
        if let id = selectedInstanceID,
           let match = instances.first(where: { $0.id == id }) {
            return match
        }
        return instances.first
    }

    func isInstalled(projectID: String) -> Bool {
        installedItems.contains { $0.id == projectID }
    }

    // MARK: - 实例操作

    func addInstance(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let palette = ["#F97316", "#F59E0B", "#2DD4A8", "#38BDF8", "#FB7185", "#A3E635"]
        let instance = GameInstance(
            name: trimmed,
            colorHex: palette[instances.count % palette.count]
        )
        instances.append(instance)
        selectedInstanceID = instance.id
    }

    func renameInstance(_ instance: GameInstance, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = instances.firstIndex(where: { $0.id == instance.id }) else { return }
        instances[index].name = trimmed
    }

    func updateInstance(_ instance: GameInstance, name: String, colorHex: String) {
        guard let index = instances.firstIndex(where: { $0.id == instance.id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { instances[index].name = trimmed }
        instances[index].colorHex = colorHex
    }

    func deleteInstance(_ instance: GameInstance) {
        instances.removeAll { $0.id == instance.id }
        if selectedInstanceID == instance.id {
            selectedInstanceID = instances.first?.id
        }
    }

    func selectInstance(_ instance: GameInstance) {
        selectedInstanceID = instance.id
    }

    // MARK: - 服务器操作

    func addServer(name: String, address: String) {
        let cleanAddress = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanAddress.isEmpty else { return }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        servers.append(ServerEntry(name: cleanName.isEmpty ? cleanAddress : cleanName,
                                   address: cleanAddress))
    }

    func deleteServer(_ server: ServerEntry) {
        servers.removeAll { $0.id == server.id }
    }

    // MARK: - 收藏操作

    func addToLibrary(_ item: InstalledItem) {
        guard !isInstalled(projectID: item.id) else { return }
        installedItems.insert(item, at: 0)
    }

    func removeFromLibrary(_ item: InstalledItem) {
        installedItems.removeAll { $0.id == item.id }
    }

    /// 清除全部本地数据并恢复首次启动的默认状态。
    func resetAllData() {
        isLoading = true
        seedDefaults()
        isLoading = false
        saveIfNeeded()
    }

    // MARK: - 持久化

    private var storeFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory,
                                            in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = base.appendingPathComponent("HorizonLauncher", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder,
                                                 withIntermediateDirectories: true)
        return folder.appendingPathComponent("store.json")
    }

    private func load() {
        if let data = try? Data(contentsOf: storeFileURL),
           let state = try? JSONDecoder().decode(PersistedState.self, from: data) {
            instances = state.instances
            servers = state.servers
            installedItems = state.installedItems
            selectedInstanceID = state.selectedInstanceID
            selectedVersionTag = state.selectedVersionTag
            settings = state.settings
            return
        }
        seedDefaults()
    }

    private func seedDefaults() {
        let main = GameInstance(name: "我的世界", colorHex: "#F97316")
        instances = [main]
        selectedInstanceID = main.id
        servers = []
        installedItems = []
        selectedVersionTag = nil
        settings = LauncherSettings()
    }

    private func saveIfNeeded() {
        guard !isLoading else { return }
        let state = PersistedState(
            instances: instances,
            servers: servers,
            installedItems: installedItems,
            selectedInstanceID: selectedInstanceID,
            selectedVersionTag: selectedVersionTag,
            settings: settings
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(state) {
            try? data.write(to: storeFileURL, options: [.atomic])
        }
    }
}
