//
//  ReadmeListView.swift
//  Tohru
//
//  Folder notes from the repository, one card per README.
//

import SwiftUI

struct ReadmeListView: View {
    @Environment(TaskStore.self) private var store

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if store.readmes.isEmpty {
                    ContentUnavailableView(
                        "No folder notes",
                        systemImage: "doc.text",
                        description: Text("A README in a task folder appears here.")
                    )
                    .padding(.top, 60)
                } else {
                    ForEach(store.readmes) { readme in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                Image(systemName: "doc.text.fill")
                                    .foregroundStyle(Palette.green)
                                Text(readme.label)
                                    .font(.headline)
                                    .foregroundStyle(Palette.ink)
                                Spacer(minLength: 8)
                                Text(readme.path)
                                    .font(.caption)
                                    .foregroundStyle(Palette.muted)
                                    .lineLimit(1)
                            }

                            MarkdownView(markdown: readme.body)
                        }
                        .tohruCard()
                        .textSelection(.enabled)
                    }
                }
            }
            .padding(16)
        }
        .background(TohruBackground())
        .navigationTitle("Readme")
        .toolbarTitleDisplayMode(.large)
        .tohruNavigationBar()
        .toolbar(.hidden, for: .tabBar)
    }
}

#Preview {
    NavigationStack {
        ReadmeListView()
    }
    .environment(TaskStore(persistence: MemoryPersistence(), seedDemo: false))
    .environment(ThemeStore.shared)
}
