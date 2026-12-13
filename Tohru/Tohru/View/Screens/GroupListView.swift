//
//  GroupListView.swift
//  Tohru
//
//  Lists filing groups and opens the New group sheet. A group that holds tasks
//  exists through its title prefixes; this screen adds empty groups too, so the
//  filing structure can be laid out before the first task lands in it.
//

import SwiftUI

/// Lists filing groups and opens the New group sheet.
struct GroupListView: View {
    @Environment(TaskStore.self) private var store

    @State private var showingComposer = false

    var body: some View {
        Form {
            Section {
                if store.groupChips.isEmpty {
                    Text("No groups yet.")
                        .foregroundStyle(Palette.muted)
                } else {
                    ForEach(store.groupChips, id: \.self) { group in
                        groupRow(group)
                    }
                }
            } header: {
                Text("Groups")
            } footer: {
                Text("Groups with tasks come from the task titles. An empty group can be deleted here.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(TohruBackground())
        .navigationTitle("Groups")
        .toolbarTitleDisplayMode(.inline)
        .tohruNavigationBar()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingComposer = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("New group")
            }
        }
        .sheet(isPresented: $showingComposer) {
            GroupComposerView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationBackground(Palette.canvas)
        }
    }

    private func groupRow(_ group: String) -> some View {
        let count = store.taskCount(inGroup: group)
        return HStack(spacing: 10) {
            Image(systemName: "folder.fill")
                .foregroundStyle(
                    Palette.group(group, color: store.groupColor(for: group))
                )

            Text(group)
                .lineLimit(1)

            Spacer(minLength: 8)

            Text(count == 0 ? "Empty" : "\(count)")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Palette.muted)

            colorMenu(group)
        }
        .swipeActions(edge: .trailing) {
            if count == 0 && store.groups.contains(group) {
                Button("Delete", role: .destructive) {
                    store.deleteGroup(group)
                }
            }
        }
    }

    private func colorMenu(_ group: String) -> some View {
        Menu {
            colorChoice(nil, label: "Automatic", for: group)
            Divider()
            ForEach(GroupColor.allCases) { color in
                colorChoice(color, label: color.label, for: group)
            }
        } label: {
            Image(systemName: "paintpalette")
                .foregroundStyle(Palette.muted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Color for \(group)")
    }

    @ViewBuilder
    private func colorChoice(_ color: GroupColor?, label: String, for group: String) -> some View {
        Button {
            store.setGroupColor(color, for: group)
        } label: {
            if store.groupColor(for: group) == color {
                Label(label, systemImage: "checkmark")
            } else {
                Text(label)
            }
        }
    }
}

#Preview {
    NavigationStack {
        GroupListView()
    }
    .environment(
        TaskStore(
            persistence: MemoryPersistence([
                TaskRecord(id: "1", title: "work(ui): fix layout"),
                TaskRecord(id: "2", title: "buy milk"),
            ]),
            seedDemo: false
        )
    )
    .environment(ThemeStore.shared)
}
