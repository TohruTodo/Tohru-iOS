# Tohru iOS — app plan

Native iOS app, 27.0+, Swift 6 language mode (Swift 6.4 toolchain), SwiftData.

**Premise.** This is not a port. iOS is an independent implementation that
chooses its own storage and sync model. The Android app is a reference for
product behaviour and UI patterns only; its on-disk format is not a constraint,
and byte-level interop is not a goal. The Tohru file format survives in exactly
one place: an optional importer and exporter.

This supersedes `archive/port-plan-conformance.md`, which assumed the opposite.

---

## Current state

Written: 5,900 lines of app code, 1,900 lines of tests (180 cases), and a
101-line widget.

| Layer | Files | Verified here |
| --- | --- | --- |
| Format (`Model/Domain/`) — text rules, title grammar, path layout, order file, tree, filters, sorting, selection, copy, stats, editor, drag maths, readme notes, collapse | 16 files, 2,101 lines | yes — compiles against the iOS SDK in Swift 5 and 6; 340 assertions pass natively |
| Git (`Service/Git/`) — zlib framing, object store, index v2, repository, commits, log, branches, version-control adapter | 6 files, 852 lines | yes — 25 assertions, cross-checked with `git fsck --strict`, `git status`, `git log`, `git ls-files` |
| Markdown (`Model/Markdown/`) | 332 lines | yes |
| Search (`Model/Search/`) | 64 lines | yes |
| Import/export (`Service/ImportExport/`) | 186 lines | yes |
| Persistence (`Model/Persistence/`) — storage boundary, memory and SwiftData implementations, widget snapshot | 191 lines | protocol, memory impl and snapshot yes; SwiftData impl unverifiable here |
| Controller (`Controller/`) — `TaskStore`, undo, manual order, bulk changes, version-control mirror | 375 lines | yes — 23 assertions through the real engine |
| UI (`View/Screens/`, `View/Support/`, `App/`) — board with drag reorder and multi-select, detail, quick add, manage, settings, history, markdown view, theme | 1,308 lines | compiles; not run |
| Widget (`TohruWidget/`) — WidgetKit entry, provider, view | 101 lines | typechecks; target must be added in Xcode, see `TohruWidget/README.md` |
| Demo, backup and diagnostics (`Model/Demo/`, `Model/Backup/`, `Service/Diagnostics/`) — first-run demo content, settings backup, diagnostics report | 340 lines | yes — 12 assertions |

**Verification status.** The app and its test target compile with Xcode under
Swift 6 language mode, with no warnings, for `generic/platform=iOS`. All 180
tests pass when the non-UI sources are built as a SwiftPM package and run on
macOS. The UI compiles but has not been exercised at runtime: this environment
has no working simulator, so layout, gesture and persistence behaviour still
need a first run in Xcode. Builds and tests are run by the maintainer in Xcode;
see `AGENTS.md`.

**Git engine scope.** The engine writes the repository locally: objects, trees,
commits, refs and an index v2 that keeps `git status` clean. Fetch, pull and
push are not implemented — they need a smart-HTTP or SSH transport, and libgit2
is the practical dependency behind `VersionControl`. The repository is a
derived Markdown mirror of the SwiftData store; SwiftData remains the source of
truth.

**Deliberate deviations from §3.** The title keeps the `group(topic): text`
grammar rather than separate columns, so the board, importer and exporter share
one representation. Manual order stays in `_order.json` (via `UserDefaults`)
instead of a `sortIndex` column. The repository is written from the store on
every save, so the files are a mirror rather than the source of truth.

**Ported, no gestures.** Version history, demo content, settings backup, the
diagnostics report, and inbox/note filing prefixes. Gesture work is delegated
to SwiftUI: native swipe actions, context menus, drag and drop, and sensory
feedback.

**Not built.** Remote sync, a Control Center control (needs a widget-extension
target), ZIP export, and the 319 EN/VI strings.

---

## Native API pass

The UI keeps the cream-and-olive palette, card shapes and 14 / 3 spacing, but
the chrome is Apple-native rather than Android-shaped.

| Area | Native API |
| --- | --- |
| Observation | `@Observable`, `@Bindable`, `.environment(_:)` |
| Theming | six `ThemePreset` palettes (cream, stone, sage, mist, lavender, rose) read through an `@Observable` `ThemeStore`, with light / dark / black appearance |
| Navigation | `TabView` + `Tab` (iOS 18), `NavigationStack`, `.toolbar(.hidden, for: .tabBar)` |
| Search | a separated search tab (`TabRole.search`) whose field expands in the tab bar, plus `.searchable` find on history and task detail |
| Empty states | `ContentUnavailableView` and `ContentUnavailableView.search` |
| Sheets | `.sheet`, `.presentationDetents`, `.presentationDragIndicator` |
| Sharing | `ShareLink` (the custom `UIActivityViewController` wrapper is gone) |
| Feedback | `.sensoryFeedback` behind the Settings haptics toggle |
| Editing | `TextEditor`, `TextField(axis:)`, `.textSelection`, `.searchable` find |
| Capture | `AppIntent` + `AppShortcutsProvider` for Shortcuts, Siri and Spotlight |
| Chrome | native tab bar, navigation bar, toolbar menus, swipe actions and context menus |
| Controls | `Button` + SF Symbols for completion, `.bordered` buttons for Git actions, `Divider` rules, native bottom toolbar for multi-select |
| Type | SF text styles throughout; no custom typefaces and no fixed font sizes |

The floating add button became a toolbar `+`; the custom bottom bar became the
system tab bar; the custom search pills became `.searchable`; the custom share
sheet became `ShareLink`. Palette, cards and the board hierarchy are unchanged;
type stays SF and now follows Dynamic Type.

Task search sits in the tab bar as a separated search tab (`TabRole.search`,
iOS 18+). Tapping it selects the tab and expands the search field in place of
the tab items (`tabViewSearchActivation(.searchTabSelection)`, iOS 26+); the
results are the board filtered by the query. Leaving the tab clears the query,
so the other tabs never carry a hidden filter. History and task detail keep
their own toolbar find fields.

Colour themes live in Settings → Appearance as a grid of live swatches. Each
preset defines a light and a dark value for every token, so the selected palette
survives an appearance change. The default stays Cream; Stone is the neutral,
less-yellow alternative. The choice is stored under `theme-preset`, included in
the settings backup and shown in diagnostics.

Hand-drawn controls were replaced with system equivalents: `checkmark.circle`
symbol buttons for completion, a native bottom toolbar for multi-select (the tab
bar hides while it is open), `Divider` for rules, bordered buttons for the Git
actions, tinted capsule group tags, and Dynamic Type text styles instead of
fixed font sizes. No custom typefaces are used; every glyph is SF.

Settings is its own tab. Main screens use `toolbarTitleDisplayMode(.large)`
(large at rest, collapsing on scroll); presented forms stay inline. Deletes ask
first through a shared confirmation dialog whose Delete button is destructive
(red), including multi-select, swipe, context-menu and archive deletes.

Groups are created directly from Board → New group or Manage → New group, which
open the New group sheet without showing the group list first; the list screen
(Board menu, Manage menu, Settings → Filing) is pushed, and its + opens the same
sheet. Creating a group only creates the group; it never opens task capture.
Each group can carry a colour chosen from the palette and stored under
`group-colors` (included in the settings backup); without one the automatic
name-derived tint applies. A group with tasks is still derived from the title
prefixes; the created ones are empty groups stored under `groups`, so the
filing structure can exist before the first task. Quick Add has explicit Group
and Topic fields, and cannot be swipe-dismissed while it holds typed content.

---

## 0. Decision: storage and sync

Two independent axes.

| | Truth: SwiftData | Truth: files |
| --- | --- | --- |
| Sync: CloudKit | **chosen** | two sources of truth |
| Sync: git | commits an export; commits stop meaning anything | the Android design (rejected) |
| Sync: none in 1.0 | simplest start | local-only, external editors |

Chosen: **SwiftData is the source of truth; task body is a Markdown string
field; CloudKit-ready schema; file import/export as migration and escape hatch;
CloudKit sync enabled in 1.1, not 1.0.**

Reasons:

- SwiftData brings queries, observation, `@Model` migrations and a CloudKit
  bridge for free. It removes libgit2, the format contract and the conflict
  machinery — the three hardest parts of the Android app.
- Keeping the body as Markdown preserves the editor experience and makes
  export trivial, without making the filesystem authoritative.
- Designing the schema for CloudKit on day one is free; retrofitting it is not.

Constraint to honour from the first commit: **CloudKit-compatible SwiftData**.
All attributes optional or defaulted, relationships optional, no
`@Attribute(.unique)`, one container, no unsupported types. Enabling sync later
must be additive.

Alternative, if CloudKit is unwanted: keep the same model and add a
user-chosen sync transport later. The schema does not change.

---

## 1. What this costs

Adopting (b) means the product guidelines conflict with this app. They are
org-level documents (`Tohru-docs`, CC BY-SA 4.0), and they state:

- §2.4 "Do not depend on a proprietary database to interpret task content."
- §2.5 "Do not lock data into a private format."
- §2.6 "Application Is a View Over User-Owned Files."
- §8 data ownership ranks above every other consideration.

Two honest resolutions, pick one before P1:

1. **Scope the guidelines** — declare that file ownership describes the
   Android build and update the docs accordingly.
2. **Accept two products** — iOS is a distinct app under the same name, with
   different guarantees, documented as such.

Do not leave the docs claiming something the iOS app does not do. The
importer/exporter in P7 is the mitigation that keeps the claim partially true.

---

## 2. What disappears

Versus a conformance implementation:

| Removed | Size on Android |
| --- | --- |
| libgit2/`GitEngine` (JGitSync equivalent) | 1,630 lines |
| Format contract, fixture corpus, differential harness | all of P0 |
| `TaskParser`, `TaskName`, `TaskFile`, `TaskOrder` | 1,900 lines |
| `TaskLinks` path rewriting | 141 lines |
| Commit churn suppression, conflict sessions, recovery refs, GC | ~400 lines |
| `ConflictScreen`, `GitPanel`, `GitHistoryScreen`, `DirtyFilesScreen` | ~1,200 UI lines |
| SSH, host-key TOFU, credential vault | — |
| Storage/permission design, document pickers, bookmarks | — |

Roughly 6,000 lines instead of 23,000, and no byte-parity work.

Retained because they are product value, not format:

- the task model: task, group, topic, done, archive, manual order
- capture-first interaction: quick add, title first, description later
- board / tree / detail structure, swipe actions, chip-based grouping
- design tokens: 14 / 3 spacing, appearance modes (system, light, dark, black),
  six colour palettes, gesture maths, haptics
- EN + VI localization (319 strings)
- search over title and body

---

## 3. Data model

```swift
@Model final class Task {
    var id: UUID
    var title: String          // plain text; no "group(topic):" grammar
    var body: String           // Markdown
    var group: String?         // denormalised name, nil = inbox
    var topic: String?
    var isDone: Bool
    var isArchived: Bool
    var createdAt: Date
    var updatedAt: Date
    var sortIndex: Double      // manual order within its sibling scope
    var archivedAt: Date?
}
```

Deliberate consequences:

- **No path grammar.** `group` and `topic` are values, not directories. No
  NFC normalisation, no 48-char slug, no `_done` folders, no `_order.json`.
  The tree is a group-by, the order is a double.
- **No frontmatter.** `created` / `updated` are real `Date`s.
- **Links are ids**, not relative paths: `tohru://task/<uuid>` or a custom
  Markdown destination. Renaming or regrouping cannot break a link, so
  `TaskLinks` rewriting and its incoming-link index disappear entirely.
- **Checklists stay textual** — `- [ ]` lines in the body, toggled by string
  edit. This is the one piece of Android's Markdown handling that ports almost
  verbatim.
- **`sortIndex: Double`** allows reorder-by-averaging without rewriting
  siblings; renumbering is a background compaction.

Detail editor undo/redo becomes `UndoManager` over the draft, replacing
`ValueHistory`.

---

## 4. Phases

| Phase | Scope | Output | Effort |
| --- | --- | --- | --- |
| P0 | Stack, schema shape, CloudKit constraints, guidelines reconciled | decision note | 2 days |
| P1 | `@Model` Task, container, sort indexes, migration scaffold | `TohruStore` | 1 week |
| P2 | Markdown body: swift-markdown preview, editor, checklist toggle | `MarkdownBodyView` | 3 days |
| P3 | Capture: quick add, detail sheet, autosave | `QuickAddView` | 4 days |
| P4 | Board: group/topic tree, collapse, filters, search | `BoardView` | 1.5 weeks |
| P5 | Detail editor: preview, outline, find, undo | `TaskDetailView` | 1.5 weeks |
| P6 | Done, archive, manual reorder | | 4 days |
| P7 | Import Tohru repo, ZIP export, settings backup | `TohruImport` | 4 days |
| P8 | CloudKit sync | | 1 week |
| P9 | Widget, Control Center control, App Intents, share | | 1 week |
| P10 | Settings, appearance, EN/VI | `SettingsView` | 4 days |
| P11 | TestFlight, metadata, release | | 3 days |

Total ≈ 8–9 weeks for one developer. Local-only build demoable during P4–P5.

Ordering: P1 before anything, because a schema change after data exists is a
migration. P7 lands before P8 so existing Android repos can be brought in
without waiting for sync.

### Scaffold adjustments (before P1)

The project was created from the SwiftData app template. Three settings need
changing in `Tohru/Tohru.xcodeproj/project.xcproj`:

| Setting | Now | Change to | Why |
| --- | --- | --- | --- |
| `IPHONEOS_DEPLOYMENT_TARGET` | `27.2` | `27.0` | The template pinned the SDK version. The app targets the iOS 27 SDK; the floor was 18.0 in the first build and has since moved to 27.0. |
| `SWIFT_VERSION` | `5.0` | `6.0` | Swift 6 language mode is cheap now and expensive later; `@Model` types and the store want strict concurrency from the start. 6.0 is the newest language mode the Swift 6.4 compiler accepts. |
| `PRODUCT_BUNDLE_IDENTIFIER` | `dev.Tohru` | `io.github.tohrutodo.tohru` | Matches the Android package namespace. |

Also delete the template placeholders — `Tohru/Tohru/Item.swift` and the
`@Query` list in `ContentView.swift`. Replace `Item.self` in the `Schema` with
`Task.self` in P1. The project uses Xcode folder references, so new files are
picked up without editing the project file.


---

## 5. Import and export

The only place the old format matters. Budget: four days, no more.

**Import** (read-only, one-shot):

- walk `tasks/**/*.md`
- parse `---` frontmatter: `id`, `title`, `created`, `updated`
- derive state from folders: `_done`, `_archived`, `_archived/_done`
- derive group/topic from the leading path segments; strip them from `title`
  via the `group(topic): text` rule when present
- read `_order.json` for `sortIndex` seeding
- collisions: keep the newest `updated`, never delete silently
- report skipped files rather than failing the whole import

**Export** (escape hatch): write the same tree back — Markdown files,
frontmatter, folder state, `_order.json`. Round-trip is best-effort, not
guaranteed; document that.

**Excluded from both**: `.git`, credentials, `.sync-conflict/`.

This keeps two promises at low cost: existing users can migrate, and "you can
take your data out" remains true in substance.

---

## 6. Sync

CloudKit private database, via SwiftData's integration, enabled in P8.

- Device-local writes always succeed first; sync is a background consequence.
- Conflicts resolve last-writer-wins per record, with both field versions kept
  in a `previousValues` blob for a week. No conflict UI in 1.0 — this is
  precisely the complexity the file model forced and SwiftData removes.
- Requires an iCloud account. Document it; do not fake a local-only fallback
  for multi-device.
- No background fetch, no polling. SwiftData/CloudKit push is the mechanism.

If CloudKit is later rejected, the schema is transport-agnostic: add a
`dirty` flag and a custom transport without touching the model.

---

## 7. Platform features

| Android | iOS |
| --- | --- |
| Quick task overlay | App Intents + Control Center control + Action Button + widget + share extension |
| Dynamic Material You | system appearance; `black` stays |
| Foreground service | not needed |
| Haptics | `UIImpactFeedbackGenerator` |
| ZIP import/export | `.fileImporter` / `ShareLink` |
| Git panel, history, conflicts | removed (see §2) |

Design assets `design/*.svg` carry over. Spacing (14 / 3), appearance modes,
colour palettes and gesture maths become Swift tokens so both apps read the same.

---

## 8. Licensing consequence

An independent implementation that shares no code is not a derivative of the
GPL-3.0 Android codebase, so the iOS app can carry its own license and ship on
the App Store. This removes the distribution blocker recorded as D1 in the
conformance plan. Confirm with whoever owns the org's licensing before
publishing.

The product guidelines are CC BY-SA 4.0: reusing their text keeps the
attribution and share-alike terms.

---

## 9. Risks

| Risk | Impact | Mitigation |
| --- | --- | --- |
| No importer | iOS has no data path for existing users | P7 before P8; validate with a real repo in P1 |
| SwiftData migrations | Schema churn corrupts user data | Freeze schema in P0/P1; versioned migration plan |
| CloudKit constraints | Sync cannot be enabled later without a model rewrite | Honour them from commit one |
| iCloud account required | "No account" promise is Android-only | Document it |
| Two products, one name | Users expect Git and file access on iOS | Answer it in the store copy and settings |
| Irreversibility | Files→DB is cheap; DB→files is a rewrite | Accept explicitly; this decision is sticky |
| Guidelines drift | Repo claims ownership the app doesn't provide | Resolve §1 before P1 |
| Markdown fidelity | Export differs from Android's output | Fidelity is best-effort here; say so |

---

## 10. Open questions

1. **Guidelines** — scope them to Android, or declare iOS a distinct product?
2. **Sync timing** — CloudKit in 1.0, or local-only first and sync in 1.1?
3. **Import** — is one-shot import of an existing Android repo required for
   launch, or can 1.0 start empty?
4. **Markdown** — is the body still Markdown for the user's sake, or would a
   rich-text body (AttributedString) be better now that nothing depends on the
   text being portable?
