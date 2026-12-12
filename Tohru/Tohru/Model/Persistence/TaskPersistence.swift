//
//  TaskPersistence.swift
//  Tohru
//
//  Storage boundary. The store owns `[TaskRecord]` in memory and writes the
//  whole set through this protocol, so the domain stays free of SwiftData and
//  the logic can be tested against `MemoryPersistence`.
//

import Foundation
import SwiftData

@MainActor
protocol TaskPersistence: AnyObject {
    func load() throws -> [TaskRecord]
    func save(_ tasks: [TaskRecord]) throws
}

/// In-memory implementation, used by tests and previews.
@MainActor
final class MemoryPersistence: TaskPersistence {
    private var tasks: [TaskRecord]

    init(_ tasks: [TaskRecord] = []) {
        self.tasks = tasks
    }

    func load() throws -> [TaskRecord] {
        tasks
    }

    func save(_ tasks: [TaskRecord]) throws {
        self.tasks = tasks
    }
}
