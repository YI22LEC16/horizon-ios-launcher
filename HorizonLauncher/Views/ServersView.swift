import SwiftUI
import UIKit

/// 服务器：你常去的地方，实时看看谁在线。
struct ServersView: View {
    @EnvironmentObject private var store: AppStore

    @State private var statuses: [UUID: ServerStatus] = [:]
    @State private var failedIDs: Set<UUID> = []
    @State private var isRefreshing = false
    @State private var showingAddServer = false
    @State private var copiedAddress: String?

    var body: some View {
        NavigationStack {
            Group {
                if store.servers.isEmpty {
                    PlaceholderView(systemImage: "server.rack",
                                    title: "还没有服务器",
                                    message: "添加一个服务器地址，即可查看在线状态与玩家数。",
                                    actionTitle: "添加服务器") {
                        showingAddServer = true
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    serverList
                }
            }
            .background(LecPalette.background.ignoresSafeArea())
            .navigationTitle("服务器")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 16) {
                        Button {
                            Task { await refreshAll() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .disabled(isRefreshing)
                        .accessibilityLabel("刷新状态")
                        Button {
                            showingAddServer = true
                        } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel("添加服务器")
                    }
                }
            }
            .sheet(isPresented: $showingAddServer) {
                AddServerSheet { name, address in
                    store.addServer(name: name, address: address)
                    Task { await refreshAll() }
                }
            }
            .task {
                if statuses.isEmpty { await refreshAll() }
            }
            .overlay(alignment: .bottom) {
                if let copiedAddress {
                    Text("已复制 \(copiedAddress)")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .padding(.bottom, 18)
                }
            }
        }
    }

    private var serverList: some View {
        List {
            Section {
                ForEach(store.servers) { server in
                    serverRow(server)
                        .listRowBackground(LecPalette.card)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.deleteServer(server)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                        .contextMenu {
                            Button {
                                copy(server.address)
                            } label: {
                                Label("复制地址", systemImage: "doc.on.doc")
                            }
                            Button(role: .destructive) {
                                store.deleteServer(server)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                }
            } footer: {
                Text("状态由 api.mcsrvstat.us 查询。加入服务器要等游戏核心到位。")
            }
        }
        .scrollContentBackground(.hidden)
        .background(LecPalette.background)
        .refreshable { await refreshAll() }
    }

    private func serverRow(_ server: ServerEntry) -> some View {
        let status = statuses[server.id]
        return HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(statusColor(server, status))
                .frame(width: 11, height: 11)
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(server.name)
                        .font(.headline)
                        .lineLimit(1)
                    if server.address == AppConfig.officialServerAddress {
                        Badge(text: "官方", color: Color(hex: "#F97316"))
                    }
                }
                Text(server.address)
                    .font(.caption.monospaced())
                    .foregroundColor(.secondary)
                Text(statusText(server, status))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            Button {
                copy(server.address)
            } label: {
                Image(systemName: "doc.on.doc")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("复制地址")
        }
        .padding(.vertical, 4)
    }

    private func statusColor(_ server: ServerEntry, _ status: ServerStatus?) -> Color {
        if failedIDs.contains(server.id) { return .gray }
        guard let status else { return .yellow }
        return status.online ? .green : .red
    }

    private func statusText(_ server: ServerEntry, _ status: ServerStatus?) -> String {
        if failedIDs.contains(server.id) {
            return "状态查询失败，下拉重试"
        }
        guard let status else { return "正在查询…" }
        guard status.online else { return "离线" }
        var parts: [String] = []
        if let players = status.players {
            parts.append("在线 \(players.online)/\(players.max)")
        }
        if let version = status.version, !version.isEmpty {
            parts.append(version)
        }
        if let motd = status.motd?.clean?.first, !motd.isEmpty {
            parts.append(motd)
        }
        return parts.isEmpty ? "在线" : parts.joined(separator: " · ")
    }

    private func copy(_ address: String) {
        UIPasteboard.general.string = address
        copiedAddress = address
        Task {
            try? await Task.sleep(nanoseconds: 1_600_000_000)
            if copiedAddress == address { copiedAddress = nil }
        }
    }

    private func refreshAll() async {
        isRefreshing = true
        // 逐个查询（列表通常很短），避免对状态服务并发轰炸。
        for server in store.servers {
            do {
                statuses[server.id] = try await ServerStatusService.fetch(
                    address: server.address)
                failedIDs.remove(server.id)
            } catch {
                failedIDs.insert(server.id)
            }
        }
        isRefreshing = false
    }
}

struct AddServerSheet: View {
    var onConfirm: (String, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var address = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("服务器") {
                    TextField("名称（可选）", text: $name)
                    TextField("地址，如 play.example.com 或 play.example.com:25565",
                              text: $address)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                }
                Section {
                    Text("地址会保存在本机列表中，并通过 api.mcsrvstat.us 查询在线状态。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("添加服务器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("添加") {
                        onConfirm(name, address)
                        dismiss()
                    }
                    .disabled(address.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
