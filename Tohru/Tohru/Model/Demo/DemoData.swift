//
//  DemoData.swift
//  Tohru
//
//  Content for a first-run demo: two groups, "work" and "account", with
//  topics, markdown descriptions, checklists, done tasks and an archived task.
//  Seeded once on an empty install, and reloadable from Settings.
//

import Foundation

enum DemoData {
    /// Newest first, so the board opens on the most recent work.
    static func tasks(now: Int64 = TaskRecord.now()) -> [TaskRecord] {
        var result: [TaskRecord] = []

        func add(
            _ id: String,
            _ title: String,
            minutesAgo: Int64,
            body: String = "",
            done: Bool = false,
            archived: Bool = false,
            editedMinutesAgo: Int64? = nil
        ) {
            let created = now - minutesAgo * 60_000
            let updated = now - (editedMinutesAgo ?? minutesAgo) * 60_000
            result.append(
                TaskRecord(
                    id: id,
                    title: title,
                    done: done,
                    archived: archived,
                    created: created,
                    updated: updated,
                    body: body
                )
            )
        }

        add(
            "1740000000000-0001",
            "work(reports): Weekly report",
            minutesAgo: 12,
            body: """
            # This week

            - [x] Ship the settings screen
            - [x] Review the import path
            - [ ] Write up the sync notes
            - [ ] Send Friday summary

            ## Numbers

            - Tasks closed: 14
            - Tasks opened: 9

            Notes live in `docs/guide.md`.
            """
        )

        add(
            "1740000000000-0002",
            "work(meetings): Prepare demo",
            minutesAgo: 48,
            body: """
            Walk through:

            1. Capture a task from the board
            2. Group it as `work(reports):`
            3. Show the markdown preview

            > Keep it under ten minutes.
            """
        )

        add(
            "1740000000000-0003",
            "work(meetings): 1:1 with An",
            minutesAgo: 90,
            body: "Agenda\n\n- Blocked work\n- Next quarter\n- Anything else"
        )

        add(
            "1740000000000-0004",
            "work: Reply to invoice email",
            minutesAgo: 150
        )

        add(
            "1740000000000-0005",
            "account(billing): Update card details",
            minutesAgo: 210,
            body: "The old card expires this month."
        )

        add(
            "1740000000000-0006",
            "account(access): Rotate development credentials",
            minutesAgo: 260,
            body: """
            - [ ] Revoke the old token
            - [x] Create the new token
            - [ ] Update CI secrets
            """
        )

        add(
            "1740000000000-0007",
            "account: Store two-factor backup codes",
            minutesAgo: 320
        )

        add(
            "1740000000000-0008",
            "Buy coffee beans",
            minutesAgo: 380
        )

        add(
            "1740000000000-0009",
            "Book dentist appointment",
            minutesAgo: 420
        )

        add(
            "1740000000000-0010",
            "work(reports): Send Q4 numbers",
            minutesAgo: 1_500,
            body: "Done last week.",
            done: true,
            editedMinutesAgo: 600
        )

        add(
            "1740000000000-0011",
            "account(billing): Pay hosting invoice",
            minutesAgo: 2_000,
            done: true
        )

        add(
            "1740000000000-0012",
            "account: Cancel old trial account",
            minutesAgo: 5_000,
            body: "Trial ended; kept for reference.",
            done: true,
            archived: true
        )

        return result
    }

    static func readmes() -> [ReadmeDoc] {
        [
            ReadmeDoc(
                segments: ["work"],
                body: """
                # Work

                Weekly cadence: reports on Friday, planning on Monday.
                Anything without a topic lands in this folder.
                """
            ),
            ReadmeDoc(
                segments: ["account"],
                body: """
                # Account

                Billing, access and credentials. Keep secrets out of task bodies.
                """
            ),
        ]
    }

    /// Prefixes that should not appear in the demo when filing is configured.
    static let groups = ["work", "account"]
}
