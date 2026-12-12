//
//  SwiftDataPersistence.swift
//  Tohru
//
//  SwiftData implementation of the storage boundary.
//

import Foundation
import SwiftData

/// SwiftData implementation. Diffs by id instead of rewriting every row.
@MainActor
final class SwiftDataPersistence: TaskPersistence {
    private let context: ModelContext

    init(container: ModelContainer) {
        context = ModelContext(container)
    }

    func load() throws -> [TaskRecord] {
        try context.fetch(FetchDescriptor<TohruTask>()).map(\.record)
    }

    func save(_ tasks: [TaskRecord]) throws {
        let stored = try context.fetch(FetchDescriptor<TohruTask>())
        var byID: [String: TohruTask] = [:]
        for item in stored { byID[item.id] = item }

        for record in tasks {
            if let existing = byID.removeValue(forKey: record.id) {
                existing.apply(record)
            } else {
                context.insert(TohruTask(record))
            }
        }
        for orphan in byID.values {
            context.delete(orphan)
        }

        if context.hasChanges {
            try context.save()
        }
    }
}
