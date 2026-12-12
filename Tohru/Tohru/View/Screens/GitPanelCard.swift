//
//  GitPanelCard.swift
//  Tohru
//
//  The local Git panel on the Manage screen: branch, latest commit, and the
//  actions that exist on iOS. Remote fetch, pull, push and ZIP transfer are
//  not implemented, so they are left out rather than shown as dead controls.
//

import SwiftUI

struct GitPanelCard: View {
    @Environment(TaskStore.self) private var store

    var onExport: () -> Void = {}
    var onImport: () -> Void = {}

    @State private var status: GitRepositoryStatus?
    @State private var impactFeedback = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            if store.versionHistoryEnabled {
                branchRow

                Divider()

                commitRow
                actions
            } else {
                Text("Turn it on to keep a local Git repository of your tasks. Every save becomes a commit.")
                    .font(.subheadline)
                    .foregroundStyle(Palette.muted)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Turn on version history", systemImage: "clock.arrow.circlepath") {
                    store.versionHistoryEnabled = true
                    store.recordVersionSnapshot()
                    load()
                    impactFeedback += 1
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(Palette.accent)
            }
        }
        .padding(18)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 22))
        .task { load() }
        .onChange(of: store.tasks) { _, _ in load() }
        .onChange(of: store.versionHistoryEnabled) { _, _ in load() }
        .tohruFeedback(.impact(weight: .light), trigger: impactFeedback)
    }

    // MARK: - Pieces

    private var header: some View {
        HStack(spacing: 6) {
            Text("Git")
                .font(.title3.weight(.bold))
                .foregroundStyle(Palette.ink)

            Text(verbatim: "·")
                .foregroundStyle(Palette.muted)

            Text(store.versionHistoryEnabled ? "No remote configured" : "Version history off")
                .font(.subheadline)
                .foregroundStyle(Palette.muted)

            Spacer(minLength: 0)
        }
    }

    private var branchRow: some View {
        HStack(spacing: 16) {
            Text(status?.branch ?? "main")
                .font(.body)
                .foregroundStyle(Palette.ink)

            Spacer(minLength: 0)

            Text("Local only")
                .font(.subheadline)
                .foregroundStyle(Palette.muted)
        }
    }

    @ViewBuilder
    private var commitRow: some View {
        if let latest = status?.latest {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 14) {
                    Text(String(latest.id.hex.prefix(7)))
                        .font(.subheadline.monospaced())
                        .foregroundStyle(Palette.accent)

                    Text(latest.subject)
                        .font(.body)
                        .foregroundStyle(Palette.ink)
                        .lineLimit(2)

                    Spacer(minLength: 0)
                }

                HStack(spacing: 18) {
                    Label(latest.author, systemImage: "person.fill")
                    Label(latest.date.formatted(.relative(presentation: .named)), systemImage: "clock")
                }
                .font(.subheadline)
                .foregroundStyle(Palette.muted)
            }
        } else {
            Text("No commits yet")
                .font(.subheadline)
                .foregroundStyle(Palette.muted)
        }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button("Commit", systemImage: "checkmark.circle") {
                    store.recordVersionSnapshot()
                    load()
                    impactFeedback += 1
                }
                .buttonStyle(.borderedProminent)
                .disabled(commitIsClean)

                NavigationLink {
                    HistoryView()
                } label: {
                    Label("History", systemImage: "clock.arrow.circlepath")
                }
            }

            HStack(spacing: 10) {
                Button("Export", systemImage: "square.and.arrow.up") {
                    onExport()
                }

                Button("Import", systemImage: "square.and.arrow.down") {
                    onImport()
                }
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .tint(Palette.accent)
        .padding(.top, 2)
    }

    private var commitIsClean: Bool {
        status?.head != nil && status?.isClean == true
    }

    private func load() {
        guard store.versionHistoryEnabled else {
            status = nil
            return
        }
        status = store.repositoryStatus(limit: 5)
    }
}

#Preview {
    GitPanelCard()
        .padding()
        .background(TohruBackground())
        .environment(
            TaskStore(
                persistence: MemoryPersistence([
                    TaskRecord(id: "1", title: "work(ui): fix layout"),
                ]),
                seedDemo: false
            )
        )
        .environment(ThemeStore.shared)
}
