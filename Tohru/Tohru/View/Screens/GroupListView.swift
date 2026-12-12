//
//  GroupListView.swift
//  Tohru
//
//  Creates and lists filing groups. A group that holds tasks exists through its
//  title prefixes; this screen adds empty groups too, so the filing structure
//  can be laid out before the first task lands in it.
//

import SwiftUI

struct GroupListView: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    /// Sheets need an explicit way out; a pushed screen already has Back.
    var showsDoneButton = false

    @State private var name = ""
    @State private var message: String? = nil
    @FocusState private var nameFocused: Bool

    init(showsDoneButton: Bool = false) {
        self.showsDoneButton = showsDoneButton
    }

    var body: some View {
        Form {
            Section {
                TextField("Group name", text: $name)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($nameFocused)
                    .onSubmit(add)

                Button("Create group") {
                    add()
                }
                .disabled(trimmedName.isEmpty)
            } header: {
                Text("New group")
            } footer: {
                Text("A group is the name tasks are filed under, like “work” or “home”. You can create it now and file tasks later.")
            }

            if let message {
                Section {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(Palette.red)
                }
            }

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
            if showsDoneButton {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear {
            if showsDoneButton {
                nameFocused = true
            }
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func groupRow(_ group: String) -> some View {
        let count = store.taskCount(inGroup: group)
        return HStack {
            Label(group, systemImage: "folder")
                .lineLimit(1)

            Spacer(minLength: 8)

            Text(count == 0 ? "Empty" : "\(count)")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(Palette.muted)
        }
        .swipeActions(edge: .trailing) {
            if count == 0 && store.groups.contains(group) {
                Button("Delete", role: .destructive) {
                    store.deleteGroup(group)
                }
            }
        }
    }

    private func add() {
        guard !trimmedName.isEmpty else { return }
        if store.createGroup(trimmedName) != nil {
            name = ""
            message = nil
            nameFocused = true
        } else {
            message = "That name is already a group, is a note prefix, or cannot be used as a group name."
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
