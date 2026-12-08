# Contributing to Luma

Thanks for your interest in Luma. Contributions are welcome: bug reports, ideas, documentation and code.

Luma has a small set of promises to its users. Every contribution needs to keep them:

1. **Nothing closes without the user's confirmation.**
2. **Nothing is force quit.** Apps are asked to quit normally.
3. **Nothing leaves the Mac.** No network access, analytics or telemetry.
4. **No exaggerated claims.** User-facing text never promises speed or freed memory, and estimates are labelled as estimates.
5. **Protected stays protected.** Apps in use, essential tools and macOS are never offered for closing.

> **Licence note:** Luma doesn't have an open-source licence file yet (see [LICENSING.md](LICENSING.md)). Until one is added, the terms for reusing the code, and for contributions, aren't formally defined.

## Ways to contribute

- **Report a bug.** Use the [bug report template](https://github.com/ravindudanthanarayana/luma/issues/new?template=bug_report.md).
- **Suggest a feature.** Use the [feature request template](https://github.com/ravindudanthanarayana/luma/issues/new?template=feature_request.md). Describe the problem first, then your idea for solving it.
- **Test on other setups.** Reports from macOS 14, 15 or 26, or from an Intel Mac, are especially useful. So far Luma has only been tested on macOS 27 on Apple silicon.
- **Improve the documentation.** This covers the README, `Documentation/` and the in-app text.
- **Write code.** See below.

Before you start on anything larger than a small fix, open an issue so we can agree on the approach. That way nobody spends time on a change that doesn't fit.

## Development setup

Requirements: macOS 14 or later, and Xcode 16 or later. Luma has no third-party dependencies.

```bash
git clone https://github.com/ravindudanthanarayana/luma.git
cd luma
open Luma.xcodeproj                  # "Luma" scheme: ⌘R to run, ⌘U to test
```

From the terminal:

```bash
cd Packages/LumaKit && swift test     # unit and integration tests
cd ../.. && scripts/build.sh          # tests, universal Release build and DMG
```

To see what Luma would do on your Mac without closing anything, run the built app with `--what-if`:

```bash
/path/to/Luma.app/Contents/MacOS/Luma --what-if
```

## Where things live

- **`Packages/LumaKit/`** holds all logic: scanning, protection rules, status messages, quitting, persistence and app state. It contains no UI code.
- **`Luma/`** holds the SwiftUI views and the AppKit glue. Keep views thin.
- **`Documentation/ARCHITECTURE.md`** explains the design and data flow.

## Code guidelines

- **Swift 6 with strict concurrency.** Don't introduce new warnings.
- **Logic goes in LumaKit, with tests.** Every system reader sits behind a protocol (`ApplicationProviding`, `WindowProviding`, `ProcessProviding`, `MemoryProviding`, `ApplicationTerminating`, `Notifying`). Use the mocks in `Tests/LumaKitTests/Mocks.swift`.
- **Tests must never close your own apps.** Termination tests may only close the throwaway fixture apps they build themselves (see `TerminationIntegrationTests.swift`).
- **Public APIs only.** No private frameworks, no administrator rights, and no new permissions unless they're essential and explained to the user.
- **No third-party dependencies** without discussing it in an issue first.
- **Match the existing style.** Use small types, clear names, and comments that explain *why*.
- **Interface:**
  - Use native SwiftUI controls.
  - Gate Liquid Glass with `#available(macOS 26, *)` and provide a fallback, as in `Views/Components/Glass.swift`.
  - Check dark (the default) and light appearance.
- **Text:**
  - Keep it plain, calm and friendly.
  - Explain *why* something is listed or protected.
  - Avoid jargon in the main interface. Technical details belong behind disclosure, in tooltips or in optional columns.
- **Performance:** refresh only while Luma is visible, and keep expensive work off the main thread.

## Pull requests

1. Fork the repository and create a branch from `main`. Name it descriptively, for example `fix/menu-bar-refresh` or `docs/install-steps`.
2. Make your change and add or update tests.
3. Run `swift test` in `Packages/LumaKit` and build the app. Make sure everything passes.
4. For interface changes, include screenshots in dark and light appearance.
5. Open a pull request using the template. Link the issue and explain what changed and how you tested it.

Keep pull requests focused: one change per pull request is easier to review.

## Reporting bugs

Please include:

- your macOS version and your Mac's chip (for example, *macOS 26.1, M3*);
- what you did, what you expected, and what happened instead;
- screenshots, if relevant;
- the output of `Luma --what-if`, if it helps. **Check it first.** It lists the apps running on your Mac, so remove anything you'd rather not share.

## Security

Please **don't post security problems in a public issue**. Private vulnerability reporting isn't turned on for this repository yet. Open an issue titled *"Security contact request"* without any details, and the maintainer will arrange a private channel.

## Conduct

Be kind, patient and constructive. Assume good intent, and keep discussions focused on the work.
