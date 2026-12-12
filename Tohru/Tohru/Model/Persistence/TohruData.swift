//
//  TohruData.swift
//  Tohru
//
//  One SwiftData container shared by the app and its App Intents. Creating a
//  second container over the same store can contend for the file lock, so both
//  entry points go through this.
//

import Foundation
import SwiftData

@MainActor
enum TohruData {
    static let container: ModelContainer? = try? ModelContainer(for: TohruTask.self)
}
