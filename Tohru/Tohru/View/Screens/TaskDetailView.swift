//
//  TaskDetailView.swift
//  Tohru
//
//  Read-first task view with group and topic tags, then an editor for the
//  title, folder names and Markdown body. Uses native search for find, a
//  native menu for actions, and selectable Markdown text.
//

import SwiftUI

struct TaskDetailView: View {
    let task: TaskRecord

    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var title: String
    @State private var bodyText: String
    @State private var group: String
    @State private var topic: String
    @State private var preview = true
    @State private var showingOutline = false
    @State private var findText = ""
    @State private var findMatches = 0
    @State private var scrollTarget: Int?
    @State private var selectionFeedback = 0
    @State private var impactFeedback = 0
    @FocusState private var titleFocused: Bool

    init(task: TaskRecord) {
        self.task = task
        _title = State(initialValue: task.parsed.body)
        _bodyText = State(initialValue: task.body)
        _group = State(initialValue: task.parsed.prefix ?? "")
        _topic = State(initialValue: task.parsed.topic ?? "")
    }

    var body: some View {
        Group {
            if preview {
                previewBody
            } else {
                editorBody
            }
        }
        .navigationTitle(preview ? "Task" : "Edit")
        .toolbarTitleDisplayMode(.inline)
        .tohruNavigationBar()
        .searchable(text: $findText, placement: .toolbar, prompt: "Find in task")
        .onSubmit(of: .search) { runFind() }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Close") {
                    dismiss()
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingOutline = true
                    } label: {
                        Label("Outline", systemImage: "list.bullet.indent")
                    }
                    Button {
                        store.update(id: task.id, done: !task.done)
                        impactFeedback += 1
                    } label: {
                        Label(task.done ? "Mark open" : "Mark done", systemImage: "checkmark.circle")
                    }
                    Button {
                        store.update(id: task.id, archived: true)
                        dismiss()
                    } label: {
                        Label("Archive", systemImage: "archivebox")
                    }
                    ShareLink(item: TaskCopy.format([task])) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Actions")

                if preview {
                    Button {
                        preview = false
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .accessibilityLabel("Edit")
                } else {
                    Button("Save") {
                        save()
                        preview = true
                        selectionFeedback += 1
                    }
                }
            }
        }
        .sheet(isPresented: $showingOutline) {
            NavigationStack {
                OutlineView(markdown: bodyText) { line in
                    showingOutline = false
                    preview = true
                    scrollTarget = line
                }
            }
            .presentationDragIndicator(.visible)
            .presentationBackground(Palette.canvas)
        }
        .onDisappear { save() }
        .onChange(of: preview) { _, editing in
            if editing {
                titleFocused = true
            }
        }
        .tohruFeedback(.selection, trigger: selectionFeedback)
        .tohruFeedback(.impact(weight: .light), trigger: impactFeedback)
    }

    // MARK: - Read view

    private var previewBody: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        if !group.isEmpty {
                            GroupTag(
                                name: group,
                                tint: Palette.group(
                                    group,
                                    color: store.groupColor(for: group)
                                )
                            )
                        }
                        if !topic.isEmpty {
                            GroupTag(name: topic)
                        }
                    }

                    Text(title)
                        .font(.largeTitle)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(metaLine)
                        .font(.subheadline)
                        .foregroundStyle(Palette.muted)

                    if !findText.isEmpty {
                        Text(findMatches == 1 ? "1 match" : "\(findMatches) matches")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Palette.accent)
                            .contentTransition(.numericText())
                    }

                    if bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("No description yet.")
                            .font(.subheadline)
                            .foregroundStyle(Palette.muted)
                            .padding(.top, 8)
                    } else {
                        MarkdownView(markdown: bodyText) { line in
                            bodyText = MarkdownDocument.toggleCheckbox(bodyText, at: line)
                            save()
                            impactFeedback += 1
                        }
                        .padding(.top, 4)
                        .textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
            .background(TohruBackground())
            .onChange(of: scrollTarget) { _, target in
                guard let target else { return }
                withAnimation(.snappy) {
                    proxy.scrollTo(target, anchor: .top)
                }
            }
        }
    }

    private var metaLine: String {
        let date = task.createdDate.formatted(date: .abbreviated, time: .shortened)
        return "\(date) · \(bodyText.count) characters"
    }

    // MARK: - Editor

    private var editorBody: some View {
        Form {
            Section {
                TextField("Title", text: $title, axis: .vertical)
                    .focused($titleFocused)
                    .lineLimit(1...4)
            }

            Section("Group and topic") {
                TextField("Group", text: $group)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Topic", text: $topic)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            Section("Description") {
                TextEditor(text: $bodyText)
                    .frame(minHeight: 260)
                    .font(.body)
            }

            Section {
                Button {
                    bodyText = MarkdownDocument.toggleCheckbox(bodyText, at: nextUncheckedLine() ?? 0)
                } label: {
                    Label("Toggle first checklist item", systemImage: "checklist")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(TohruBackground())
        .tint(Palette.accent)
    }

    private func nextUncheckedLine() -> Int? {
        MarkdownDocument.checkboxes(bodyText).first { !$0.checked }?.line
    }

    // MARK: - Actions

    private func runFind() {
        let ranges = TextSearch.find(bodyText, query: findText, options: SearchOptions())
        findMatches = ranges.count
        if let first = ranges.first {
            preview = true
            scrollTarget = MarkdownDocument.lineAt(bodyText, offset: first.location)
        }
    }

    private func save() {
        let composed = TaskParser.format(
            group.isEmpty ? nil : group,
            topic.isEmpty ? nil : topic,
            title
        )
        guard !composed.isEmpty else { return }

        // Only write when the draft differs, so opening a task and closing it
        // does not bump `updated` or create an empty history commit.
        let loaded = store.tasks.first { $0.id == task.id } ?? task
        guard TaskEditor.needsSave(loaded, title: composed, body: bodyText) else { return }
        store.update(id: task.id, title: composed, body: bodyText)
    }
}

private struct OutlineView: View {
    let markdown: String
    let onSelect: (Int) -> Void

    @Environment(\.dismiss) private var dismiss

    private var headings: [MarkdownHeading] {
        MarkdownDocument.headings(markdown)
    }

    var body: some View {
        List {
            if headings.isEmpty {
                ContentUnavailableView(
                    "No headings",
                    systemImage: "text.line.first.and.arrowtriangle.forward",
                    description: Text("Start a line with # to add one.")
                )
            }
            ForEach(Array(headings.enumerated()), id: \.offset) { _, heading in
                Button {
                    onSelect(heading.line)
                    dismiss()
                } label: {
                    HStack(spacing: 8) {
                        Text("#")
                            .font(.caption.monospaced())
                            .foregroundStyle(Palette.muted)
                        Text(heading.text)
                            .font(heading.depth == 1 ? .headline : .body)
                            .foregroundStyle(Palette.ink)
                    }
                }
                .padding(.leading, CGFloat(max(heading.depth - 1, 0)) * 14)
            }
        }
        .scrollContentBackground(.hidden)
        .background(TohruBackground())
        .navigationTitle("Outline")
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Close") { dismiss() }
            }
        }
    }
}
