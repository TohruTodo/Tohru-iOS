//
//  AddTaskIntent.swift
//  Tohru
//
//  Native capture from Shortcuts, Siri and Spotlight. The intent writes
//  directly through SwiftData, so it also works when the app is not running.
//

import AppIntents
import Foundation
import SwiftData

struct AddTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Task"
    static let description = IntentDescription(
        "Capture a task in Tohru without opening the app."
    )
    static let openAppWhenRun = false

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$taskTitle)")
    }

    @Parameter(title: "Title", requestValueDialog: "What needs doing?")
    var taskTitle: String

    init() {}

    init(taskTitle: String) {
        self.taskTitle = taskTitle
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let trimmed = taskTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw $taskTitle.needsValueError("What needs doing?")
        }

        guard let container = TohruData.container else {
            throw StoreUnavailableError()
        }
        let context = ModelContext(container)

        let defaults = UserDefaults.standard
        TaskParser.configureInbox(
            TaskSettings.parseList(
                defaults.string(forKey: "inbox-prefixes") ?? TaskSettings.defaultInbox
            )
        )

        let parsed = TaskParser.parse(trimmed)
        let title = TaskParser.format(parsed.prefix, parsed.topic, parsed.body)
        let now = TaskRecord.now()
        let record = TaskRecord(
            id: TaskFile.newId(now: now),
            title: title,
            created: now,
            updated: now
        )

        context.insert(TohruTask(record))
        try context.save()

        // Keep the widget's projection in step even if the app never launches.
        if let tasks = try? context.fetch(FetchDescriptor<TohruTask>()).map(\.record) {
            let open = tasks.filter { !$0.done && !$0.archived }
            WidgetSnapshotStore.publish(
                WidgetSnapshot(
                    open: open.count,
                    done: tasks.filter(\.done).count,
                    titles: open
                        .sorted { $0.updated > $1.updated }
                        .prefix(5)
                        .map { $0.parsed.body }
                )
            )
        }

        return .result(dialog: "Added \(parsed.body)")
    }
}

struct TohruShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTaskIntent(),
            phrases: [
                "Add a task to \(.applicationName)",
                "Capture a task in \(.applicationName)",
            ],
            shortTitle: "Add Task",
            systemImageName: "checklist"
        )
    }
}

private struct StoreUnavailableError: LocalizedError {
    var errorDescription: String? {
        "Tohru's library could not be opened."
    }
}
