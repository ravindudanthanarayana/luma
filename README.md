<p align="center"><img src="Documentation/icon_1024.png" width="128" alt="Luma icon"></p>

<h1 align="center">Luma</h1>

<p align="center"><b>A calmer Mac starts here.</b></p>

<p align="center"><img src="Documentation/screenshots/overview_dark.png" width="760" alt="Luma's Overview: a plain-language status, memory in use, and the apps running in the background"></p>

## Your Mac isn't slow. It's just doing too much.

Background apps quietly use your Mac's resources and stay running long after you've stopped needing them. Updaters, sync helpers and menu bar utilities you forgot you had all add up.

Luma helps you **see what's running**, **keep what matters**, and **close what doesn't**. Every step is yours to approve.

- **Know where you stand.** One clear sentence tells you how your Mac is doing, based on what macOS itself reports. When everything's fine, Luma says so.
- **See what's running in the background,** and why each app is listed.
- **Keep what matters.** Anything with a window open, anything in your Dock, your tools, your security software and macOS itself are protected automatically. Add your own favourites to **Always Protect**.
- **Close the rest on your terms.** Review the list, untick anything you want to keep, then confirm. Apps are asked to quit normally so they can save. Nothing is ever force quit.
- **Try it first.** Turn on **What If** to see exactly what would happen without closing anything.

Luma won't promise you a faster Mac. Closing apps you don't need can give memory back to the apps you're using, but how much depends on what's running and how macOS manages it. Luma shows the real numbers, before and after.

## Install

1. Open **`Luma-1.0.0.dmg`**.
2. Drag **Luma** onto **Applications**.
3. Open Luma from Applications.

**The first time you open it**, macOS may say it can't check the app for malicious software. This build isn't notarized by Apple yet (see [Signing](#signing-and-gatekeeper)). Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. You only need to do this once.

**Requirements:** macOS 14 Sonoma or later, on Apple silicon or Intel. On macOS 26 and later Luma uses Liquid Glass; earlier versions get the standard translucent look.

**Permissions:** none. Luma doesn't need Accessibility or Screen Recording access. macOS asks once whether Luma may show notifications.

## How Luma works

Luma has four places:

| | |
| --- | --- |
| **Overview** | How your Mac is doing right now, how much memory is in use, and which apps are worth a review. Open **Memory Details** for the full breakdown. |
| **Background Apps** | Everything running with no window and no Dock icon, with the reason it's listed and how much memory it uses. Right-click the column header for PID and CPU. |
| **Protected Apps** | Everything Luma will never close, and why. |
| **Activity** | What you've reviewed and closed, with memory measured before and after. It stays on your Mac. |

Settings (⌘,) has your appearance (dark by default, or light, or match your Mac), the Always Protect list, privacy details and What If.

**The menu bar.** Luma's ring in the menu bar shows the same status at a glance and offers **Quick Review**: the same list and the same confirmation, without opening the window.

### What Luma protects automatically

An app is never closed if any of these is true:

- It has a window on screen, or it's in the Dock (even when hidden or minimised).
- It's the app you're using.
- It's part of macOS.
- It's an essential tool: password managers, VPNs, security software; audio, display, keyboard, mouse and battery utilities; terminals, code editors, Docker, Xcode.
- It's running inside a terminal (your dev servers keep running).
- It belongs to a protected app (helpers, or apps it started).
- You added it to **Always Protect**.

Everything else with no window and no Dock icon is listed for review:

- **Helpers with no window**: updaters, sync services, crash reporters.
- **Apps that may have a menu bar icon.** macOS doesn't tell other apps which menu bar icon belongs to which app, so Luma says so instead of guessing.

Many background apps are useful. Luma lists them so you can decide. It doesn't decide for you.

### Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| ⇧⌘⌫ | Review Background Apps… |
| ⌘R | Check again |
| ⇧⌘W | What If on or off |
| ⌘1 – ⌘4 | Overview, Background Apps, Protected Apps, Activity |
| ⌘, | Settings |

### About the numbers

Memory figures come from macOS and match Activity Monitor. The memory shown next to background apps is an **estimate** of what they use right now. macOS may keep, compress or immediately reuse memory, so closing apps never frees an exact amount. After you close apps, Luma shows the *measured* change.

### Command line

```bash
/Applications/Luma.app/Contents/MacOS/Luma --what-if          # readable report
/Applications/Luma.app/Contents/MacOS/Luma --what-if --json   # JSON
```

This is read-only. It prints what a review would list, then exits without closing anything.

## Privacy

Everything stays on your Mac. Luma has no network code, no analytics and no telemetry. It reads which apps are running, how much memory and CPU they use, and whether they have a window on screen. It never reads window titles or contents.

## Uninstall

Double-click **Uninstall.command** in the DMG. Or do it by hand:

1. If you turned on **Open at login** in Settings, turn it off. Then quit Luma.
2. Drag Luma from Applications to the Bin.
3. Delete `~/Library/Application Support/Luma` (your Always Protect list and activity).
4. Optionally, run `defaults delete local.luma.Luma` to remove the preferences.

Nothing else is installed: no daemons, no helpers, and no login items unless you turn one on.

## Limitations

- **Menu bar icons can't be matched to apps.** macOS draws them and doesn't say who owns which, so Luma labels these apps honestly instead.
- **Only apps are listed.** Plain Unix daemons and command-line tools never appear, by design. That's also what keeps system services out of reach.
- **Some helpers start again on their own.** Updaters managed by `launchd` may relaunch soon after they quit. That's set by the app's developer. Turn it off in the app's own settings, or in System Settings → General → Login Items & Extensions.
- **Apps can decline to quit**, for example while asking you to save. Luma reports this and never forces them.

---

## For developers

Requires Xcode 16 or later. Built and tested with Xcode 27.2.

```bash
scripts/build.sh              # tests, universal Release build, then dist/Luma-<version>.dmg
scripts/build.sh --skip-tests
```

You can also open `Luma.xcodeproj` and use ⌘R to run or ⌘U to test, or run `cd Packages/LumaKit && swift test`.

```
Luma.xcodeproj       Xcode project (app target and shared scheme)
Luma/                SwiftUI app: entry point, views, brand, assets
Packages/LumaKit/    Swift package: models, system monitors, protection rules,
                     status, termination, persistence and app state, plus tests
scripts/             build.sh, make_icon.swift, and the DMG extras
Documentation/       architecture, test report, screenshots
```

See [Documentation/ARCHITECTURE.md](Documentation/ARCHITECTURE.md) and [Documentation/TEST_REPORT.md](Documentation/TEST_REPORT.md).

### Signing and Gatekeeper

Without credentials, the build script **ad-hoc signs** the app. It runs on the Mac that built it; on other Macs, people approve it once (Privacy & Security → Open Anyway). To make a build that opens normally everywhere, sign it with a Developer ID and notarize it:

```bash
xcrun notarytool store-credentials my-notary-profile   # once
DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" NOTARY_PROFILE=my-notary-profile scripts/build.sh
```

### Before distribution

"Luma" is a working name. Before you publish, check that the trademark, domain and App Store name are available, and replace the placeholder bundle ID `local.luma.Luma` with one for a domain you control. See [LICENSING.md](LICENSING.md).

## License

No licence has been chosen yet. See [LICENSING.md](LICENSING.md).
