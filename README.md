# Tohru

A native iOS task board built around a `group(topic): text` title grammar.
Tasks are filed under groups and topics, rendered as a collapsible tree with
drag-to-reorder, multi-select, archive, and a local Git-backed version
history. SwiftData is the source of truth; a Markdown Git repository on the
device mirrors every save.

Independent Swift implementation — the Android app is a behavioural
reference, not a code source. See [docs/plan.md](docs/plan.md) for the full
decisions and history.

## Title grammar

```text
work(ui): fix the layout        → group "work", topic "ui"
home: buy milk                  → group "home"
call the bank                   → untagged (inbox)
```

Group names use `_` for a literal space (`my_work:` files under "my work").
Groups can also be created empty, ahead of their first task, from the
**Groups** screen (Board menu, Manage menu, or Settings → Filing).

## Features

- **Board** — native list of the group/topic tree, Done section at the
  bottom, swipe actions, context menus, drag-and-drop manual order,
  pull-to-refresh, and multi-select with a native bottom toolbar.
- **Capture** — Quick Add sheet (title, description, explicit group/topic
  fields), plus the `AddTaskIntent` App Intent for Shortcuts, Siri, and
  Spotlight. Writes go through the shared SwiftData container, so capture
  works while the app is closed.
- **Detail editor** — Markdown body editing with preview, per-task find,
  completion and archive toggles.
- **Manage** — version-history panel (commit, browse history, export/import),
  library counters, folder notes, archive, and a two-column task grid.
- **Search** — a separated search tab in the tab bar; leaving the tab clears
  the query so other tabs are never silently filtered.
- **Settings** — six colour palettes (cream, stone, sage, mist, lavender,
  rose) over light/dark/black appearance, haptics toggle, inbox/note filing
  prefixes, settings backup export/restore, diagnostics export, demo
  content, and delete-all.
- **Version history** — a local Git repository written by a hand-rolled,
  dependency-free engine (objects, trees, commits, index v2). No network
  transport exists; nothing is fetched or pushed.
- **Import/export** — best-effort migration to and from a Tohru repository
  directory (Markdown under `tasks/`, plus `_order.json`).

## Requirements

- Xcode 27 or later (only it reads the JSON project format, `project.xcproj`)
- iOS 27.0 or later, Swift 6 language mode
- No third-party dependencies — system frameworks only

## Build and run

1. Open `Tohru/Tohru.xcodeproj`.
2. Select the **Tohru** scheme and a simulator or device. Signing is
   automatic; the team and bundle identifier (`io.github.tohrutodo.tohru`)
   are provisional.
3. Build (**⌘B**), run (**⌘R**), or test (**⌘U**, target `TohruTests`).

The unit suites (`TohruTests`, Swift Testing, ~180 cases) cover the title
grammar, tree building, filters and ordering, the Git engine, import/export,
settings backup, and `TaskStore` behaviour, using in-memory persistence.

## CI

`.github/workflows/ci.yml` builds the **Tohru** scheme and runs `TohruTests` on
an iOS 27 simulator, unsigned and without secrets. It uses the GitHub-hosted
`xcode-27` image, which provides Xcode 27.2 and iOS 27 simulators. Set the
repository variable `MACOS_RUNNER` to a self-hosted runner label to override
it. The workflow also fails on warnings.

The repository uses SHA-256 object IDs, so the workflow sets
`init.defaultObjectFormat=sha256` before `actions/checkout` runs. Without it,
checkout asks GitHub for the commit in a SHA-1 namespace and fails with
`couldn't find remote ref`.

## Releases

Push a tag matching `v*`, for example:

```sh
git tag v1.0.0
git push origin v1.0.0
```

CI runs the unit tests, then builds the Release app and creates a GitHub Release
with generated notes, an **unsigned** `.ipa` and a `SHA256SUMS` file. Tags with
a suffix such as `v1.0.0-beta.1` become prereleases. The numeric tag becomes
`MARKETING_VERSION`; the workflow run number becomes `CURRENT_PROJECT_VERSION`.

The IPA is not signed. Sign it with Xcode, AltStore or Sideloadly before
installing it on a device. Release signing and TestFlight are not configured
yet.

## Project layout

Model–view–controller plus a service layer, one concern per file:

```text
Tohru/Tohru/
  App/                 TohruApp (@main) and RootView (TabView shell)
  Controller/          TaskStore — the single mutation point
  Model/Domain/        pure rules: TaskParser, TaskTree, TaskOrder, …
  Model/Persistence/   TaskPersistence protocol, SwiftData store, widget snapshot
  Model/Markdown/      block and inline parsing
  Model/Search/        text search
  Model/Backup/        SettingsBackup (Codable)
  Model/Demo/          first-run sample content
  View/Screens/        board, detail, quick add, groups, manage, archive,
                       history, readme list, settings, Git panel
  View/Support/        Theme (palettes, Palette tokens) and shared components
  Service/Git/         local Git writer (zlib framing, objects, index v2)
  Service/ImportExport/ repository import and export
  Service/Diagnostics/ plain-text support report
  Service/Intents/     AddTaskIntent
TohruWidget/           widget source (outside the app target; see its README)
docs/plan.md           product doc: decisions, phases, sync, verification status
AGENTS.md              working agreement for contributors and coding agents
```

New files under `Tohru/Tohru/` join the app target automatically (folder
references); do not hand-edit the project file's structure.

## How data works

- **SwiftData is the source of truth.** `TaskStore` caches `[TaskRecord]` in
  memory and writes the whole set through `TaskPersistence`. The schema is
  kept CloudKit-compatible (defaulted attributes, no unique constraints).
- **The Git repository is a derived mirror.** Default location is
  `Application Support/repo`. It is committed on every save and never read
  back as truth.
- **UserDefaults** holds small state: manual order (`manual-order`),
  collapsed sections, explicit empty `groups`, theme keys, and filing
  prefixes. These keys are a compatibility surface — add, don't rename.
- **Widget snapshot** — `TaskStore` publishes open/done counts and recent
  titles to the App Group `group.io.github.tohrutodo.tohru`.

## Status

Working: board, detail editor, quick add, groups, manage, archive, history,
readme notes, settings, theming, the search tab, import/export, local Git
version history, demo content, settings backup, diagnostics, App Intents
capture, and the shared SwiftData container.

Not built or not wired yet:

- CloudKit sync (schema is ready; sync is not enabled)
- Remote Git transport: fetch, pull, and push are absent; the repository
  is local
- The widget target and its App Group entitlement — see
  [TohruWidget/README.md](TohruWidget/README.md)
- ZIP export and EN/VI localization
- A Control Center control (needs the widget extension target)

Bundle identifier, icon, and signing identity are provisional and need
their own review before distribution.
