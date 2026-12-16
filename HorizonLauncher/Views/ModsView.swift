import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// 模组：导入自己的 WASM 模组（.hmod），也能逛 Modrinth 收藏。
struct ModsView: View {
    @EnvironmentObject private var store: AppStore

    @State private var kind: ModKind = .mod
    @State private var query = ""
    @State private var hits: [ModrinthHit] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingLibrary = false
    @StateObject private var importedStore = ImportedModsStore()
    @State private var showingImportAlert = false
    @State private var importMessage = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                importCard
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                if !importedStore.mods.isEmpty {
                    importedList
                }

                Picker("类型", selection: $kind) {
                    ForEach(ModKind.allCases) { item in
                        Text(item.label).tag(item)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                content
            }
            .background(LecPalette.background.ignoresSafeArea())
            .navigationTitle("模组")
            .searchable(text: $query, prompt: "搜索 Modrinth…")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingLibrary = true
                    } label: {
                        Label("收藏 \(store.installedItems.count)",
                              systemImage: "tray.full.fill")
                    }
                }
            }
            .sheet(isPresented: $showingLibrary) {
                LibrarySheet()
                    .environmentObject(store)
            }
            .alert("导入模组", isPresented: $showingImportAlert) {
                Button("好", role: .cancel) {}
            } message: {
                Text(importMessage)
            }
            // 类型或关键词变化时防抖搜索。
            .task(id: searchKey) {
                try? await Task.sleep(nanoseconds: 400_000_000)
                if Task.isCancelled { return }
                await search()
            }
        }
    }

    /// 不用 SwiftUI .fileImporter：侧载（AltStore/SideStore）安装时它有已知
    /// 通病——选择器能打开、能选中，但点「打开」没反应、回调永不触发。
    /// 改走 UIKit UIDocumentPickerViewController（asCopy: true，系统先把文件
    /// 复制进 App 沙盒再交回来），从当前最顶层 VC 呈现，绕开 SwiftUI 协调器。
    /// 类型只用系统已注册的 .data / .zip（.hmod 属于 .data），
    /// 是不是 .hmod/.zip 在导入时按扩展名校验。
    private func presentModPicker() {
        ModDocumentPickerBridge.present { urls in
            handleImport(.success(urls))
        }
    }

    /// 等选择器完全收起再弹结果，避免弹窗被关闭动画吞掉。
    private func showImportResult(_ message: String) {
        importMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            showingImportAlert = true
        }
    }

    private var importCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "square.and.arrow.down.fill")
                .font(.system(size: 26))
                .foregroundColor(.orange)
            VStack(alignment: .leading, spacing: 3) {
                Text("导入模组")
                    .font(.system(.headline, design: .rounded))
                    .foregroundColor(LecPalette.ink)
                Text("支持 .hmod / .zip 的 WASM 模组，同名会覆盖。也可以在「文件」App 里把模组放进 LEC启动器/horizon-mods 文件夹。导入后在下方开关启用，进游戏时自动加载。")
                    .font(.caption)
                    .foregroundColor(LecPalette.muted)
            }
            Spacer()
            Button("导入") { presentModPicker() }
                .buttonStyle(.borderedProminent)
                .font(.subheadline.weight(.semibold))
        }
        .padding(16)
        .background(LecPalette.card,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var importedList: some View {
        List {
            Section {
                ForEach(importedStore.mods) { mod in
                    importedRow(mod)
                        .listRowBackground(LecPalette.card)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                importedStore.delete(mod)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                }
            } header: {
                Text("已导入（\(importedStore.mods.count)）")
            } footer: {
                Text("文件保存在这台手机里。关掉开关的模组引擎接入后不会加载。")
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(LecPalette.background)
        .frame(height: CGFloat(min(importedStore.mods.count, 3)) * 64 + 76)
    }

    private func importedRow(_ mod: ImportedMod) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "puzzlepiece.extension.fill")
                .font(.system(size: 22))
                .foregroundColor(mod.enabled ? .orange : .secondary)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(mod.filename)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(Format.bytes(mod.size)) · \(Format.date(mod.importedAt)) 导入")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Toggle("", isOn: Binding(
                get: { mod.enabled },
                set: { importedStore.setEnabled($0, for: mod) }
            ))
            .labelsHidden()
        }
        .padding(.vertical, 4)
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            var imported: [String] = []
            var failures: [String] = []
            for url in urls {
                do {
                    imported.append(try importedStore.importFile(from: url))
                } catch {
                    failures.append("\(url.lastPathComponent)：\(error.localizedDescription)")
                }
            }
            if failures.isEmpty {
                showImportResult("已导入 \(imported.joined(separator: "、"))，进游戏时自动加载。")
            } else if imported.isEmpty {
                showImportResult(failures.joined(separator: "\n"))
            } else {
                showImportResult("已导入 \(imported.joined(separator: "、"))。\n没导入的：\n"
                    + failures.joined(separator: "\n"))
            }
        case .failure(let error):
            // 用户取消选择不算失败，不打扰。
            let nsError = error as NSError
            if !(nsError.domain == NSCocoaErrorDomain
                    && nsError.code == CocoaError.Code.userCancelled.rawValue) {
                showImportResult(error.localizedDescription)
            }
        }
    }

    private var searchKey: String {
        "\(kind.rawValue)|\(query)"
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && hits.isEmpty {
            VStack(spacing: 14) {
                ProgressView()
                Text("正在搜索 Modrinth…")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage, hits.isEmpty {
            PlaceholderView(systemImage: "wifi.exclamationmark",
                            title: "搜索失败",
                            message: errorMessage,
                            actionTitle: "重试") {
                Task { await search() }
            }
            .frame(maxHeight: .infinity)
        } else if hits.isEmpty {
            PlaceholderView(systemImage: "magnifyingglass",
                            title: "没有结果",
                            message: "换个关键词，或切换上方的内容类型。")
                .frame(maxHeight: .infinity)
        } else {
            List {
                Section {
                    ForEach(hits) { hit in
                        hitRow(hit)
                            .listRowBackground(LecPalette.card)
                    }
                } footer: {
                    Text("数据来自 Modrinth。先收藏想玩的，引擎接入后从收藏里下载启用。")
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(LecPalette.background)
            .refreshable { await search() }
        }
    }

    private func hitRow(_ hit: ModrinthHit) -> some View {
        HStack(alignment: .top, spacing: 12) {
            AsyncImage(url: hit.iconURL.flatMap { URL(string: $0) }) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                ZStack {
                    Color(uiColor: .tertiarySystemFill)
                    Image(systemName: "puzzlepiece.extension")
                        .foregroundColor(.secondary)
                }
            }
            .frame(width: 52, height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(hit.title)
                    .font(.headline)
                    .lineLimit(1)
                Text(hit.description)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
                HStack(spacing: 10) {
                    Label(Format.compactNumber(hit.downloads),
                          systemImage: "arrow.down.circle")
                    Label(hit.author, systemImage: "person")
                        .lineLimit(1)
                }
                .font(.caption2)
                .foregroundColor(.secondary)
            }

            Spacer()

            if store.isInstalled(projectID: hit.projectID) {
                Label("已收藏", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.green)
            } else {
                Button("先收藏") {
                    store.addToLibrary(InstalledItem(
                        id: hit.projectID,
                        slug: hit.slug,
                        title: hit.title,
                        kind: kind.rawValue,
                        iconURL: hit.iconURL,
                        author: hit.author,
                        addedAt: Date()
                    ))
                }
                .buttonStyle(.bordered)
                .font(.caption.weight(.semibold))
            }
        }
        .padding(.vertical, 4)
    }

    private func search() async {
        isLoading = true
        errorMessage = nil
        do {
            hits = try await ModrinthService.search(
                query: query.trimmingCharacters(in: .whitespaces), kind: kind)
        } catch {
            if !Task.isCancelled {
                errorMessage = error.localizedDescription
            }
        }
        isLoading = false
    }
}

/// 收藏：已收藏的内容，可移除。
struct LibrarySheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if store.installedItems.isEmpty {
                    PlaceholderView(systemImage: "tray",
                                    title: "收藏是空的",
                                    message: "在模组页搜索并点「先收藏」，就会出现在这里。")
                        .frame(maxHeight: .infinity)
                } else {
                    List {
                        ForEach(store.installedItems) { item in
                            HStack(spacing: 12) {
                                AsyncImage(url: item.iconURL.flatMap { URL(string: $0) }) { image in
                                    image.resizable().scaledToFill()
                                } placeholder: {
                                    Color(uiColor: .tertiarySystemFill)
                                }
                                .frame(width: 44, height: 44)
                                .clipShape(RoundedRectangle(cornerRadius: 10,
                                                            style: .continuous))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title).font(.headline).lineLimit(1)
                                    Text("\(kindLabel(item.kind)) · \(item.author) · \(Format.date(item.addedAt)) 加入")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    store.removeFromLibrary(item)
                                } label: {
                                    Label("移除", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("收藏")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func kindLabel(_ raw: String) -> String {
        ModKind(rawValue: raw)?.label ?? raw
    }
}

// MARK: - 已导入模组

/// 一个已导入到手机里的模组文件（.hmod / .zip）。
struct ImportedMod: Identifiable {
    var filename: String
    var size: Int64
    var importedAt: Date
    var enabled: Bool

    var id: String { filename }
}

/// 已导入模组的存放与开关状态。
/// 文件直接复制到引擎读的 Documents/horizon-mods/（启动器提前建好，
/// 不等资源下载），开关和导入时间记在同目录 mods.json。
final class ImportedModsStore: ObservableObject {
    @Published private(set) var mods: [ImportedMod] = []

    private struct Meta: Codable {
        var enabled: Bool
        var importedAt: Date
    }

    private var meta: [String: Meta] = [:]

    private var modsDirectory: URL {
        let documents = FileManager.default.urls(for: .documentDirectory,
                                                 in: .userDomainMask)[0]
        return documents.appendingPathComponent("horizon-mods", isDirectory: true)
    }

    private var metaURL: URL {
        modsDirectory.appendingPathComponent("mods.json")
    }

    init() {
        // 启动时就建好 Documents/horizon-mods，配合文件共享，
        // 用户能在「文件」App 里直接把 .hmod 放进 LEC启动器/horizon-mods。
        let fm = FileManager.default
        try? fm.createDirectory(at: modsDirectory, withIntermediateDirectories: true)
        migrateLegacyModsDirectory()
        load()
    }

    /// 旧版模组在 Documents/Mods，一次性搬到 horizon-mods，不丢用户文件。
    private func migrateLegacyModsDirectory() {
        let fm = FileManager.default
        let documents = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let legacy = documents.appendingPathComponent("Mods", isDirectory: true)
        guard legacy.path != modsDirectory.path,
              let files = try? fm.contentsOfDirectory(
                at: legacy, includingPropertiesForKeys: nil) else { return }
        for file in files where ["hmod", "zip", "json"].contains(
            file.pathExtension.lowercased()) {
            let destination = modsDirectory.appendingPathComponent(file.lastPathComponent)
            if !fm.fileExists(atPath: destination.path) {
                try? fm.copyItem(at: file, to: destination)
            }
        }
    }

    /// 把选中的文件复制进 Documents/horizon-mods/，同名覆盖。返回文件名。
    func importFile(from source: URL) throws -> String {
        let ext = source.pathExtension.lowercased()
        guard ext == "hmod" || ext == "zip" else {
            throw NSError(domain: "LECLauncher.ImportMod", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "只支持 .hmod 或 .zip 模组文件",
            ])
        }

        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }

        let fm = FileManager.default
        try fm.createDirectory(at: modsDirectory, withIntermediateDirectories: true)
        let destination = modsDirectory.appendingPathComponent(source.lastPathComponent)
        if fm.fileExists(atPath: destination.path) {
            try fm.removeItem(at: destination)
        }
        try fm.copyItem(at: source, to: destination)

        meta[source.lastPathComponent] = Meta(enabled: true, importedAt: Date())
        saveMeta()
        load()
        return source.lastPathComponent
    }

    func setEnabled(_ enabled: Bool, for mod: ImportedMod) {
        meta[mod.filename] = Meta(enabled: enabled, importedAt: mod.importedAt)
        saveMeta()
        load()
    }

    func delete(_ mod: ImportedMod) {
        let url = modsDirectory.appendingPathComponent(mod.filename)
        try? FileManager.default.removeItem(at: url)
        meta.removeValue(forKey: mod.filename)
        saveMeta()
        load()
    }

    private func load() {
        loadMeta()
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(
            at: modsDirectory,
            includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles])) ?? []
        mods = files
            .filter { ["hmod", "zip"].contains($0.pathExtension.lowercased()) }
            .map { url in
                let values = try? url.resourceValues(
                    forKeys: [.fileSizeKey, .contentModificationDateKey])
                let record = meta[url.lastPathComponent]
                return ImportedMod(
                    filename: url.lastPathComponent,
                    size: Int64(values?.fileSize ?? 0),
                    importedAt: record?.importedAt
                        ?? values?.contentModificationDate ?? Date(),
                    enabled: record?.enabled ?? true
                )
            }
            .sorted { $0.importedAt > $1.importedAt }
    }

    private func loadMeta() {
        guard let data = try? Data(contentsOf: metaURL),
              let decoded = try? JSONDecoder().decode([String: Meta].self, from: data)
        else {
            meta = [:]
            return
        }
        meta = decoded
    }

    private func saveMeta() {
        let fm = FileManager.default
        try? fm.createDirectory(at: modsDirectory, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(meta) {
            try? data.write(to: metaURL, options: .atomic)
        }
    }
}

// MARK: - UIKit 文档选择器桥

/// UIDocumentPickerViewController 的代理。选择器关闭前由
/// ModDocumentPickerBridge 静态持有，防止代理提前释放导致回调丢失。
private final class ModDocumentPickerCoordinator: NSObject, UIDocumentPickerDelegate {
    private let onPick: ([URL]) -> Void

    init(onPick: @escaping ([URL]) -> Void) {
        self.onPick = onPick
    }

    func documentPicker(_ controller: UIDocumentPickerViewController,
                        didPickDocumentsAt urls: [URL]) {
        ModDocumentPickerBridge.activeCoordinator = nil
        onPick(urls)
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        ModDocumentPickerBridge.activeCoordinator = nil
    }
}

private enum ModDocumentPickerBridge {
    static var activeCoordinator: ModDocumentPickerCoordinator?

    static func present(onPick: @escaping ([URL]) -> Void) {
        // 延后一拍呈现，避免和 SwiftUI 正在收起的界面（搜索/弹窗）撞车。
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            guard let presenter = topPresenter() else { return }
            let picker = UIDocumentPickerViewController(
                forOpeningContentTypes: [.data, .zip], asCopy: true)
            picker.allowsMultipleSelection = true
            let coordinator = ModDocumentPickerCoordinator(onPick: onPick)
            activeCoordinator = coordinator
            picker.delegate = coordinator
            presenter.present(picker, animated: true)
        }
    }

    private static func topPresenter() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap { $0.windows }.first { $0.isKeyWindow }
            ?? scenes.first?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
