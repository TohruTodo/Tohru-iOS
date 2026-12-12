# AGENTS.md — Working Agreement

This file instructs AI coding agents working in this repo. Humans: `docs/plan.md`
is the product and design document; this is the collaboration contract. Keep both
current — when a rule below is violated and it hurts, fix the code; when a rule is
wrong, fix this file.

## Orientation

Read this before exploring; it saves a full plan pass.

- Native iOS SwiftUI app. A task board built around a `group(topic): text` title
  grammar, with quick add, detail editing, archive, manual order and local version
  history. iOS 27.0 floor, Swift 6 language mode (Swift 6.4 toolchain),
  SwiftData storage.
- Build system: one Xcode project. `Tohru/Tohru.xcodeproj/project.xcproj` is
  Xcode 27's JSON project format, not a `project.pbxproj`. It is not documented
  well enough to hand-edit safely, so do not change its structure or target
  membership by hand. A deliberate build-setting change the user asks for
  (deployment target, Swift version) is the one exception: touch only the named
  keys, then confirm `xcodebuild -showBuildSettings` resolves the value and
  `xcodebuild -list` still sees the targets. Targets use folder references, so a
  new file under `Tohru/Tohru/` joins the app target without any project change.
  Adding a *target* is different: follow `TohruWidget/README.md`, which walks the
  Xcode UI.
- Entry point: `Tohru/Tohru/App/TohruApp.swift` (`@main`). It creates the
  `TaskStore`, injects it and `ThemeStore.shared` through `.environment`, and
  hands `RootView` to the scene. `Tohru/Tohru/App/RootView.swift` owns the native
  `TabView` and the foreground reload.
- Layering follows model–view–controller plus a service layer, one concern per
  file:
  - `Model/Domain/` — pure domain, no SwiftUI and no persistence (2,100 lines):
    `TaskRecord.swift`, `TaskParser.swift` (the title grammar), `TaskName.swift`,
    `TaskFile.swift` (path layout and serialisation), `TaskOrder.swift`,
    `TaskTree.swift`, `TreeRow.swift`, `TreeCollapse.swift`, `TaskFilter.swift`,
    `TaskSorting.swift`, `TaskSelection.swift`, `TaskActions.swift` (copy, stats,
    editor decisions, prefix settings), `TextRules.swift`, `DragMath.swift`,
    `Readme.swift`.
  - `Model/Persistence/` — the storage boundary (207 lines): `TaskPersistence.swift`
    (protocol plus `MemoryPersistence`), `SwiftDataPersistence.swift`,
    `TohruTask.swift` (`@Model`), `TohruData.swift` (the one shared container),
    `WidgetSnapshot.swift`.
  - `Model/Markdown/` — `MarkdownDocument.swift`, block and inline parsing.
  - `Model/Search/` — `TextSearch.swift`, range-based search over task text.
  - `Model/Backup/` — `SettingsBackup.swift`, the Codable settings file.
  - `Model/Demo/` — `DemoData.swift`, first-run sample tasks and notes.
  - `Controller/` — `TaskStore.swift`: `@MainActor @Observable`, the single
    mutation point for tasks, order, readmes, undo/redo and the version mirror
    (462 lines).
  - `View/Screens/` — the screens (2,270 lines): board, detail, quick add,
    groups, manage, archive, history, readme list, settings, Git panel, markdown
    view.
  - `View/Support/` — `Theme.swift` (`ThemeMode`, `ThemePreset`, `ThemeColors`,
    `ThemeStore`, `Palette`, `Spacing`, `TohruBackground`, `ThemeSwatch`,
    haptics) and `Components.swift` (`GroupTag`, `TaskCard`, `LinkCard`,
    `ExportShareView`).
  - `Service/Git/` — the local Git writer (895 lines): `Zlib.swift` (deflate
    framing), `GitOID.swift`, `GitObjects.swift`, `GitIndex.swift` (index v2),
    `GitRepository.swift`, `VersionControl.swift`. No network transport exists.
  - `Service/ImportExport/` — `TohruImport.swift` and `TohruExport.swift`.
  - `Service/Diagnostics/` — `Diagnostics.swift`, the plain-text support report.
  - `Service/Intents/` — `AddTaskIntent.swift`, Shortcuts and Siri capture.
  - `App/` — `TohruApp.swift` (entry point) and `RootView.swift` (scene shell).
  - `Assets.xcassets` — app icon and accent colour.
- Layer rules: a view may read the model and call the controller, never write to
  it; a service performs I/O and side effects and does not own view state; the
  controller owns mutation and persistence; the model stays free of SwiftUI.
  Cross-layer shortcuts are a design error, not a shortcut.
- Storage truth: **SwiftData is the source of truth.** `TaskStore` holds
  `[TaskRecord]` in memory and writes the whole set through `TaskPersistence`.
  The local Git repository (default `Application Support/repo`) is a *derived
  Markdown mirror* committed on save; it is never read back as truth. Manual
  order lives in `UserDefaults` as `_order.json` text. A widget snapshot is
  written to an App Group. Do not invert any of those relationships.
- Data model: `TaskRecord` has a `String` id, a title, `done`, `archived`,
  `created`/`updated` as Unix epoch **milliseconds** (`Int64`), and a Markdown
  body. `TohruTask` is the SwiftData mirror. Keep the schema CloudKit-compatible:
  every attribute optional or defaulted, no `@Attribute(.unique)`, one container.
- Native API policy: use Apple-native APIs and patterns, not Android-shaped
  chrome. `TabView`/`Tab`, `NavigationStack`, `.searchable`, `ContentUnavailableView`,
  `ShareLink`, `.sensoryFeedback`, sheets with detents, toolbar menus, swipe
  actions, context menus, drag and drop, App Intents. Keep the visual identity:
  the cream-and-olive default palette, card radii, 14 / 3 spacing and the board
  hierarchy.
- Theming: every colour comes from a `Palette` token, resolved through
  `@MainActor @Observable ThemeStore`. A new colour belongs in `ThemePreset`
  (light *and* dark value), never as a literal in a view. The selected preset is
  stored under `theme-preset`; `theme-mode` (system / light / dark / black) is a
  separate brightness axis.
- App Intents write through `TohruData.container` so capture works while the app
  is closed. `RootView` reloads the store when the scene becomes active. Nothing
  silently bypasses `TaskStore` except that intent path, and any new intent must
  match `TaskParser` formatting and the app's title rules.
- `docs/plan.md` is the product doc: decisions, phases, import/export, sync and
  the current verification status. `docs/archive/` is superseded history; do not
  edit it.

### Quick Pre-flight

Before saying "done": read the diff for dead code and leftovers, confirm the
change follows the rules below, and hand the maintainer the exact build or test
command to run. Full list in section 9.

### Reference Docs

Primary sources for anything unfamiliar. Where a rule below is stricter than a
doc, the rule below wins.

| Area | Reference |
| --- | --- |
| Swift language | https://developer.apple.com/documentation/swift |
| API naming & design | https://www.swift.org/documentation/api-design-guidelines/ |
| SwiftUI | https://developer.apple.com/documentation/swiftui |
| SwiftData | https://developer.apple.com/documentation/swiftdata |
| App Intents | https://developer.apple.com/documentation/appintents |
| Observation | https://developer.apple.com/documentation/observation |
| WidgetKit | https://developer.apple.com/documentation/widgetkit |
| Human Interface Guidelines | https://developer.apple.com/design/human-interface-guidelines/ |
| Swift Testing | https://developer.apple.com/documentation/testing |

Verify availability against the iOS 27.0 floor before using a symbol; ask first if
it is newer.

## 0. Provenance and Licensing

This is an independent Swift implementation. The Android app is a behavioural
reference, not a code source.

- Do not copy GPL source, assets or strings from the Android app into this repo.
  Comments that cite a reference file (for example `TaskParser.kt`) are fine;
  copied code is not.
- The on-disk format is optional interop, not a contract. The importer and
  exporter are best-effort migration and escape hatches; round-trip is not
  guaranteed and must not be described as byte-identical.
- Keep product docs honest about guarantees this build does not provide (remote
  sync, git transport, file-owned data). See section 12.

## 1. Verify, Don't Assume

- Read the code before changing it. Never edit from memory of an earlier turn.
- **Do not run builds or tests with sandbox-bypass flags.** Never pass
  `-disable-sandbox`, `--disable-sandbox`, `--no-sandbox`, or any equivalent to
  `swift`, `swiftc`, `swift build`, `swift test`, `xcodebuild` or the compiler.
  Never add such a flag to the project's build settings. If a build needs one to
  succeed here, that is the environment's problem to solve, not something to work
  around.
- The maintainer builds and runs the app in Xcode. Treat build results as the
  user's to report. When a compile check matters, ask them to build and tell you
  the result instead of attempting a workaround.
- Never claim a build or test passed unless the user told you it did. Write what
  to run, not a result you did not observe.
- Zero compiler warnings is the bar. The App Intents metadata processor may print
  one line for test targets that declare no intents; that tool output is not a
  source warning. Anything else is a real warning to fix.
- If a check fails, investigate the failure itself — do not "fix" it by weakening
  the check, unless it is provably wrong (then say so explicitly).

## 2. Small, Reversible Steps

- **Do not commit or push until the user says so.** Implement, review, stop with
  a dirty working tree. Committing, amending, rebasing, tagging, stashing and
  pushing all require an explicit instruction in the turn that asks for them; a
  request to build, fix or refactor something is not permission to commit. When
  the work is ready, report it and say what the commit would contain — then wait.
- One idea per change. Refactors stay behaviour-identical; features stay minimal;
  never mix the two in one diff.
- Pure moves before behaviour edits: relocate code in one step, change behaviour
  in the next, so each diff can be reviewed and built on its own.
- Never commit secrets, credentials or local-only config. Respect `.gitignore`.
- Never run destructive or irreversible git commands (`git reset --hard`,
  `git clean -fd`, `git checkout -- .`, `git push --force`, `git branch -D`,
  `git stash drop`, rebasing pushed commits). If one seems necessary, stop and ask
  first, and describe what would be lost.
- Never run `sudo`, `rm -rf`, or `defaults write` / `defaults delete`. Do not
  touch system settings or files outside the repo.
- Only touch files/folders explicitly named in the task or a path the user gives
  you. If a task seems to require anything outside that scope, stop and ask.

### File Deletion Policy

- Always ask for permission (via the dialog in OpenCode) before deleting a file
  that has become unnecessary after a refactor.
- If the user says no, do not delete it.
- If the user says yes, don't hard-delete — move it to the parent folder of the
  project it came from. For example, a superseded source file from `Tohru/` goes
  to `~/Desktop/Tohru-iOS`, not the bin.

## 3. Architecture Hygiene

- Domain rules live in `Model/Domain/`. Views may call the pure rules
  (`TaskParser.parse` for a draft, `TaskTree.rows` for a list) but never
  reimplement them; no ad-hoc string splitting, title grammar or path building in
  a view. `TaskParser`, `TaskFile`, `TaskTree`, `TaskOrder` and `TaskActions` are
  the single sources for those rules.
- Adding a task capability usually touches four places: `TaskStore` (mutation and
  persistence), `Model/Domain/` (the pure rule), the board/detail UI, and the
  version mirror if the file shape changes. Wiring only the UI ships a feature
  that disappears on relaunch.
- `TaskStore` is the only mutation point. `tasks`, `order` and `readmes` are
  `private(set)`; views call store methods and never append to arrays. Undo is a
  snapshot stack capped at 50; a new mutation goes through `mutate` so undo and
  persistence stay automatic.
- Observation: read the store with `@Environment(TaskStore.self)`; when a view
  needs bindings, declare `@Bindable var store = store` inside `body`. Do not
  reintroduce `ObservableObject`/`@EnvironmentObject`.
- Theme: colour goes through `Palette`; spacing through `Spacing.cluster` (14)
  and `Spacing.inline` (3). Do not re-derive hex values, radii or paddings at a
  call site. A new palette token is added to `ThemeColors` and every preset.
- Persistence keys are a compatibility surface. Renaming `theme-mode`,
  `theme-preset`, `haptics`, `inbox-prefixes`, `note-prefixes`,
  `version-history`, `manual-order` or `collapsed` breaks settings backups and
  user state. Add keys; do not rename them.
- The SwiftData schema and the settings backup JSON are also compatibility
  surfaces: add fields with defaults, bump `SettingsBackup.currentVersion` for a
  breaking change, and keep decoding tolerant of missing keys.
- The local Git mirror must keep `git status` clean after a save: objects,
  trees, commits, refs and index v2 all have to agree. Change it only with a test
  that round-trips through the real engine.
- App Group id is `group.io.github.tohrutodo.tohru` and must match
  `WidgetSnapshotStore.appGroup`. The widget source lives in `TohruWidget/`
  outside the app target because it declares `@main`; never compile it into the
  app.
- No dead code, no commented-out code, no "temporary" hacks without a one-line
  note saying when they go away. Delete rather than comment out.

## 4. Dependencies

- No third-party dependencies, and that is a feature. Standard library and system
  frameworks only (SwiftUI, SwiftData, Observation, App Intents, WidgetKit).
- A new dependency needs explicit approval before adding: propose it with a
  one-line reason and the cost, don't add one silently while solving an unrelated
  problem. Pin any approved dependency to an exact version.
- Removing a dependency is its own reviewable step.

## 5. Toolchain

- iOS 27.0 deployment target, Swift 6 language mode (`SWIFT_VERSION = 6.0`),
  approachable concurrency on, default actor isolation nonisolated. Keep those
  settings; lowering them invalidates the concurrency work.
- The installed toolchain is Swift 6.4.2 via Xcode 27.2. `SWIFT_VERSION` selects a
  *language mode*, and the compiler accepts only 4, 4.2, 5 and 6. `6.0` is the
  newest mode; values such as `6.2` or `7.0` are invalid and fail the build.
  Moving to a newer compiler is an Xcode change, not a project setting.
- Xcode 27 or later builds the project because only it reads the JSON project
  format. `project.xcproj` carries `last-upgrade` and `last-swift-update`; leave
  those alone.
- `DEVELOPMENT_TEAM`, `PRODUCT_BUNDLE_IDENTIFIER`
  (`io.github.tohrutodo.tohru`) and `MARKETING_VERSION` are provisional. Do not
  change identity settings as a side effect of another task.
- Targets: `Tohru` (app), `TohruTests` (unit, Swift Testing) and `TohruUITests`
  (Xcode's template, not real coverage). The widget target is not in the project
  yet.
- Signing is automatic. The App Group entitlement is not configured, so widget
  writes are silently skipped; the widget shows zeros until it is. Nothing in
  the app depends on the group.

## 6. Conventions

- **Indentation:** 4 spaces, one level per nesting. No tabs, no trailing
  whitespace.
- **File headers:** every Swift file opens with the block comment this codebase
  already uses:

  ```swift
  //
  //  TaskStore.swift
  //  Tohru
  //
  //  What the file owns and why, in one or two sentences.
  //
  ```

- **Doc comments:** `///` on every type and non-obvious function or method: a
  short summary, then how only where that helps the reader. Aim for 1–3 lines;
  a complex function may use 4. Keep units, tolerances and named constants. Drop
  restating a line of code.
- **Files and types:** `UpperCamelCase` types, one primary type per file, named
  after it. A split type uses `Type_Concern.swift` with an underscore, never
  `Type+Concern.swift`. New behaviour for an existing screen stays in its
  `View/Screens/` file unless the file is genuinely becoming two concerns.
- **No one-line code** where it hurts readability. Modifier chains, multiple
  statements and closures with a real body go multi-line, one modifier per line.

  Good:
  ```swift
  Image(systemName: "plus")
      .font(.body.weight(.medium))
      .foregroundStyle(Palette.ink)
  ```

  Bad:
  ```swift
  Image(systemName: "plus").font(.body.weight(.medium)).foregroundStyle(Palette.ink)
  ```

  One-line is allowed for a single short trailing closure
  (`.filter { !$0.isDone }`) and for subscript or optional-chaining access
  (`row.task?.title ?? ""`).
- **Control flow** with more than three conditions wraps one condition per line,
  brace on the last:
  ```swift
  if isReady,
     hasContent,
     !isArchived,
     canSave {
      // ...
  } else {
      // ...
  }
  ```
- **Enum cases** one per line, never comma-packed:
  ```swift
  case system
  case light
  case dark
  case black
  ```
- **Computed properties with `switch`** use `return` per case; grouped cases may
  share one line of cases separated by commas.
- **Magic numbers:** name them in `Spacing`, `Palette`, a domain constant or the
  enum that owns them. A literal is acceptable only where the expression *is* the
  definition.
- **`#Preview`:** new SwiftUI views and screens include a `#Preview` that injects
  a `TaskStore` backed by `MemoryPersistence`, plus
  `.environment(ThemeStore.shared)` for any screen that reads the theme store.
  Existing screens predate this rule; add a preview when you touch one.
- **Accessibility:** icon-only controls get `.accessibilityLabel`; selection
  state is exposed; text scales without clipping — prefer `minimumScaleFactor`
  and flexible widths over fixed frames.
- **UI text:** user-facing copy is product copy — don't "improve" wording
  unprompted; flag inaccuracies instead.
- **API currency:** no deprecated or soon-to-be-deprecated APIs. Prefer the
  native SwiftUI equivalent; check the symbol against the iOS 27 floor.
- **Typography:** semantic system text styles only (`.largeTitle`, `.title3`,
  `.headline`, `.body`, `.caption`). Never a fixed `.font(.system(size:))` and
  never a custom typeface. Monospaced SF is fine for code and hashes through
  `.monospaced()` or `design: .monospaced`.
- **Controls:** prefer system controls over hand-drawn ones: `Button` with SF
  Symbols, `Divider`, `Toggle`, `Menu`, `ToolbarItem`, `ContentUnavailableView`,
  `ShareLink`. A custom shape is for illustration, not for something the user
  taps.

## 7. Error Handling

- Persistence throws from `TaskPersistence`; `TaskStore` catches and calls
  `assertionFailure` rather than crashing a release build. Keep that shape: never
  crash, never fail silently.
- `try?` and empty `catch` blocks require a one-line comment explaining why
  ignoring the error is safe.
- Import is forgiving by design: a bad file is reported in `TohruImport.skipped`,
  the rest of the batch still lands. Never make one file fail the whole import.
- Decoding must tolerate a missing new field. Add optional or defaulted
  properties; a non-optional `Codable` property without a default invalidates
  every previously saved backup.
- No force unwraps or `try!` in domain code. `!` is acceptable only where the
  invariant is local and obvious within a few lines, such as a dictionary key
  derived from the same array just above. Tests may use
  `UserDefaults(suiteName:)!`.
- Don't dump raw `localizedDescription` into user-facing copy without review; it
  is technical text.

## 8. Testing

- Suites live in `TohruTests/`, use Swift Testing (`import Testing`) and
  `@testable import Tohru`; roughly 180 cases across 14 files. Do not add a second
  unit-test target without a reason.
- Keep the suites pure-value and deterministic: title parsing, tree building,
  filters and sorting, order files, file layout, drag maths, markdown, search,
  the Git engine, import/export, settings backup, and `TaskStore` behaviour.
- Build stores with `MemoryPersistence` and a unique `UserDefaults(suiteName:)`
  or temp directory per test. Never share state between tests and never touch the
  user's Application Support.
- Construct `TaskRecord` values directly. A new pure type or rule arrives with a
  test in the matching suite.
- No windows, timers, wall clock or network in unit tests. UI verification is the
  simulator, when one is available — the existing `TohruUITests` is Xcode's
  template and is not coverage.
- Compare numbers with an explicit tolerance; never `==` on floating point.
- Do not run the tests here. Name the suites a change affects and let the
  maintainer run them in Xcode; never report a result you did not observe.

## 9. Definition of Done

Before reporting a change as finished, confirm all of the following:

- [ ] The change is ready for the maintainer to build in Xcode, with the scheme
      and any test command named in the report.
- [ ] No sandbox-bypass flag was used, suggested as a workaround, or added to the
      project (section 1).
- [ ] No dead code, commented-out code, or unexplained temporary hacks left behind.
- [ ] New colours go through `Palette`, new spacing through `Spacing`.
- [ ] Persistence keys and the SwiftData/settings-backup shape changed additively
      only, or not at all.
- [ ] App Intent and widget paths still agree with `TaskStore` formatting and the
      App Group id.
- [ ] No new dependency added without approval (section 4).
- [ ] No deprecated API introduced (section 6).
- [ ] `docs/plan.md` updated if user-visible behaviour or build steps changed.
- [ ] Nothing committed, amended, tagged or pushed unless the user asked for it in
      this turn (section 2).
- [ ] Commit message drafted in the report, not applied until asked (section 11).

If any box can't be checked, say so explicitly in the report rather than omitting
or hiding it.

## 10. Communication

- Plan mode means read-only: observe, analyze, propose. Never edit, run
  write-shaped commands, or change configs while planning.
- Ask when scope is ambiguous (granularity, defaults, irreversible choices);
  otherwise decide and state assumptions briefly.
- If stuck on a requirement that can't be resolved by stating an assumption —
  especially anything irreversible or security-relevant — stop and ask rather
  than guessing.
- Report in this shape: what changed (files), why, what the maintainer should
  build or test, what's left. Short and factual. Never present a build or test
  result you did not observe.
- Push back when asked to do something harmful — deleting or weakening checks to
  go green, committing secrets, claiming remote sync or byte-identical interop
  that does not exist. Explain why, and offer the safe alternative instead of just
  refusing.

## 11. Commits & PRs

- Nothing here happens until the user asks. Prepare the change, leave it
  uncommitted, and offer the message.
- Suggesting is not committing. When the user says "suggest commit message", it
  means suggesting.
- Conventional style: `type(scope): imperative summary` — for example
  `feat(theme): add selectable colour palettes`.
- Types: `feat`, `fix`, `refactor`, `test`, `docs`, `chore`.
- Body (when non-trivial): what moved, why, verification line. Pure refactors
  state "no behaviour change" explicitly.
- One logical change per commit — don't bundle a refactor and a feature, and don't
  spread one change across unrelated commits.
- PRs: one logical change, targeting `main`, with what/why/how-verified and any
  unchecked DoD boxes.

## 12. Current Status

The app target and test target compiled for `generic/platform=iOS` during early
development, and the roughly 180 unit tests ran green when the non-UI sources
were built as a package. Build and test verification now belongs to the
maintainer in Xcode and to the `Unit tests` job in `.github/workflows/ci.yml`;
agents do not run those commands. Runtime UI behaviour has **not** been verified
here: CoreSimulator is broken, so layout, gestures, persistence at launch and
sheet behaviour still need a first run.

Working: board with drag reorder and multi-select, detail editor, quick add,
manage, archive, history, readme notes, settings, theming, search, import/export,
local Git version history, demo content, settings backup, diagnostics, App Intents
capture, and the shared SwiftData container.

Not built or not wired:

- CloudKit sync (schema is ready; sync is not enabled).
- Remote Git transport: fetch, pull and push are absent; the repository is local.
- The widget target and its App Group entitlement (`TohruWidget/README.md`).
- ZIP export and EN/VI localization.
- A Control Center control (needs the widget extension target).

Bundle identifier, icon, marketing copy and signing identity are provisional and
need their own review before distribution.
