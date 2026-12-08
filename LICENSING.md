# Licensing and provenance

## Status: no licence has been chosen yet

This repository does **not** include a `LICENSE` file yet, and the app doesn't show a copyright line. Without a licence, nobody else has permission to copy, change or share this code. That's the safe default until the owner decides.

To publish it under a licence:

1. Decide who owns the copyright: you personally, or your company.
2. Pick a licence. MIT and Apache-2.0 are common permissive choices; GPL-3.0 requires anyone who shares changed copies to share their source too.
3. Add the licence text as `LICENSE` with the line `Copyright (c) <year> <owner>`.
4. Optionally, put the same notice in the app: in Xcode, under the target's Build Settings, set **Copyright (Human-Readable)** (`INFOPLIST_KEY_NSHumanReadableCopyright`).

## Where the code came from

- All of the code in this repository was written new for macOS, in Swift and SwiftUI.
- It was written with a feature description as the brief, plus a Windows PowerShell utility (MIT licence) used as a *functional* reference: closing background apps while keeping visible ones, a review step before closing, a simulation mode, and an always-protect list.
- **No source code, text, icons, images or configuration were copied from that utility.** The two projects use different languages and operating-system APIs, so there was nothing to reuse directly:
  - Windows processes, services and the taskbar there
  - `NSRunningApplication`, `libproc` and `CGWindowList` here
  - The built-in protection list here is made of macOS bundle identifiers written for this project. It wasn't derived from the Windows process list.
- The MIT licence's only condition applies to copies or substantial portions of *that* software's code. Ideas and features aren't covered, so no notice from it is required here. If you'd still like to acknowledge it, a one-line credit in the README is enough.

## Third-party components

There are none. The app links only to Apple's system frameworks (SwiftUI, AppKit, Foundation, UserNotifications, ServiceManagement, CoreGraphics, os) and libSystem. These come with macOS, are covered by Apple's own SDK terms, and don't require a notice in the app. The repository has no Swift packages, CocoaPods, Carthage or vendored code.

## Names, identifiers and artwork

- **Name:** "Luma" is a working product name. Trademark, domain and App Store name availability haven't been checked. Check them before you distribute it. (The name is common, so this matters.)
- **Bundle identifier:** `local.luma.Luma`. The `local.` prefix is used on purpose because nobody owns it. Before you distribute signed builds, change it to a reverse-DNS name for a domain you control (the `PRODUCT_BUNDLE_IDENTIFIER` build setting).
  - Changing it moves the app's settings: preferences are stored under the bundle ID.
  - The Always Protect list and history are in `~/Library/Application Support/Luma`, which is named after the app, not the bundle ID.
- **Icon:** drawn from scratch by `scripts/make_icon.swift`.
- **Menu bar symbol:** uses Apple's SF Symbols, which apps may use under Apple's terms.

*This is a record of where the code came from, not legal advice.*
