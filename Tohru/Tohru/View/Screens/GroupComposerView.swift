//
//  GroupComposerView.swift
//  Tohru
//
//  The New group sheet: a name and an optional colour. Creating a group ends
//  here; it never opens task capture, because filing structure and tasks are
//  independent.
//

import SwiftUI

/// The New group sheet: a name and an optional colour.
struct GroupComposerView: View {
    @Environment(TaskStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var color: GroupColor?
    @State private var message: String?
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Group name", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($nameFocused)
                        .onSubmit(create)
                        .onChange(of: name) { _, _ in
                            message = nil
                        }
                } header: {
                    Text("New group")
                } footer: {
                    Text("A group is the name tasks are filed under, like “work” or “home”. You can create it now and file tasks later.")
                }

                Section {
                    GroupColorPicker(selection: $color)
                } header: {
                    Text("Color")
                } footer: {
                    Text("Automatic follows the group name. A chosen color appears on the board, in group tags and in this list.")
                }

                if let message {
                    Section {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(Palette.red)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(TohruBackground())
            .tint(Palette.accent)
            .navigationTitle("New group")
            .toolbarTitleDisplayMode(.inline)
            .tohruNavigationBar()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") { create() }
                        .disabled(trimmedName.isEmpty)
                }
            }
            .onAppear { nameFocused = true }
        }
        .interactiveDismissDisabled(!trimmedName.isEmpty)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func create() {
        guard !trimmedName.isEmpty else { return }
        guard store.createGroup(trimmedName, color: color) != nil else {
            message = "That name is already a group, is a note prefix, or cannot be used as a group name."
            return
        }
        dismiss()
    }
}

#Preview {
    GroupComposerView()
        .environment(TaskStore(persistence: MemoryPersistence(), seedDemo: false))
        .environment(ThemeStore.shared)
}
