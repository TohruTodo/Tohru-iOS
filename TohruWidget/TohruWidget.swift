//
//  TohruWidget.swift
//  TohruWidget
//
//  Home Screen widget: open count, done count and the five most recently
//  touched open tasks. Reads the snapshot the app publishes into the App
//  Group; the widget cannot open the app's SwiftData container.
//
//  This file lives outside the app target on purpose: it declares @main for the
//  extension and must not be compiled into the app. See README.md.
//

import WidgetKit
import SwiftUI

struct TohruEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct TohruProvider: TimelineProvider {
    func placeholder(in context: Context) -> TohruEntry {
        TohruEntry(
            date: Date(),
            snapshot: WidgetSnapshot(open: 3, done: 1, titles: ["Fix layout", "Buy milk", "Review PR"])
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (TohruEntry) -> Void) {
        completion(TohruEntry(date: Date(), snapshot: WidgetSnapshotStore.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TohruEntry>) -> Void) {
        let entry = TohruEntry(date: Date(), snapshot: WidgetSnapshotStore.read())
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct TohruWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TohruEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(entry.snapshot.open)")
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                Text("open")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Image(systemName: "checklist")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if family != .systemSmall {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(entry.snapshot.titles.prefix(3), id: \.self) { title in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(.secondary)
                                .frame(width: 4, height: 4)
                            Text(title)
                                .font(.caption)
                                .lineLimit(1)
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            Text("\(entry.snapshot.done) done")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct TohruWidget: Widget {
    let kind = "TohruWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TohruProvider()) { entry in
            TohruWidgetView(entry: entry)
        }
        .configurationDisplayName("Tohru")
        .description("Open tasks and the next few things to do.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct TohruWidgetBundle: WidgetBundle {
    var body: some Widget {
        TohruWidget()
    }
}
