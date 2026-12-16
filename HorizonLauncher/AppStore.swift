import Foundation

/// 全局状态与持久化：实例、服务器、本地库、所选版本与设置，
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

    /// 当前实例实际使用的版本 tag（实例固定版本优先）。
    var effectiveVersionTag: String? {
        selectedInstance?.pinnedVersionTag ?? selectedVersionTag
    }

    func isInstalled(projectID: String) -> Bool {
        installedItems.contains { $0.id == projectID }
    }

    // MARK: - 实例操作

    func addInstance(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let palette = ["#7C3AED", "#2563EB", "#0D9488", "#16A34A", "#D97706", "#DB2777"]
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

    func updateInstance(_ instance: GameInstance, name: String,
                        colorHex: String, pinnedVersionTag: String?) {
        guard let index = instances.firstIndex(where: { $0.id == instance.id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { instances[index].name = trimmed }
        instances[index].colorHex = colorHex
        let pin = pinnedVersionTag?.trimmingCharacters(in: .whitespacesAndNewlines)
        instances[index].pinnedVersionTag = (pin?.isEmpty == false) ? pin : nil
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

    // MARK: - 世界操作

    func addWorld(name: String, mode: String, seed: String, to instance: GameInstance) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = instances.firstIndex(where: { $0.id == instance.id }) else { return }
        instances[index].worlds.append(
            WorldItem(name: trimmed, mode: mode,
                      seed: seed.trimmingCharacters(in: .whitespacesAndNewlines))
        )
    }

    func deleteWorld(_ world: WorldItem, from instance: GameInstance) {
        guard let index = instances.firstIndex(where: { $0.id == instance.id }) else { return }
        instances[index].worlds.removeAll { $0.id == world.id }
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

    // MARK: - 本地库操作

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
        let main = GameInstance(name: "Horizon", colorHex: "#7C3AED")
        instances = [main]
        selectedInstanceID = main.id
        servers = [ServerEntry(name: "Horizon 官方服务器",
                               address: AppConfig.officialServerAddress)]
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
