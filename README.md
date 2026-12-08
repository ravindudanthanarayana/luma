<p align="center"><img src="Documentation/icon_1024.png" width="128" alt="Luma app icon"></p>

<h1 align="center">Luma</h1>

<p align="center"><b>A calmer Mac starts here.</b><br>
<a href="https://ravindudanthanarayana.github.io/luma/">Website</a> · <a href="https://github.com/ravindudanthanarayana/luma/releases/latest/download/Luma.dmg">Download for macOS</a><br>
A native macOS background activity manager, built with Swift and SwiftUI.</p>

<p align="center"><img src="Documentation/screenshots/overview_dark.png" width="760" alt="Luma's Overview in dark mode: a plain-language status, memory in use, and the apps running in the background"></p>

---

## About Luma

> **Your Mac isn't slow. It's just doing too much.**

Background apps quietly use your Mac's resources and keep running long after you need them. Updaters, sync services, crash reporters and menu bar helpers start on their own, and you can't see most of them: they have no window and no Dock icon.

Luma shows you what's running in the background, explains why each app is listed, and helps you close what you don't need. Apps you're using, your tools and macOS itself are protected.

**How Luma differs from "RAM cleaners"**

| Traditional memory cleaners | Luma |
| --- | --- |
| Promise faster performance or "freed" gigabytes | Makes no performance promises; shows measured figures and labels estimates as estimates |
| Close or purge things automatically | Never closes anything without your confirmation |
| Force-quit processes | Asks apps to quit normally, so they can save first; never force quits |
| Treat everything in the background as waste | Protects apps in use, essential tools and macOS, and lets you protect anything else |

macOS already manages memory well. Luma adds visibility and control. It doesn't replace the system's memory management.

## Contents

- [Key features](#key-features)
- [Compatibility](#compatibility)
- [Installation](#installation): download, build or run from Xcode
- [Privacy and security](#privacy-and-security)
- [Safety philosophy](#safety-philosophy)
- [How it works](#how-it-works)
- [Project structure](#project-structure)
- [Development](#development)
- [Contributing](#contributing)
- [Roadmap](#roadmap)
- [Enjoying Luma?](#-enjoying-luma)
- [License and ownership](#license-and-ownership)

## Key features

Everything in this section is implemented in the current code, and covered by the test suite or checked in the running app (see [Documentation/TEST_REPORT.md](Documentation/TEST_REPORT.md)).

| Feature | What it does |
| --- | --- |
| **Plain-language status** | The Overview opens with one sentence based on macOS's own memory-pressure level, for example *"Your Mac is doing just fine."* or *"Memory is in high demand."* It never describes the Mac as fine when macOS reports pressure. |
| **Background app detection** | Lists every app with no window on screen and no Dock icon. Each app shows its icon, memory and the reason it's listed: *Helper with no window* or *May have a menu bar icon*. |
| **Protected apps** | Apps in use, essential tools and macOS are never offered for closing. The Protected Apps section shows each one and the reason it's protected. |
| **Review Background Apps** | Opens a list of background apps. You untick what you want to keep, confirm, and get a summary. Each app is checked again right before closing. |
| **Quit a single app** | Quit one background app from its row (hover, or right-click), with a confirmation. |
| **Menu bar and Quick Review** | A menu bar item shows the status at a glance and offers Quick Review: the same list and confirmation, without opening the window. It sends a notification with the result. |
| **What If** | A simulation mode (flask button, or ⇧⌘W). Reviews and quits only report what *would* happen; nothing is closed. |
| **Memory statistics** | Memory in use, available memory, memory pressure, and an Activity Monitor–style breakdown (app, wired, compressed, cached, swap) under **Memory Details**. |
| **Always Protect** | Your own list of apps that are never closed. Add apps with a file picker or from the running apps. Matched by bundle identifier. Entries stay until you remove them. |
| **Activity** | A local history of checks, closes, quits and What If results, with memory measured before and about 2 seconds after. |
| **Appearance** | Dark by default; Light or Match System in Settings. Liquid Glass on macOS 26 and later. |
| **Command-line report** | `Luma --what-if` (add `--json` for JSON) prints a read-only report of what a review would list, then exits. |
| **Offline and private** | No network code, no accounts, no analytics, no telemetry. |

## Compatibility

### macOS versions

The app and its package target **macOS 14.0** (`MACOSX_DEPLOYMENT_TARGET = 14.0`, `platforms: [.macOS(.v14)]`). It has only been tested on macOS 27.2.1.

| macOS version | Status | Notes |
| --- | --- | --- |
| macOS 27 | **Tested** (27.2.1) | Full Liquid Glass interface |
| macOS 26 Tahoe | Supported, not yet tested on 26 itself | Liquid Glass APIs are enabled from macOS 26 (`#available(macOS 26, *)`) |
| macOS 15 Sequoia | Supported by the deployment target, not tested | Standard translucent materials instead of Liquid Glass |
| macOS 14 Sonoma | Minimum version, not tested | Material fallbacks; the refresh icon pulses instead of rotating |
| macOS 13 and earlier | Not supported | Below the deployment target |

**Recommended:** macOS 26 or later, for the Liquid Glass interface.

### Hardware and architecture

Release builds made with `scripts/build.sh` are **universal binaries**: one app with `arm64` and `x86_64` slices. The script checks for both with `lipo` and stops if either is missing.

| Architecture | Status |
| --- | --- |
| Apple silicon (arm64) | Built and **tested** on an M1 Mac |
| Apple silicon M2, M3, M4 and later | Runs the same `arm64` slice; not tested on each chip |
| Intel (x86_64) | Built. The `x86_64` slice was run under Rosetta 2 (command-line report), not on Intel hardware |
| Universal binary | **Yes**, verified with `lipo -archs`: `x86_64 arm64` |

## Installation

> **Looking for the installer?** It isn't in the repository's file list. It's attached to each [**Release**](https://github.com/ravindudanthanarayana/luma/releases). The direct link to the newest version is always **[Luma.dmg](https://github.com/ravindudanthanarayana/luma/releases/latest/download/Luma.dmg)**.

| Your situation | Use |
| --- | --- |
| You just want to use Luma | [Option A: Download and install](#option-a-download-and-install) |
| You'd rather build it yourself | [Option B: Make the installer yourself](#option-b-make-the-installer-yourself) |
| You're a developer and want to run it from Xcode | [Option C: Run from Xcode](#option-c-run-from-xcode) |

Luma needs **macOS 14 Sonoma or later**, and runs on Apple silicon and Intel Macs.

### Option A: Download and install

**1. Download the installer**

Click **[Download Luma.dmg](https://github.com/ravindudanthanarayana/luma/releases/latest/download/Luma.dmg)**. It's saved to your **Downloads** folder.

You can also get it from the [website](https://ravindudanthanarayana.github.io/luma/), or from **Assets** under the newest version on the [Releases page](https://github.com/ravindudanthanarayana/luma/releases).

**2. Copy Luma into Applications**

1. Open **Downloads** and double-click **`Luma.dmg`**. A window opens with the Luma icon and an **Applications** folder.
2. **Drag the Luma icon onto the Applications folder**, and wait a moment while it copies.
3. Close the window. In the Finder sidebar, click the eject button ⏏ next to **Luma**.
4. You can now delete `Luma.dmg` from Downloads.

**3. Open Luma the first time**

This step is needed only once. Luma is an independent app distributed through GitHub rather than notarized by Apple, so macOS asks you to confirm that you trust it.

> Only allow a copy of Luma you downloaded from the [official releases page](https://github.com/ravindudanthanarayana/luma/releases) or the [Luma website](https://ravindudanthanarayana.github.io/luma/).

1. Open **Applications** in Finder and double-click **Luma**.
2. macOS says **"Luma" Not Opened**. Click **Done**, *not* Move to Bin.
3. Open **System Settings** from the Apple menu, then **Privacy & Security** in the sidebar.
4. Scroll down to the **Security** section. You'll see *"Luma" was blocked to protect your Mac.* Click **Open Anyway**.
5. Enter your Mac password, or use Touch ID. If macOS asks again, click **Open Anyway**.

From now on, Luma opens normally.

> **On macOS 14 Sonoma** you can do this more quickly: Control-click Luma in Applications, choose **Open**, then click **Open** again.

**4. You're done**

Luma opens on the **Overview**, and its ring icon appears in the menu bar. To keep Luma in the Dock, Control-click its Dock icon and choose **Options → Keep in Dock**.

Luma doesn't ask for any special access. The only prompt you may see is about notifications, the first time Quick Review has something to report. Allowing them is optional.

### Option B: Make the installer yourself

This makes the same `Luma.dmg` on your Mac. A copy you build yourself opens without the security step above.

**1. Install Xcode (once)**

1. Install **Xcode** from the [Mac App Store](https://apps.apple.com/app/xcode/id497799835). It's free, but large, so the download can take a while.
2. Open Xcode once. Agree to the licence and let it install its components, then quit Xcode.

**2. Build Luma**

1. Open **Terminal**: press ⌘ Space, type *Terminal*, then press Return.
2. Copy and paste these three lines, then press Return:

   ```bash
   git clone https://github.com/ravindudanthanarayana/luma.git
   cd luma
   scripts/build.sh
   ```

3. Wait a few minutes. The script runs Luma's tests, builds the app for Apple silicon and Intel, and makes the installer. When it's done, the last lines show the path of the DMG:

   ```
   ==> Done
   DMG: …/luma/dist/Luma.dmg (2.3M)
   ```

**3. Install it**

1. Type `open dist` in the same Terminal window and press Return. Finder opens the folder that contains **`Luma.dmg`**.
2. Continue with [Option A, step 2](#option-a-download-and-install).

> The tests start a few tiny, invisible test apps and close them again. They never touch your own apps.

### Option C: Run from Xcode

```bash
git clone https://github.com/ravindudanthanarayana/luma.git
cd luma
open Luma.xcodeproj
```

In Xcode, choose the **Luma** scheme and press **⌘R**.

<details>
<summary><b>Developer details: requirements, command-line builds, signing</b></summary>

- **Requirements:**
  - macOS 14 or later.
  - Xcode 16 or later; the project uses Xcode 16's synchronized folder format. Developed with Xcode 27.2.
  - Swift 6 language mode with `swift-tools-version: 6.0`. Developed with Swift 6.4.2.
  - No third-party dependencies.
- **Debug build:**

  ```bash
  xcodebuild -project Luma.xcodeproj -scheme Luma -configuration Debug build
  ```

- **Skip the tests:** `scripts/build.sh --skip-tests`
- **Signing:** `scripts/build.sh` signs ad-hoc by default. That's how releases are built today, so no paid Apple Developer account is needed. If you have a Developer ID, the script can also sign and notarize, so that downloads open without the security step:

  ```bash
  xcrun notarytool store-credentials my-notary-profile    # once
  DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)" NOTARY_PROFILE=my-notary-profile scripts/build.sh
  ```

</details>

### Updating

Quit Luma: click its menu bar icon, then **Quit**. Then install the new version in the same way, and choose **Replace** when Finder asks. Your settings, Always Protect list and Activity are kept.

### Uninstalling

- **The easy way:** open the Luma DMG and double-click **Uninstall.command**. It removes the app, its settings and its data.
- **By hand:**
  1. If you turned on **Open at login**, turn it off in Luma's Settings.
  2. Quit Luma.
  3. Drag Luma from Applications to the Bin.
  4. Delete the folder `~/Library/Application Support/Luma`. In Finder, choose **Go → Go to Folder…** and paste the path.

### Troubleshooting

| Problem | What to do |
| --- | --- |
| I can't find the DMG on GitHub | Look on the [Releases page](https://github.com/ravindudanthanarayana/luma/releases), not in the file list. If it's empty, use [Option B](#option-b-make-the-installer-yourself). |
| "Luma" Not Opened, with no Open Anyway button | Try to open Luma once first. The button appears in **Privacy & Security** only after macOS has blocked the app, and only for about an hour. |
| "Luma is damaged and can't be opened" | Delete it, then download it again. Don't open it from inside a ZIP or a cloud folder. |
| `git: command not found` in Terminal | Run `xcode-select --install`, follow the prompts, then try again. |
| The build stops with an Xcode error | Open Xcode once to finish installing its components, then run `scripts/build.sh` again. |
| I can't see Luma in the menu bar | Check that **Settings → General → Show Luma in the menu bar** is on. On a MacBook with a notch, the icon may be hidden when the menu bar is full; quit an app with a menu bar icon, or use Luma's window instead. |

## Privacy and security

- **No telemetry, no network access.** Luma contains no networking code and sends nothing anywhere.
- **Minimal data, kept locally.** Your Always Protect list and Activity are stored as `whitelist.json` and `history.json` in `~/Library/Application Support/Luma`. Preferences go in the standard preferences file for `local.luma.Luma`.
- **What Luma reads:** which apps are running, their memory and CPU use, their parent processes, and whether they have a window on screen (owner, size and layer only). It never reads window titles or contents.
- **No administrator rights.** Luma runs as a normal user app. It installs no daemons or helpers and uses only public macOS APIs.
- **Permissions:**

  | Permission | Requested? | Why |
  | --- | --- | --- |
  | Notifications | Yes, the first time Quick Review sends a result | To tell you what Quick Review did. You can turn notifications off in Settings. |
  | Open at login | Only if you turn it on in Settings | Registers Luma with `SMAppService`. macOS may show a login-item notice. |
  | Accessibility, Screen Recording | **No** | Not needed. The window list Luma reads doesn't require them. |

- **Hardened runtime** is on. The app isn't sandboxed, because the sandbox doesn't allow reading other processes' details or asking other apps to quit.

## Safety philosophy

Luma assumes that **most background apps are there for a reason**. It never closes an app on its own initiative.

1. **Protected automatically.** An app is never offered for closing if:
   - it has a window on screen;
   - it's in the Dock (even when hidden or minimised);
   - it's the app you're using;
   - it's part of macOS (`com.apple.*` or a system path);
   - it's an essential tool: password managers, VPNs, security software; audio, display, input and battery utilities; terminals, editors, Docker, Xcode;
   - it's running inside a terminal session;
   - it belongs to, or was started by, a protected app.
2. **Your Always Protect list.** Add any app, and Luma leaves it alone permanently. Entries are never removed automatically.
3. **You confirm first.** Every close goes through a review list, a confirmation dialog, or the Quick Review alert. You can turn the Quick Review alert off in Settings; doing so is your standing consent.
4. **Checked again at the last moment.** Just before closing, Luma rescans. Anything that opened a window or became protected in the meantime is skipped.
5. **Graceful quit only.** Apps are asked to quit normally (`NSRunningApplication.terminate()`) and given 5 seconds. An app that declines, for example to ask about unsaved work, is reported, not forced. An optional, off-by-default setting sends one `SIGTERM`. Luma never uses `SIGKILL` or force quit.
6. **Guards against mistakes.** Luma refuses to act on PID 1, on itself, on `com.apple.*` apps or on system paths. It checks the bundle ID and launch date so a reused process ID can't redirect a quit to a different app.
7. **What If.** Try any action in simulation first.

**Limitations to know about**

- macOS doesn't tell other apps which menu bar icon belongs to which app. Apps that may have one are labelled honestly (*May have a menu bar icon*) instead of guessed at.
- Only apps that macOS registers as applications are listed. Command-line tools and Unix daemons never appear, by design.
- Some helpers managed by `launchd` relaunch on their own after quitting. That behaviour is set by their developers.
- Memory figures next to background apps are **estimates**. macOS may keep, compress or reuse memory, so closing apps never frees an exact amount. After a close, Luma shows the *measured* change.

## How it works

Luma is split into two parts:

- **LumaKit** is a Swift package with all the logic. It has no UI code and is unit-tested with mocks.
- **The app target** holds the SwiftUI views and the AppKit glue.

```mermaid
flowchart LR
    subgraph System["macOS (public APIs)"]
        WS["NSWorkspace /<br>NSRunningApplication"]
        PROC["libproc<br>(processes, footprint, CPU)"]
        CG["CGWindowList<br>(on-screen windows)"]
        MACH["Mach host_statistics64<br>+ sysctl (memory, pressure)"]
    end
    subgraph Kit["LumaKit"]
        SCAN["ApplicationScanner"]
        PM["ProtectionManager<br>(pure classification)"]
        STATUS["SystemStatus"]
        MODEL["AppModel<br>(@Observable state)"]
        TERM["ApplicationTerminator<br>(graceful quit)"]
        STORE["JSON stores<br>(Always Protect, Activity)"]
    end
    subgraph App["Luma app (SwiftUI + AppKit)"]
        UI["Window · Menu bar · Settings"]
    end
    WS --> SCAN
    PROC --> SCAN
    CG --> SCAN
    MACH --> SCAN
    SCAN --> PM --> MODEL
    MODEL --> STATUS --> UI
    MODEL <--> UI
    UI -- "you confirm" --> MODEL --> TERM --> WS
    MODEL <--> STORE
```

**Technologies:**

- Swift 6 with strict concurrency
- SwiftUI, with AppKit where needed
- `NSWorkspace` and `NSRunningApplication`
- `libproc`: `proc_listallpids`, `proc_pidinfo`, `proc_pid_rusage`
- `CGWindowListCopyWindowInfo`
- Mach `host_statistics64`, plus the `vm.swapusage` and `kern.memorystatus_vm_pressure_level` sysctls
- UserNotifications and ServiceManagement
- Persistence: JSON files and `UserDefaults`; no database

**What happens during a scan**

1. **Read.** Running apps, all processes, the on-screen window list and memory statistics are read in parallel, mostly off the main thread.
2. **Classify.** `ProtectionManager` applies the protection rules and spreads protection to related processes until nothing changes. It returns each app as either *protected* (with its reasons) or *background*, and sums memory over each app's helper processes.
3. **Summarise.** `SystemStatus` turns memory pressure and the review count into the Overview's sentence.
4. **Refresh only when visible.** Automatic refresh runs only while the window is visible or the menu bar panel is open (every 5 seconds by default). It stops when the window is hidden, covered or closed.
5. **Close.** After you confirm, Luma rescans, skips anything newly protected, and asks the rest to quit in parallel. It measures memory about 2 seconds later and records the result in Activity.

More detail is in [Documentation/ARCHITECTURE.md](Documentation/ARCHITECTURE.md).

## Project structure

```
luma/
├── Luma.xcodeproj/                  Xcode project and shared "Luma" scheme (runs LumaKit tests on ⌘U)
├── Luma/                            The app target
│   ├── App/                         Entry point (LumaApp), menus, app delegate, --what-if report
│   ├── Views/
│   │   ├── Overview/                Status, summary tiles, background preview, Memory Details
│   │   ├── BackgroundApps/          Background Apps table
│   │   ├── ProtectedApps/           Protected Apps table
│   │   ├── History/                 Activity
│   │   ├── Purge/                   Review → progress → summary sheet
│   │   ├── MenuBar/                 Menu bar panel and Quick Review
│   │   ├── Settings/                Settings window (tabs)
│   │   └── Components/              Brand, Liquid Glass helpers, memory ring, formatting, actions
│   └── Resources/Assets.xcassets    App icon and accent colour
├── Packages/LumaKit/                Swift package: all logic, no UI
│   ├── Sources/LumaKit/
│   │   ├── Controllers/AppModel.swift     App state, refresh, review and quit workflows
│   │   ├── Models/                        Apps, processes, memory, rules, status, activity records
│   │   └── Services/                      Scanner, monitors, protection, terminator, persistence, settings
│   └── Tests/LumaKitTests/          Unit and integration tests (mock system and throwaway fixture apps)
├── scripts/
│   ├── build.sh                     Test → universal Release build → sign → DMG (→ optional notarization)
│   ├── make_icon.swift              Draws the app icon
│   └── dmg/                         Read Me and Uninstall.command included in the DMG
├── Documentation/
│   ├── ARCHITECTURE.md              Design and data flow
│   ├── TEST_REPORT.md               What was tested, how, and what wasn't
│   ├── icon_1024.png
│   └── screenshots/
├── .github/                         Issue and pull request templates
├── CONTRIBUTING.md                  How to contribute
├── LICENSING.md                     Licence status and provenance
└── README.md
```

## Development

### Prerequisites

macOS 14 or later and Xcode 16 or later, as listed under [Option C](#option-c-run-from-xcode). There are no package dependencies to install.

### Build and run

```bash
open Luma.xcodeproj                                   # ⌘R to run
xcodebuild -project Luma.xcodeproj -scheme Luma build  # or from the terminal
```

### Run the tests

```bash
cd Packages/LumaKit && swift test                      # 66 tests in 8 suites
# or
xcodebuild test -project Luma.xcodeproj -scheme Luma   # same tests via Xcode (⌘U)
```

The tests use a mock system for the logic. The termination tests compile small throwaway apps at test time and close **only those**. No test touches your own running apps.

### Code expectations

- Swift 6 language mode with strict concurrency; no new warnings.
- Logic belongs in `LumaKit`, behind its existing protocols, with tests. Views stay thin.
- No third-party dependencies, private APIs, network access or telemetry.
- Never close an app without explicit confirmation, and never force quit.
- User-facing text stays plain and calm, and never promises speed or freed memory.

## Contributing

**Luma is open to contributions.** Bug reports, ideas, documentation fixes and code are all welcome.

| I want to… | How |
| --- | --- |
| Report a bug | Open a [bug report](https://github.com/ravindudanthanarayana/luma/issues/new?template=bug_report.md) with your macOS version, your Mac's chip, the steps and what you expected |
| Suggest a feature | Open a [feature request](https://github.com/ravindudanthanarayana/luma/issues/new?template=feature_request.md) that describes the problem you'd like solved |
| Contribute code | Read **[CONTRIBUTING.md](CONTRIBUTING.md)**, open an issue to agree the approach, then send a pull request |
| Report a security problem | Don't post details publicly; see [Security](CONTRIBUTING.md#security) |

Good first areas: testing on macOS 14, 15 and 26 or on an Intel Mac, and improving the documentation.

Every change should keep Luma's promises: nothing closes without the user's confirmation, nothing is force quit, nothing leaves the Mac, and no text promises speed or freed memory.

> **Licence note:** Luma doesn't have an open-source licence file yet (see [License and ownership](#license-and-ownership)). Until one is added, the terms for reusing the code, and for contributions, aren't formally defined.

## Roadmap

**Completed**

- [x] Background app detection, with a reason for each app
- [x] Automatic protection rules, including protection spread across related processes
- [x] Review → confirm → summary flow, with a re-check before closing
- [x] Quitting a single app
- [x] Menu bar panel with Quick Review and notifications
- [x] What If simulation mode
- [x] Memory statistics and memory pressure
- [x] Plain-language Overview status
- [x] Always Protect list (persistent)
- [x] Activity history
- [x] Dark (default) and light appearance; Liquid Glass with fallbacks
- [x] `--what-if` command-line report (text and JSON)
- [x] Universal Release build and DMG packaging script
- [x] First public release (v1.0.0) on GitHub Releases
- [x] Product website on GitHub Pages
- [x] 66 automated tests

**In progress**

- [ ] Testing on more Macs: macOS 14, 15 and 26, and Intel hardware. Reports are welcome.

**Planned**

- [ ] Choose a licence and add a `LICENSE` file
- [ ] Replace the placeholder bundle identifier `local.luma.Luma`
- [ ] Issue labels and a code of conduct for contributors

<div align="center">

## ⭐ Enjoying Luma?

If Luma makes your Mac experience a little better, consider giving the project a star on GitHub.<br>
It genuinely means a lot, and it helps others discover Luma too.

<a href="https://github.com/ravindudanthanarayana/luma"><img src="https://img.shields.io/badge/Star_Luma_on_GitHub-3C6FD9?style=for-the-badge&logo=github&logoColor=white" alt="Star Luma on GitHub"></a>
&nbsp;
<a href="https://github.com/ravindudanthanarayana/luma"><img src="https://img.shields.io/github/stars/ravindudanthanarayana/luma?style=for-the-badge&label=stars&color=2b2b2f&labelColor=1c1c1e" alt="GitHub stars"></a>

<sub>Thanks for being part of the journey. 💙</sub>

</div>

---

## License and ownership

**No licence has been chosen yet**, and the repository has no `LICENSE` file. Until one is added, the default copyright rules apply: you may view the code on GitHub, but you have no permission to copy, change or redistribute it. [LICENSING.md](LICENSING.md) describes the current status and how a licence will be added.

- **Third-party code:** none. Luma links only to Apple's system frameworks, so no third-party notices are required.
- **Name:** "Luma" is a working product name. Trademark, domain and App Store availability haven't been checked.
