//
//  Components.swift
//  Tohru
//
//  Small shared surfaces that give the app the cream-card look: group tags,
//  task cards and link rows. The tags and rows are built from system text
//  styles, SF Symbols and native controls such as ShareLink and
//  ContentUnavailableView.
//

import SwiftUI

struct GroupTag: View {
    let name: String
    var tint: Color?

    private var color: Color { tint ?? Palette.group(name) }

    var body: some View {
        Text(name)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(color.opacity(0.16), in: Capsule())
    }
}

struct TaskCard: View {
    let task: TaskRecord
    var showsDate = true
    var showsDone = false

    private var preview: String? {
        let lines = task.body
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
        let text = lines.prefix(4).joined(separator: "\n")
        return text.isEmpty ? nil : text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(task.parsed.body)
                .font(.headline)
                .foregroundStyle(task.done ? Palette.muted : Palette.ink)
                .strikethrough(task.done)
                .lineLimit(3)
                .multilineTextAlignment(.leading)

            if let preview {
                Text(preview)
                    .font(.subheadline)
                    .foregroundStyle(Palette.muted)
                    .lineLimit(5)
                    .multilineTextAlignment(.leading)
            }

            if showsDone && task.done {
                Text("Done")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Palette.green)
            }

            if showsDate {
                Text(task.createdDate, format: .dateTime.day().month().hour().minute())
                    .font(.caption)
                    .foregroundStyle(Palette.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

struct LinkCard: View {
    let title: String
    let systemImage: String
    var detail: String?
    var tint: Color?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(tint ?? Palette.accent)
                .frame(width: 28)

            Text(title)
                .font(.headline)
                .foregroundStyle(Palette.ink)

            Spacer(minLength: 8)

            if let detail {
                Text(detail)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(Palette.muted)
            }

            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Palette.muted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 18))
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

extension View {
    /// Asks before a set of tasks is deleted. The dialog shows while `ids` is
    /// non-empty; confirming calls `action` with that set, cancelling clears it.
    func tohruDeleteConfirmation(
        ids: Binding<Set<String>>,
        title: String,
        message: String,
        action: @escaping (Set<String>) -> Void
    ) -> some View {
        confirmationDialog(
            title,
            isPresented: Binding(
                get: { !ids.wrappedValue.isEmpty },
                set: { presented in
                    if !presented {
                        ids.wrappedValue = []
                    }
                }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                action(ids.wrappedValue)
                ids.wrappedValue = []
            }
            Button("Cancel", role: .cancel) {
                ids.wrappedValue = []
            }
        } message: {
            Text(message)
        }
    }
}

/// Native share sheet for an export the app has written to disk.
struct ExportShareView: View {
    let url: URL

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Image(systemName: "folder.badge.plus")
                    .font(.largeTitle)
                    .foregroundStyle(Palette.accent)
                    .symbolRenderingMode(.hierarchical)
                    .imageScale(.large)

                VStack(spacing: 6) {
                    Text("Export ready")
                        .font(.headline)
                        .foregroundStyle(Palette.ink)
                    Text(url.lastPathComponent)
                        .font(.subheadline)
                        .foregroundStyle(Palette.muted)
                }

                ShareLink(item: url) {
                    Label("Share export", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(Palette.accent)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .background(Palette.canvas)
            .navigationTitle("Export")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.height(300)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Palette.canvas)
    }
}

extension TaskRecord {
    var createdDate: Date {
        Date(timeIntervalSince1970: Double(created) / 1000)
    }
}

#Preview("Components") {
    VStack(alignment: .leading, spacing: 12) {
        GroupTag(name: "work")
        TaskCard(
            task: TaskRecord(
                id: "1",
                title: "work(ui): fix layout",
                body: "Notes for the layout pass."
            )
        )
        LinkCard(title: "Readme", systemImage: "doc.text.fill", detail: "2")
    }
    .padding()
    .background(TohruBackground())
}
