//
//  HistoryView.swift
//  Tohru
//
//  Read-only browser for the local commit history, with native search.
//

import SwiftUI

struct HistoryView: View {
    @Environment(TaskStore.self) private var store

    @State private var commits: [GitCommit] = []
    @State private var branch = "main"
    @State private var query = ""
    @State private var loaded = false

    private var filtered: [GitCommit] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return commits }
        return commits.filter {
            $0.subject.localizedCaseInsensitiveContains(needle)
                || $0.id.hex.localizedCaseInsensitiveContains(needle)
                || $0.author.localizedCaseInsensitiveContains(needle)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                if loaded && filtered.isEmpty {
                    ContentUnavailableView(
                        query.isEmpty ? "No history yet" : "No matching commits",
                        systemImage: "clock.arrow.circlepath",
                        description: Text(query.isEmpty
                            ? "Every save is committed once version history is on."
                            : "Try a subject, author or commit hash.")
                    )
                    .padding(.top, 40)
                }

                ForEach(Array(filtered.enumerated()), id: \.element.id) { index, commit in
                    commitRow(commit, isHead: index == 0 && commit.id == commits.first?.id)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 24)
        }
        .background(TohruBackground())
        .searchable(text: $query, placement: .toolbar, prompt: "Search commits")
        .navigationTitle("Git history")
        .toolbarTitleDisplayMode(.large)
        .tohruNavigationBar()
        .toolbar(.hidden, for: .tabBar)
        .task { load() }
        .onChange(of: store.tasks) { _, _ in load() }
    }

    private func commitRow(_ commit: GitCommit, isHead: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(isHead ? Palette.accent : Palette.muted.opacity(0.5))
                .frame(width: 10, height: 10)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(String(commit.id.hex.prefix(7)))
                        .font(.subheadline.monospaced())
                        .foregroundStyle(Palette.accent)

                    Text(commit.subject)
                        .font(.body)
                        .foregroundStyle(Palette.ink)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: 0)
                }

                if isHead {
                    HStack(spacing: 8) {
                        chip(branch, color: Palette.green, background: Palette.greenSoft)
                        chip("HEAD", color: Palette.accent, background: Palette.accentSoft.opacity(0.55))
                    }
                }

                HStack(spacing: 18) {
                    Label(commit.author, systemImage: "person.fill")
                    Label(commit.date.formatted(.relative(presentation: .named)), systemImage: "clock")
                }
                .font(.subheadline)
                .foregroundStyle(Palette.muted)
            }
        }
        .padding(.vertical, 8)
    }

    private func chip(_ text: String, color: Color, background: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(color)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(background, in: Capsule())
    }

    private func load() {
        commits = store.history(limit: 200)
        branch = store.repositoryStatus(limit: 1)?.branch ?? "main"
        loaded = true
    }
}

#Preview {
    NavigationStack {
        HistoryView()
    }
    .environment(TaskStore(persistence: MemoryPersistence(), seedDemo: false))
    .environment(ThemeStore.shared)
}
