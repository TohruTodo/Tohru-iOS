# TohruWidget

The widget source lives outside `Tohru/Tohru/` because it declares `@main` for
the extension target. Adding it to the app target would collide with
`TohruApp`'s `@main`.

The project file is Xcode 27's JSON format (`project.xcproj`), which is not
documented well enough to hand-edit safely, so the target is created in Xcode:

1. **File → New → Target… → Widget Extension.**
   - Product name: `TohruWidget`
   - Uncheck *Include Configuration App Intent* (the widget uses a static
     configuration).
2. Delete the template files Xcode generates (`TohruWidget.swift`,
   `TohruWidgetBundle.swift` or similar) from the `TohruWidget` group.
3. Add `TohruWidget/TohruWidget.swift` to the **TohruWidget** target only.
4. Add `Tohru/Tohru/Model/Persistence/WidgetSnapshot.swift` to **both** targets (app and
   widget). It is the shared snapshot model and the App Group reader.
5. Set the widget target's **Minimum Deployment** to iOS 27.0.
6. **App Groups** capability on both targets, group id:
   `group.io.github.tohrutodo.tohru`
   (it must match `WidgetSnapshotStore.appGroup`).
7. Build and add the widget from the Home Screen gallery.

## How data arrives

`TaskStore.persist()` writes a small `WidgetSnapshot` (open count, done count,
five most recently updated open titles) into the App Group's
`UserDefaults`. The widget reads it in `getTimeline` and reloads on the next
timeline request.

The app does not call `WidgetCenter.shared.reloadAllTimelines()` yet: doing so
on every save would wake the widget on every keystroke-level change. If you
want the widget to refresh immediately, add a throttled call in
`TaskStore.persist()` — for example at most once every five minutes.

Without the App Group entitlement the writes are silently skipped and the
widget shows zeros; nothing else breaks.
