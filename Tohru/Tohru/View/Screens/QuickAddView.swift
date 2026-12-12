//
//  QuickAddView.swift
//  Tohru
//
//  Capture first: a title is enough. Group and topic can be typed in the title
//  as "group(topic): text", filled in explicitly below, or added later in the
//  detail editor.
//

import SwiftUI

struct QuickAddView: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var bodyText = ""
    @State private var groupText = ""
    @State private var topicText = ""
    @State private var added = 0
    @FocusState private var titleFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What needs doing?", text: $title, axis: .vertical)
                        .focused($titleFocused)
                        .lineLimit(1...4)
                }

                Section("Description") {
                    TextEditor(text: $bodyText)
                        .frame(minHeight: 140)
                        .font(.body)
                }

                Section {
                    TextField("Group", text: $groupText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Topic", text: $topicText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Group and topic")
                } footer: {
                    Text("Tasks are filed under a group, then a topic inside it. You can also type them in the title, like “work(ui): fix layout”.")
                }

                if let parsed = parsePreview {
                    Section("Will be filed as") {
                        LabeledContent("Group", value: parsed.prefix ?? "Inbox")
                        if let topic = parsed.topic {
                            LabeledContent("Topic", value: topic)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(TohruBackground())
            .scrollDismissesKeyboard(.interactively)
            .tint(Palette.accent)
            .navigationTitle("New task")
            .toolbarTitleDisplayMode(.inline)
            .tohruNavigationBar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { add() }
                        .disabled(filedTitle.isEmpty)
                }
            }
            .onAppear { titleFocused = true }
        }
        // Swiping down would lose a half-typed task; the Cancel button and
        // saving stay available, an empty composer dismisses freely.
        .interactiveDismissDisabled(hasContent)
        .tohruFeedback(.success, trigger: added)
    }

    private var hasContent: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !bodyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !groupText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !topicText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var parsedTitle: ParsedTitle {
        TaskParser.parseEditable(
            title.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    /// The filing fields win over a prefix typed into the title; the title
    /// body is what remains after any typed prefix is stripped.
    private var effectiveGroup: String? {
        let typed = groupText.trimmingCharacters(in: .whitespacesAndNewlines)
        return typed.isEmpty ? parsedTitle.prefix : typed
    }

    private var effectiveTopic: String? {
        let typed = topicText.trimmingCharacters(in: .whitespacesAndNewlines)
        return typed.isEmpty ? parsedTitle.topic : typed
    }

    private var filedTitle: String {
        TaskParser.format(effectiveGroup, effectiveTopic, parsedTitle.body)
    }

    private var parsePreview: ParsedTitle? {
        guard !filedTitle.isEmpty else { return nil }
        let parsed = TaskParser.parseEditable(filedTitle)
        return parsed.prefix == nil && parsed.topic == nil ? nil : parsed
    }

    private func add() {
        guard store.create(title: filedTitle, body: bodyText) != nil else { return }
        added += 1
        dismiss()
    }
}

#Preview {
    QuickAddView()
        .environment(TaskStore(persistence: MemoryPersistence(), seedDemo: false))
        .environment(ThemeStore.shared)
}
