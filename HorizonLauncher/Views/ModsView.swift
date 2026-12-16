import SwiftUI
import UIKit

/// 模组：逛 Modrinth，把喜欢的收进自己的本地库。
struct ModsView: View {
    @EnvironmentObject private var store: AppStore

    @State private var kind: ModKind = .mod
    @State private var query = ""
    @State private var hits: [ModrinthHit] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingLibrary = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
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
                        Label("本地库 \(store.installedItems.count)",
                              systemImage: "tray.full.fill")
                    }
                }
            }
            .sheet(isPresented: $showingLibrary) {
                LibrarySheet()
                    .environmentObject(store)
            }
            // 类型或关键词变化时防抖搜索。
            .task(id: searchKey) {
                try? await Task.sleep(nanoseconds: 400_000_000)
                if Task.isCancelled { return }
                await search()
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
                    Text("数据来自 Modrinth。「加入库」先把条目收好；文件下载和加载等游戏核心到位后启用。")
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
                Label("已加入", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.green)
            } else {
                Button("加入库") {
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

/// 本地库：已加入的内容，可移除。
struct LibrarySheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if store.installedItems.isEmpty {
                    PlaceholderView(systemImage: "tray",
                                    title: "本地库是空的",
                                    message: "在模组页搜索并点「加入库」，条目会出现在这里。")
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
            .navigationTitle("本地库")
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
