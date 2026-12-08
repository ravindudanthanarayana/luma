# Architecture

The app is split in two. **LumaKit** (a Swift package) holds everything that reads the system, decides what is safe and closes apps. It has no SwiftUI code and is fully unit-tested. **The app target** holds only SwiftUI views, the menu bar extra, the app entry point and AppKit glue.

```
┌──────────────────────── App target (SwiftUI) ─────────────────────────┐
│ LumaApp           Window · Settings (tabs) · MenuBarExtra · About     │
│ RootView ─ Overview · Background Apps · Protected Apps · Activity     │
│ PurgeFlowSheet (review → progress → report) · MenuBarView (Quick Review)
│ CommandLineReport (--what-if)   AppDelegate (notifications, lifecycle)  │
└──────────────────────────────┬────────────────────────────────────────┘
                               │ @Observable, @MainActor
┌──────────────────────────────▼──── LumaKit ─────────────────────┐
│ Controllers/AppModel      scan state, auto-refresh, review, Quick Review,│
│                           single Quit, re-validation, history records   │
│ Services/                                                              │
│   ApplicationScanner      combines the readers below into a ScanResult  │
│   ProtectionManager       pure classification: protected vs candidate   │
│   ApplicationTerminator   graceful quit, timeout, PID-reuse guard       │
│   ProcessMonitor          libproc: pids, parents, footprint, CPU time   │
│   WindowMonitor           CGWindowList: which pids have on-screen windows
│   MemoryMonitor           host_statistics64, swap, pressure level       │
│   WhitelistManager        Always Protect list (JSON)                    │
│   HistoryStore            Activity (JSON, capped at 300)                │
│   AppSettings             UserDefaults-backed preferences               │
│   NotificationManager     local notifications                           │
│ Models/                   ApplicationInfo, ProcessRecord/Table,         │
│                           MemoryStatistics, WindowSnapshot,             │
│                           ClassifiedApp, ProtectionRules, ActivityRecord│
│                           SystemStatus (plain-language Overview status) │
└────────────────────────────────────────────────────────────────────────┘
```

## Data flow of one scan

1. `WorkspaceApplicationProvider` copies `NSWorkspace.runningApplications` into `Sendable` `ApplicationInfo` values on the main actor.
2. In parallel: `WindowMonitor` reads the on-screen window list (owner PID, layer, bounds, alpha only), `ProcessMonitor` reads every process with `proc_listallpids` / `proc_pidinfo` / `proc_pid_rusage`, and `MemoryMonitor` reads `host_statistics64`.
3. `CPUSampler` (an actor) turns cumulative CPU time into a percentage since the previous scan.
4. `ProtectionManager.classify` applies the rules and returns `[ClassifiedApp]`, each either `.protected([reasons])` or `.candidate(kind)`, with memory summed over helper processes it started.

Every reader sits behind a protocol (`ApplicationProviding`, `WindowProviding`, `ProcessProviding`, `MemoryProviding`, `ApplicationTerminating`, `Notifying`). Tests use a mock system without touching real apps.

## Protection rules

Implemented in `ProtectionManager` and `ProtectionRules`, in this order:

1. **Direct reasons**: this app; Always Protect list (bundle ID, path, or name); frontmost app; on-screen window; Dock (`.regular` activation policy); window list unreadable (fail safe: protect everything); built-in categories (macOS, security, hardware/input/audio/display, developer tools, system utilities); extensions/XPC services/bundle-less processes; anything with a shell or terminal process among its ancestors.
2. **Group spreading**, repeated until nothing changes: same outer `.app` container, bundle-ID family (`com.vendor.App` ↔ `com.vendor.App.Helper`), or started by a protected app. macOS background agents and app extensions don't spread protection, because they launch many unrelated helpers.
3. **Candidates**: everything else. `.prohibited` apps are *background agents*; `.accessory` apps are *menu bar or agent apps*.

What is never closed comes from two places: the user's **Always Protect** list (bundle IDs) and the built-in `ProtectionRules.default`, which lists macOS bundle-ID prefixes and keywords for developer tools, security, hardware and productivity utilities. Name-only entries still work (`WhitelistEntry` with no bundle ID or path matches the process name).

## Safety contract

Enforced in `AppModel` and `ApplicationTerminator`, each point covered by a test:

- Nothing is closed without explicit confirmation: the review sheet, the Quick Review alert, the single-quit dialog, or the user's own Settings choice to skip the Quick Review alert.
- `setSelection` can't add protected PIDs; only candidates from the review can be selected.
- Right before closing, a fresh scan re-classifies every selected app. Apps that quit, were replaced (PID reuse, detected by bundle ID and launch date) or became protected are skipped and recorded.
- In What If mode the terminator is never called.
- `ApplicationTerminator` refuses PID ≤ 1, its own PID, `com.apple.*` and system paths regardless of what it's asked. It uses `NSRunningApplication.terminate()` (a normal Quit), waits up to 5 s, and reports refusals. `SIGTERM` is sent only if the user turned it on; `SIGKILL` is never used.

## Concurrency and performance

- Swift 6 language mode with strict concurrency, zero warnings.
- UI state is `@MainActor @Observable`; scan data is `Sendable` value types; system reads run concurrently with `async let`.
- Auto-refresh runs only while the main window is actually visible (window occlusion tracking) or the menu bar panel is open. It stops entirely otherwise. The default interval is 5 s and can be changed in Settings.
- Measured on an M1-class Mac (16 GB, about 700 processes, 145 running apps): one refresh costs about 300 ms of CPU while the Overview is showing (about 5–6% of one core at the 5 s default) and about 180–200 ms on the other tabs (about 3%). Activity Monitor showed 2.5% average. CPU use is 0% while the window is hidden, covered or closed. `--what-if` from the command line takes about 0.4–0.8 s.
- `NSRunningApplication` property reads cost about 0.4 ms each (Launch Services round trips), so app details are cached by PID plus process start time and read off the main thread. Icons are cached by path. Disk writes happen only when the whitelist or history changes.

## Persistence

| Data | Where | Format |
| --- | --- | --- |
| Always Protect list | `~/Library/Application Support/Luma/whitelist.json` | JSON, written atomically |
| Activity | `…/history.json` | JSON, newest first, capped at 300 entries |
| Settings | `~/Library/Preferences/local.luma.Luma.plist` | UserDefaults |

A corrupt file is ignored on load and never overwritten until the user changes something. SwiftData wasn't used: two small JSON files are simpler, easy to inspect, and trivial to delete on uninstall.

## Build configuration

- Deployment target macOS 14.0; Liquid Glass APIs (`glassEffect`, `.glass`/`.glassProminent` button styles, `GlassEffectContainer`) behind `#available(macOS 26, *)` with material fallbacks (`Views/Components/Glass.swift`).
- Not sandboxed: the App Sandbox doesn't allow asking other apps to quit. Hardened Runtime is on. No entitlements are needed.
- Universal binary (`ARCHS = arm64 x86_64`, `ONLY_ACTIVE_ARCH = NO` in Release).
- The Xcode project uses folder-synchronized groups, so files added under `Luma/` are picked up automatically.

## Status messages

`SystemStatus.evaluate` turns a scan into the Overview's headline. It uses only measured inputs: macOS's memory-pressure level, the number of apps listed for review, and whether the window list could be read.

- Normal pressure: "Everything looks good." or "Your Mac is doing just fine."
- Elevated pressure: "Memory is in high demand."
- Critical pressure: "Your Mac is short on memory."
- Unknown pressure: no health claim at all.
- Window list unreadable: says so; nothing is offered for closing.

Tests check that pressure is never described as fine, and that no message promises speed or freed memory.

## Interface

- Dark appearance by default; light or match the system in Settings. Brand accent: a calm blue (`AccentColor` asset, separate dark and light values). The memory ring uses two tones of the accent, neutral grey and one warm colour for the background-app estimate.
- Liquid Glass (`glassEffect`, `.glass` / `.glassProminent` button styles) on macOS 26 and later, with material fallbacks on macOS 14 and 15 (`Views/Components/Glass.swift`).
- Technical detail is behind disclosure: **Memory Details** on the Overview, PID and CPU as optional table columns, and bundle ID, PID and path on hover in the review sheet.
- Brand: `Views/Components/Brand.swift` (name, tagline, template menu bar mark). The app icon is drawn by `scripts/make_icon.swift`.
