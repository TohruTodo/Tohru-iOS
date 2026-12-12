//
//  ArchiveView.swift
//  Tohru
//
//  Archived tasks in the same grouped tree as the board. Pushed inside the
//  Manage tab, so the native tab bar steps aside.
//

import SwiftUI

struct ArchiveView: View {
    @Environment(TaskStore.self) private var store

    @State private var detail: TaskRecord?
    @State private var collapsed: Set<String> = []
    @State private var pendingDeleteIDs: Set<String> = []
    @State private var selectionFeedback = 0
    @State private var impactFeedback = 0

    private var rows: [TreeRow] {
        TaskTree.rows(
            tasks: store.archived,
            order: store.order,
            query: "",
            collapsed: collapsed,
            archivedOnly: true
        )
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if store.archived.isEmpty {
                    ContentUnavailableView(
                        "Archive is empty",
                        systemImage: "archivebox",
                        description: Text("Archived tasks keep their group and can be restored at any time.")
                    )
                    .padding(.top, 60)
                } else {
                    ForEach(rows) { row in
                        rowView(row)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .background(TohruBackground())
        .navigationTitle("Archive")
        .toolbarTitleDisplayMode(.large)
        .tohruNavigationBar()
        .toolbar(.hidden, for: .tabBar)
        .sheet(item: $detail) { task in
            NavigationStack { TaskDetailView(task: task) }
                .presentationDragIndicator(.visible)
                .presentationBackground(Palette.canvas)
        }
        .tohruDeleteConfirmation(
            ids: $pendingDeleteIDs,
            title: "Delete task?",
            message: pendingDeleteMessage
        ) { ids in
            store.delete(ids)
        }
        .tohruFeedback(.selection, trigger: selectionFeedback)
        .tohruFeedback(.impact(weight: .light), trigger: impactFeedback)
    }

    @ViewBuilder
    private func rowView(_ row: TreeRow) -> some View {
        switch row.kind {
        case .group, .done, .untagged, .topic:
            headerRow(row)

        case .divider:
            Divider()
                .padding(.vertical, 6)

        case .task:
            if let task = row.task {
                taskCard(task)
            }
        }
    }

    private func headerRow(_ row: TreeRow) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.18)) {
                if collapsed.contains(row.id) {
                    collapsed.remove(row.id)
                } else {
                    collapsed.insert(row.id)
                }
            }
            selectionFeedback += 1
        } label: {
            HStack(spacing: 10) {
                Image(systemName: row.collapsed ? "chevron.right" : "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Palette.muted)
                    .frame(width: 12)

                Text(displayName(row))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(
                        Palette.group(
                            displayName(row),
                            isDone: row.doneSection,
                            color: row.kind == .group
                                ? store.groupColor(for: displayName(row))
                                : nil
                        )
                    )
                    .lineLimit(1)

                Spacer(minLength: 8)

                if row.count > 0 {
                    Text("\(row.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Palette.muted)
                }
            }
            .padding(.leading, row.kind == .topic ? 18 : 0)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func taskCard(_ task: TaskRecord) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Button {
                store.update(id: task.id, done: !task.done)
                impactFeedback += 1
            } label: {
                Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(
                        task.done ? Palette.onAccent : Palette.muted,
                        task.done ? Palette.accent : Palette.muted
                    )
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: task.done)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.done ? "Mark open" : "Mark done")

            Text(task.parsed.body)
                .font(.body.weight(.medium))
                .foregroundStyle(task.done ? Palette.muted : Palette.ink)
                .strikethrough(task.done)
                .lineLimit(3)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
        .padding(.vertical, 4)
        .contentShape(RoundedRectangle(cornerRadius: 18))
        .onTapGesture { detail = task }
        .contextMenu {
            Button {
                store.restore([task.id])
            } label: {
                Label("Restore", systemImage: "arrow.uturn.backward")
            }

            ShareLink(item: TaskCopy.format([task])) {
                Label("Share", systemImage: "square.and.arrow.up")
            }

            Button(role: .destructive) {
                pendingDeleteIDs = [task.id]
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private var pendingDeleteMessage: String {
        if let task = store.tasks.first(where: { pendingDeleteIDs.contains($0.id) }) {
            return "\(task.parsed.body) will be permanently deleted."
        }
        return "This task will be permanently deleted."
    }

    private func displayName(_ row: TreeRow) -> String {
        switch row.kind {
        case .done: return "Done"
        case .untagged: return "Ungrouped"
        case .topic: return row.topic ?? ""
        default: return row.prefix ?? ""
        }
    }
}

#Preview {
    NavigationStack {
        ArchiveView()
    }
    .environment(
        TaskStore(
            persistence: MemoryPersistence([
                TaskRecord(id: "1", title: "work(ui): old layout", archived: true),
                TaskRecord(id: "2", title: "buy milk", archived: true),
            ]),
            seedDemo: false
        )
    )
    .environment(ThemeStore.shared)
}
