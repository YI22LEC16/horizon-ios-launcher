import SwiftUI

/// 版本：挑一个你想跟的版本，看更新日志。
struct VersionsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.lecAccent) private var accent

    @State private var releases: [GitHubRelease] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var channelFilter = "全部"

    private let channels = ["全部", "Nightly", "正式版", "启动器"]

    private var filtered: [GitHubRelease] {
        if channelFilter == "全部" { return releases }
        return releases.filter { $0.channel == channelFilter }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading && releases.isEmpty {
                    VStack(spacing: 14) {
                        ProgressView()
                        Text("正在从 GitHub 获取版本列表…")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let errorMessage, releases.isEmpty {
                    PlaceholderView(systemImage: "wifi.exclamationmark",
                                    title: "获取版本失败",
                                    message: errorMessage,
                                    actionTitle: "重试") {
                        Task { await load() }
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    releaseList
                }
            }
            .background(LecPalette.background.ignoresSafeArea())
            .navigationTitle("版本")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await load() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading)
                    .accessibilityLabel("刷新版本列表")
                }
            }
            .task {
                if releases.isEmpty { await load() }
            }
        }
    }

    private var releaseList: some View {
        List {
            Section {
                Picker("通道", selection: $channelFilter) {
                    ForEach(channels, id: \.self) { channel in
                        Text(channel).tag(channel)
                    }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            if let selected = store.selectedVersionTag {
                Section {
                    HStack {
                        Image(systemName: "pin.fill")
                            .foregroundColor(accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("当前选择").font(.caption).foregroundColor(.secondary)
                            Text(selected).font(.headline)
                        }
                        Spacer()
                        Button("清除") { store.selectedVersionTag = nil }
                            .font(.subheadline)
                    }
                    .listRowBackground(LecPalette.card)
                }
            }

            Section {
                ForEach(filtered) { release in
                    NavigationLink {
                        ReleaseDetailView(release: release)
                            .environmentObject(store)
                    } label: {
                        releaseRow(release)
                    }
                    .listRowBackground(LecPalette.card)
                }
            } footer: {
                Text("版本数据来自 GitHub（\(AppConfig.repoSlug)）。挑好的版本会记在这里，游戏核心到位后就用它开玩。")
            }
        }
        .scrollContentBackground(.hidden)
        .background(LecPalette.background)
        .refreshable { await load() }
    }

    private func releaseRow(_ release: GitHubRelease) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Text(release.name?.isEmpty == false ? release.name! : release.tagName)
                    .font(.headline)
                    .lineLimit(1)
                Badge(text: release.channel, color: channelColor(release.channel))
                if store.selectedVersionTag == release.tagName {
                    Badge(text: "已选择", color: .green)
                }
            }
            Text(release.tagName)
                .font(.caption.monospaced())
                .foregroundColor(.secondary)
            HStack(spacing: 10) {
                Label(Format.date(release.publishedDate), systemImage: "calendar")
                Label("\(release.assets.count) 个文件", systemImage: "shippingbox")
                if release.totalAssetBytes > 0 {
                    Label(Format.bytes(release.totalAssetBytes), systemImage: "internaldrive")
                }
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }

    private func channelColor(_ channel: String) -> Color {
        switch channel {
        case "Nightly": return Color(hex: "#F97316")
        case "启动器": return Color(hex: "#38BDF8")
        default: return .green
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        do {
            releases = try await GitHubService.fetchReleases()
            // 自动跟随开启且尚未选择时，默认选中最新 Nightly。
            if store.settings.autoUpdate, store.selectedVersionTag == nil,
               let nightly = releases.first(where: { $0.channel == "Nightly" }) {
                store.selectedVersionTag = nightly.tagName
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }
}

/// 更新日志详情：纯文本渲染 release body，并可选择该版本。
struct ReleaseDetailView: View {
    @EnvironmentObject private var store: AppStore
    var release: GitHubRelease

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Badge(text: release.channel,
                              color: release.channel == "Nightly" ? Color(hex: "#F97316") : .green)
                        if release.prerelease {
                            Badge(text: "预发布", color: .orange)
                        }
                    }
                    Text(release.tagName)
                        .font(.title3.monospaced().weight(.semibold))
                    Text("发布于 \(Format.date(release.publishedDate)) · \(release.assets.count) 个文件 · \(Format.bytes(release.totalAssetBytes))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if store.selectedVersionTag == release.tagName {
                    Label("这是当前选择的版本", systemImage: "checkmark.circle.fill")
                        .foregroundColor(.green)
                        .font(.subheadline.weight(.semibold))
                } else {
                    Button {
                        store.selectedVersionTag = release.tagName
                    } label: {
                        Label("选择此版本", systemImage: "pin.fill")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                }

                Divider()

                Text("更新日志")
                    .font(.headline)
                Text(plainNotes)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if !release.assets.isEmpty {
                    Divider()
                    Text("构建文件")
                        .font(.headline)
                    ForEach(release.assets) { asset in
                        HStack {
                            Image(systemName: "doc.zipper")
                                .foregroundColor(.secondary)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(asset.name)
                                    .font(.caption.monospaced())
                                    .lineLimit(1)
                                Text("\(Format.bytes(asset.size)) · 下载 \(Format.compactNumber(asset.downloadCount)) 次")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                    }
                    Text("这些文件是给电脑的，手机上用不了，所以不在这里下载。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                if let url = URL(string: release.htmlURL) {
                    Link(destination: url) {
                        Label("在 GitHub 上查看", systemImage: "arrow.up.right.square")
                    }
                    .font(.subheadline)
                }
            }
            .padding(20)
        }
        .navigationTitle(release.name?.isEmpty == false ? release.name! : release.tagName)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// 把 Markdown 更新日志降级为可读纯文本（去掉标题井号与强调符号）。
    private var plainNotes: String {
        guard let body = release.body, !body.isEmpty else {
            return "此版本没有附带更新日志。"
        }
        var lines: [String] = []
        for rawLine in body.components(separatedBy: "\n") {
            var line = rawLine.trimmingCharacters(in: .whitespaces)
            while line.hasPrefix("#") { line.removeFirst() }
            line = line.trimmingCharacters(in: .whitespaces)
            line = line.replacingOccurrences(of: "**", with: "")
            line = line.replacingOccurrences(of: "`", with: "")
            lines.append(line)
        }
        let text = lines.joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "此版本没有附带更新日志。" : text
    }
}
