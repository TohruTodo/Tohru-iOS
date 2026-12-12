# Tohru iOS — port plan

Full Swift port of `TohruTodo/Tohru-android` onto iOS, 17.0+.

Decision: **Option B — native Swift**, no Kotlin Multiplatform. The Android app
stays the reference implementation; this repo becomes a second, independent
implementation of the same on-disk format, and must stay byte-compatible with
it in both directions.

---

## 0. What "done" means

Tohru iOS is done when a repository written by the Android app can be opened
here, edited, committed and pushed, then opened back on Android with no diff
churn, no reordered files, and no lost manual order.

That single property drives the whole plan: the format is the product surface,
so it gets pinned by fixtures and tests before any screen is built.

Non-goals for 1.0: feature parity with every Android screen. A finished board,
detail editor, quick add, local commits and HTTPS sync beats a half-built copy
of fourteen screens.

---

## 1. Decisions to settle before code (Phase 0)

| # | Decision | Options | Recommendation |
|---|---|---|---|
| D1 | **License** | GPL-3.0-or-later (inherited) vs App Store | Blocker, see §7 |
| D2 | Repo layout | SPM `TohruCore` + Xcode app target vs single app target | SPM core + thin app |
| D3 | Min iOS | 17.0 vs 18.0 | 17.0 (Observation, SwiftData not needed) |
| D4 | Git engine | SwiftGit2 fork, ObjectiveGit, or own libgit2 xcframework | Own xcframework (§5.4) |
| D5 | Storage location | App container + Files.app exposure vs document picker | App container (§6.1) |
| D6 | Swift language mode | Swift 6 strict concurrency vs 5 | Swift 6 |
| D7 | Sync scope in 1.0 | HTTPS only vs HTTPS + SSH | HTTPS only |

D1 must be answered first — it can invalidate the whole distribution plan.
D2–D7 can move with a default if unanswered; the plan below assumes the
recommendations.

---

## 2. Phases

Each phase ships with its tests in the same PR. Nothing merges on "it compiles".

| Phase | Scope | Source on Android | Output | Gate |
|---|---|---|---|---|
| P0 | Repo skeleton, format contract, fixture corpus | `docs/guide.md` | `docs/format-contract.md`, `Fixtures/`, CI | Contract reviewed; fixtures round-trip on Android |
| P1 | Text + identity rules | `task/TaskName.kt`, `Task.kt`, `TaskParser.kt` | `TaskName`, `Task`, `TaskParser` | `TaskNameTest`, `TaskParserTest` green |
| P2 | File layout + serialization | `task/TaskFile.kt`, `TaskOrder.kt` | `TaskFile`, `TaskOrder` | `TaskFileTest`, `TaskOrderTest` green |
| P3 | Tree, filter, sort, selection | `task/TaskTree.kt` (537), `TaskFilter`, `TaskSorting`, `TaskSelection`, `TreeCollapse`, `TaskStats`, `TaskCopy`, `Readme`, `TaskEditor` | same names | `TaskTreeTest`, `TaskFilterTest`, `TaskSortingTest`, `ReadmeDocTest` |
| P4 | I/O layer | `io/AtomicFiles.kt`, `store/TaskStore.kt`, `UndoHistory` | `AtomicFile`, `TaskStore@MainActor` | `TaskStoreTest`, `TaskStoreUndoTest` |
| P5 | Archive, ZIP, settings backup | `task/TaskArchive.kt`, `backup/SettingsBackup.kt` | `TaskArchive`, `SettingsBackup` | `TaskArchiveTest`, `SettingsBackupTest` |
| P6 | Markdown model | `md/MarkdownDocument.kt`, `task/TaskLinks.kt` | `MarkdownDocument`, `TaskLinks` (swift-markdown) | `MarkdownDocumentTest`, `TaskLinksTest` |
| P7 | Git engine | `sync/JGitSync.kt` (1,630) | `GitEngine` protocol + libgit2 impl | `JGitSyncTest` equivalent |
| P8 | Sync orchestration | `sync/SyncController.kt`, `ChangeScope`, `RemoteUrls`, `TextDiff`, `TaskMerge` | same | `SyncControllerTest`, `TextDiffTest`, `TaskMergeTest`, `RemoteUrlsTest` |
| P9 | App shell + design tokens | `ui/AppRoot`, `MainScreen`, `Motion`, `UiSpacing`, `ThemeMode` | SwiftUI scenes | Snapshot tests |
| P10 | Board | `ui/TasksPage`, `ManagePage`, `TaskRows`, `GroupTopicChips` | `BoardView` | manual + perf |
| P11 | Detail editor | `ui/TaskDetail.kt` (1,759) | `TaskDetailView` | includes preview, outline, find |
| P12 | Quick capture | `ui/QuickAdd`, `QuickAddFab`, `TaskEditSheet` | Intents + sheet | |
| P13 | Git UI | `ui/GitPanel`, `GitHistoryScreen`, `ConflictScreen`, `DiffView` | Git views | |
| P14 | Settings | `ui/Settings.kt` (1,109) | `SettingsView` | |
| P15 | Platform features | overlay → Intents/Control/widget; share, Files | see §6 | |
| P16 | Parity + release | `fastlane/`, `version.properties` | TestFlight build | §8 |

Ordering rationale: P1–P5 are pure logic with existing tests and zero
platform risk, so they land fast and prove the parity method. P7 is the only
phase with real unknowns, and it is deliberately *after* the store so the
git layer has something to commit. P9–P14 are the long tail and can be
parallelised once P4 is stable.

---

## 3. Format contract (P0 deliverable)

`docs/format-contract.md` pins every byte both apps must agree on. It is
written from the Android source, not from the prose docs, because the source
wins where they disagree.

Contents:

1. **Task file** — `tasks/[<state>/][<group>/][<topic>/]<id>_<slug>.md`,
   `---` fences, fixed key order `id`, `title`, `created`, `updated`, body
   verbatim, no trailing-newline normalisation.
2. **Id** — `"%d-%04d"` with epoch ms and a 4-digit random, zero-padded.
3. **Slug** — NFC, lowercase, `[\p{L}\p{M}\p{N}]+` runs kept, every other run
   collapsed to `_`, trimmed of `_`, capped at 48, `task` if empty.
4. **Title grammar** — `group(topic): body`, `_` = space in a group,
   inbox aliases, reserved shapes (URLs, times, `scheme:` prefixes).
5. **State** — folder-derived; `_done`, `_archived`, `_archived/_done`.
6. **`_order.json`** — exact shape, `p:` / `t:` / `k:` keys, prune rules.
7. **Links** — relative destinations, `<>` wrapping when the path has
   whitespace, rewrite-on-rename semantics.
8. **Commits** — subject `chore(tasks): autosave …`, staged scope, author
   defaults `Tohru <tohru@localhost>`, and crucially `timestampFreeText` /
   `onlyTimestampChanged` so `updated:` alone never produces a commit.
9. **Conflicts** — `.sync-conflict/` layout, ten sessions, never synced.
10. **Recovery refs** — `refs/tohru/recovery/`, retention.
11. **ZIP** — `tasks/…` prefixes, `_order.json` included, no `.git`.

Then a **fixture corpus** under `Fixtures/`: a real repository produced by the
Android app containing Vietnamese titles, decomposed Unicode, deep nesting,
archived+done combinations, custom manual order, and a task with links. Both
suites run against it:

- Android: read → write → assert byte-identical.
- iOS: same fixture, same assertion.

This is the single highest-value artefact in the project. Without it, "does it
match" is an opinion.

---

## 4. Porting rules

Mechanical substitutions, applied consistently:

| Kotlin / JVM | Swift |
|---|---|
| `Normalizer.NFC` | `String.precomposedStringWithCanonicalMapping` |
| `lowercase(Locale.ROOT)` | `lowercased()` |
| `Regex("\\p{L}...")` | `NSRegularExpression` with `\p{L}` (verify on each ICU) |
| `"%d-%04d".format()` | `String(format:)` |
| `java.io.File` | `FileManager` + `URL` |
| `Files.move(ATOMIC_MOVE)` | `FileManager.replaceItemAt` |
| `fd.sync()` | `FileHandle.synchronize()` |
| `BasicFileAttributes.fileKey` | `stat` → `st_dev`/`st_ino` |
| `SharedPreferences` | `UserDefaults` |
| Android Keystore + AES-GCM | Keychain item + `CryptoKit.AES.GCM` |
| `logcat` | `OSLog` |
| `java.util.zip` | `ZIPFoundation` |
| `StateFlow` | `@Observable` class or `AsyncStream` |
| `Mutex` + `Dispatchers.IO` | `actor` |
| `String.format` timestamps | `DateFormatter` with explicit `en_US_POSIX` |

Two rules that matter more than the table:

- **Unicode is the test, not an edge case.** Vietnamese with combining marks is
  the corpus. Never rely on `\p{L}` behaving the same across ICU versions —
  assert it with fixtures.
- **No locale-dependent formatting anywhere in the domain layer.** Ids, slugs,
  numbers and dates must be `en_US_POSIX`.

---

## 5. Git engine (the real work)

### 5.1 What exists

`JGitSync.kt` is 1,630 lines: status, staging, auto-commit with blob reuse,
fetch, pull-with-rebase, fast-forward, unrelated-merge, push, branch CRUD,
revwalk history, per-commit diffs, index conflicts, conflict sessions, recovery
refs, GC.

### 5.2 Shape

```swift
protocol GitEngine: Sendable {
    func open(at url: URL) throws
    func snapshot() async throws -> GitSnapshot
    func commitAll(subject: String, author: Signature) async throws -> String?
    func fetch(_ remote: Remote) async throws
    func pull(rebasing: Bool) async throws -> PullOutcome
    func push(_ remote: Remote) async throws
    func history(limit: Int) async throws -> [Commit]
    func diff(hash: String) async throws -> [DiffEntry]
    func conflicts() async throws -> [ConflictEntry]
    // branches, refs, gc, recovery
}
```

`PullOutcome` carries conflicted paths; the *policy* (both sides preserved,
`.sync-conflict/` sessions, suggested side by `updated:`) lives above the
protocol in `TaskMerge`-equivalent Swift, exactly as on Android.

### 5.3 Port order inside P7

1. open / status / snapshot (read-only screen works)
2. commitAll, including `timestampFreeText` parity
3. push (HTTPS token only)
4. fetch + pull fast-forward
5. history + diff
6. rebase + unrelated merge
7. conflicts + sessions
8. branches, recovery refs, GC

Steps 1–4 are the 1.0 scope. Everything after can ship later without breaking
the format.

### 5.4 Engine choice

libgit2 via a self-built `xcframework`, wrapped in a small Swift layer.
SwiftGit2 is convenient but tracks libgit2 slowly and its async story is
pre-Swift-6; ObjectiveGit is heavier than needed. Building libgit2 yourself
costs a day of CMake and buys control over the exact version, which matters
because commit/diff output is part of parity.

SSH is out of 1.0 (D7). The key file, passphrase and host-key TOFU flow are a
P15+ item, and HTTPS tokens cover the common case.

---

## 6. Platform mapping

### 6.1 Storage — the biggest product change

Android lets the user point at any path with `MANAGE_EXTERNAL_STORAGE`. iOS
has no equivalent. Plan:

- Repo lives in the app container (`Application Support/Tohru`).
- Exposed to Files via `UIFileSharingEnabled` + `LSSupportsOpeningDocumentsInPlace`.
- "Set repository path" becomes a document picker that imports or adopts a
  folder; persist a security-scoped bookmark, not a path string.
- **Do not** put `.git` in iCloud Drive. File-provider eviction and coordinated
  writes corrupt worktrees; the Android app syncs through git, so iCloud is
  redundant anyway.

This needs a decision note in the app and in the guide, because it changes the
data-ownership story the product is built on — the user still owns the files,
but they own them through Files.app and git rather than an arbitrary folder.

### 6.2 Feature mapping

| Android | iOS |
|---|---|
| Quick task overlay (508 lines + service) | App Intents + Control Center control (18) + Action Button + widget + share extension |
| Dynamic Material You | system appearance; `black` stays |
| Foreground service notification | not needed |
| `VIBRATE` haptics | `UIImpactFeedbackGenerator` |
| `POST_NOTIFICATIONS` | permission only if a notification feature is added |
| ZIP share | `ShareLink` / `UIActivityViewController` |
| ZIP import | `UIDocumentPicker` / `.fileImporter` |
| Debug logcat export | `OSLog` store export |

### 6.3 Design assets

`design/*.svg` (icon, quick-task icon) carry over. `UiSpacing` (14 / 3),
`ThemeMode`, `Motion`, `Haptics` become Swift tokens so the two apps read the
same. Gesture maths (`DragMath`, `SwipeTrigger`, `ChipSquash`, `HeaderSnap`,
`FabActionGesture`, `ValueHistory`) port directly and keep their tests.

---

## 7. Blocking risk: GPL-3.0 and the App Store

The Android app is GPL-3.0-or-later and ships outside the App Store (GitHub
Releases, F-Droid, Obtainium). GPLv3 §6 plus Apple's DRM and terms are widely
held to be incompatible; the FSF's position is that GPL apps cannot ship on the
App Store. Options, in order of least friction:

1. **Ship outside the App Store** — TestFlight for beta, then sideload
   (AltStore / Sideloadly) or a third-party store. Keeps the license, matches
   how the Android app is distributed today.
2. **Separate license for the iOS target** — the copyright holder (the org)
   can offer an additional App Store exception for this specific app while the
   Android app stays GPL. Requires being the sole copyright holder, which is
   only true if there are no outside contributors — check the commit history.
3. **Relicense both** — MIT/Apache for the apps, or GPL for Android and a
   permissive iOS port. Changes the project's identity; needs a product call.

This decides store metadata, TestFlight plan and CI signing, so it is P0 work,
not a late surprise.

---

## 8. Verification and release

- **CI**: two jobs. `macos-latest` runs `swift test` for `TohruCore` plus
  `xcodebuild test` on a simulator, unsigned. A second job rebuilds the
  Android reference (or consumes a pinned fixture bundle) and asserts the
  fixture round-trip.
- **Parity harness** (P16): a script that opens the fixture repo, applies a
  scripted edit sequence, and diffs the resulting tree against a golden tree
  committed in `Fixtures/`. Run before every release.
- **Versioning**: mirror `version.properties` semantics — `MARKETING_VERSION`
  and `CURRENT_PROJECT_VERSION` checked against a `v*` tag in the release
  workflow, same idea as `release.yml`.
- **Metadata**: `fastlane/metadata/ios` (copy from the Android `en-US` text,
  screenshots regenerated).
- **Languages**: 319 strings, EN + VI, into a String Catalog. Per-app language
  is a system setting on iOS; `AppLanguage` becomes an override preference.

---

## 9. Risks

| Risk | Impact | Mitigation |
|---|---|---|
| Format drift between the two apps | Sync conflicts, corrupted order | Contract doc + fixture corpus in CI from P0 |
| libgit2 behaviour differs from JGit (diff render, refs) | History screen differs; push edge cases | Keep diff rendering in our code, not the library; test against the same fixture repo |
| Unicode/ICU differences | Wrong slugs, broken Vietnamese paths | Fixture corpus asserts composed vs decomposed |
| iCloud/FileProvider writes | Truncated or evicted files | Repo stays in the app container |
| GPL vs App Store | No distribution path | Resolve as D1 before P1 |
| 11k lines of UI is the long pole | Timeline | Ship board + detail + quick add first; defer history/conflict UI behind feature flags |
| Swift 6 concurrency churn | Rework in the store/git layers | `actor` boundaries decided in P4, not retrofitted |

---

## 10. Suggested first slice

If the goal is a demoable build rather than a finished app:

**P0 → P1 → P2 → P4 (subset) → P7 steps 1–2 → P9 → P10 → P11 (read-only).**

That is: open a repo, list tasks in groups, open a task, edit and save, see the
commit appear. It exercises the format end to end and proves both risky
assumptions — the storage location and the commit layer — before the UI grows.

Estimated shape, assuming one experienced Swift developer:

| Phase | Effort |
|---|---|
| P0 | 2–3 days |
| P1–P5 | 2.5 weeks |
| P6 | 3–4 days |
| P7 (steps 1–4) | 1.5 weeks |
| P8 (subset) | 3 days |
| P9–P11 | 4–5 weeks |
| P12–P15 | 3–4 weeks |
| P16 | 1 week |

Roughly 13–15 weeks to a full 1.0, with a usable build around week 6.

---

## 11. Open questions

1. **D1 license** — can the org ship outside the App Store, and is the org the
   sole copyright holder?
2. **D5** — is "repo in the app container, visible in Files" acceptable, or is
   picking an existing folder in Files a hard requirement?
3. **Scope of 1.0** — is the board + detail + quick add + HTTPS sync slice
   enough, or does the release need SSH and the conflict UI?
4. **Team** — one Swift developer or more? Determines whether P9–P14 run in
   parallel.
