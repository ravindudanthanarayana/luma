# Test Report: Luma for macOS 1.0.0 (build 1)

Test machine: Apple Silicon (M1-class) Mac with 16 GB of RAM, running macOS 27.2.1, Xcode 27.2 and Swift 6.4.2.
Everything below was actually run on this machine. Anything that wasn't run is listed under **Not verified**.

## 1. Automated tests: 66 of 66 passed

Command: `swift test` in `Packages/LumaKit`. The suite was also run through the Xcode scheme (`xcodebuild test`, ⌘U).
Result: `Test run with 66 tests in 8 suites passed after 14.6 seconds.` (final run, from `scripts/build.sh`).

| File | Tests | What it covers |
|---|---|---|
| ProtectionManagerTests.swift | 25 | Each protection rule: visible window, active app, Dock app, macOS, security, hardware and input methods, developer tools, terminals, whitelist. It also covers spreading protection across process groups (helpers, child processes, apps started inside a terminal), the case where Apple parents don't protect their children, and the case where a Finder extension doesn't protect its host app. Also: what happens when the window list is unreliable (nothing becomes eligible), and regressions for the over-broad "monitor" and "input" keywords. |
| SystemStatusTests.swift | 6 | The Overview's status sentence follows the data. Normal pressure gives "Everything looks good." or "Your Mac is doing just fine."; elevated or critical pressure is never described as fine or good; unknown pressure makes no health claim; an unreadable window list overrides everything. No message contains "faster", "speed", "free up" or "will free". |
| AppModelTests.swift | 16 | The review flow: scan, review, confirm and execute, using a **mock terminator**. It checks that only the ticked apps close, an app that became protected between review and confirm is skipped, a simulation closes nothing, Quick Review consent is required, refusals are reported, history is written, and the summary text is correct. |
| PersistenceTests.swift | 15 | The whitelist is saved and reloaded and never removed automatically; duplicates are rejected; matching by bundle ID, path and name works. History ordering, the 300-entry cap and clearing work. Settings defaults are checked (including dark as the default appearance). Dates round-trip with fractional seconds. Read-only checks run against the real system: process list, memory statistics, window list, and the consistency of the app-details cache. |
| TerminationIntegrationTests.swift | 4 | These use **throwaway fixture apps compiled during the test**, and only those are closed. The real scanner and terminator close a fixture app. A fixture app that refuses to quit is reported as refused and not killed. A PID-reuse guard refuses to act when the bundle ID or launch date has changed. `AppModel.quit` closes only the fixture. |

No test closes, signals or otherwise touches any application other than the fixture apps it creates itself.

## 2. Build and packaging

| Check | Result |
|---|---|
| `scripts/build.sh`: tests, then a universal Release build, then a DMG | Succeeded |
| Architectures (`lipo -archs`) | `x86_64 arm64` |
| Bundle ID, version, build, minimum macOS | `local.luma.Luma`, 1.0.0, 1, 14.0 |
| Code signature (`codesign -dv`) | `Signature=adhoc`, hardened runtime, no Team ID. **Not Developer ID signed.** |
| Gatekeeper (`spctl -a`) | `rejected`. This is expected: the app isn't notarized because no Developer ID certificate is available on this machine. |
| DMG | `dist/Luma-1.0.0.dmg`, 2.3 MB, `hdiutil verify` passed. It contains Luma.app, an Applications link, `Read Me.txt` and `Uninstall.command`. |
| DMG SHA-256 | `fb814066d88705ce560bab4e059eb0412e7fb1c70ffb1ead799c1bd533b4789a` |

## 3. Running the real app (the copy taken out of the DMG)

| Check | Result |
|---|---|
| `--what-if`, arm64 | Ran. Reported 150 running apps: 6 to review and 144 protected. |
| `--what-if`, x86_64 under Rosetta (`arch -x86_64`) | Ran with the same counts. |
| `--what-if --json` | The output is valid JSON with `simulation: true`. |
| Each of the 4 sections (Overview, Background Apps, Protected Apps, Activity) in dark (default) and light | All 8 combinations launched and rendered without crashing. |
| Settings window (tabs) | Opens and renders the General tab. The other tabs weren't clicked through. |
| Menu bar | The Luma mark appears in the menu bar while the app runs and is gone after it quits. The panel itself wasn't opened. |
| Review sheet (dark; light checked before the redesign) | Renders correctly, with reasons per app,, with groups, ticks and an estimate labelled as an estimate. |
| What If simulation, confirmed in the GUI | Shows a report saying "would close", closes nothing, and the record is saved to Activity History. |
| History persists across relaunches | Yes. |
| The menu bar icon appears | Yes. |
| Protected apps never closed | Checked by the unit and integration tests above, and by the live `--what-if` result: every visible app, terminal, developer tool and macOS process was classified as protected. |

## 4. Performance (measured)

| State | CPU |
|---|---|
| Window visible, Overview tab, refreshing every 5 s (the default) | about 300 ms per refresh, which is about 5–6% of one core. Activity Monitor showed about 2.5%. |
| Window visible, other tabs | about 180–200 ms per refresh, which is about 3% |
| Window hidden, minimised, covered or closed | 0%, because refreshing stops completely |

## 5. Bugs found during testing and fixed

1. The "monitor" keyword protected an unrelated ChatGPT helper, and "input" was also too broad. Both were narrowed and covered by regression tests.
2. A Finder Sync extension spread protection to its host app. System-managed bundles no longer spread protection.
3. The app used about 55% CPU while its window was visible. The causes were repeated `NSRunningApplication` lookups on the main thread, gradient strokes drawn on the CPU, `ViewThatFits` measuring both layouts, and the ring animating on every refresh. All of these were fixed; the figures in section 4 are measured after the fixes.
4. Auto-refresh never started on this macOS: `occlusionState` reported raw value 8192 for a visible window. Visibility detection was rewritten.
5. The Background tab crashed ("No Observable object of type AppModel found") because of a custom layout wrapper. The wrapper was removed and the environment is now passed explicitly.
6. ISO 8601 dates lost precision in history. They are now stored with fractional seconds.

## 6. Not verified

- A **real** (non-What If) review confirmed through the GUI. This wasn't done so that none of your own apps would be closed. The real terminate path is covered only by the fixture-app integration tests.
- Clicking through the menu bar Quick Review panel and its notification.
- Dragging the app into `/Applications` from the mounted DMG. The app was tested from a copy instead.
- An Intel Mac. The x86_64 slice was tested only under Rosetta.
- macOS 14 and 15. The fallback code paths compile but weren't run.

## 7. Rebrand to Luma (rerun after the redesign)

Name, bundle ID (`local.luma.Luma`), icon, copy, navigation (four sections, Settings in its own window) and Overview were redesigned. The tests, the universal build, the DMG and the smoke tests above were all rerun on the final build. A scan of the whole app bundle found no earlier name, bundle ID or owner string.
