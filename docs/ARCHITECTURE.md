# Sluice architecture

## Layers

```
┌──────────────────────────────────────────────────────────┐
│  App         SluiceApp, AppDelegate, AppCoordinator      │  URL events from OS
├───────────────────────────────┬──────────────────────────┤
│  UI   window, menu bar extra, │  CLI  `sluice` (Sources/ │
│       ⌥-click chooser         │       sluice)            │
├───────────────────────────────┴──────────────────────────┤
│  SluiceSystem  BrowserCatalog, AppCatalog, SourceDetector│  AppKit / Launch Services
│                DefaultBrowserClient, URLOpener           │
├──────────────────────────────────────────────────────────┤
│  SluiceCore    Router, RuleEngine, Rule, RuleStore,      │  Foundation only
│                RuleSetEditing, RuleSetDecoder, RouteLog, │  fully unit-tested
│                RouteHistoryFile, Glob, SluiceIdentity    │
└──────────────────────────────────────────────────────────┘
```

**Core, System and the CLI are one Swift package** so they test without an Xcode
build. The app target consumes SluiceCore and SluiceSystem as local package products
and embeds the CLI in `Contents/Helpers/sluice`.

## App and CLI share state through files

- `rules.json` is the rule set. Both write it; after writing, the CLI posts the
  distributed notification `com.mikitahimpel.sluice.configDidChange` and the app
  reloads. The app also reloads when it becomes active.
- `routes.jsonl` is the route history, written by the app, read by `sluice log`.
- The menu bar preference lives in the app's defaults domain; the CLI writes it there
  and posts the same notification.
- `sluice://settings` opens the window. SwiftUI presents the `Window` scene for it
  through `handlesExternalEvents`, which matches any incoming URL containing the
  string, so the match is the whole command URL.

## Critical Info.plist settings

- `CFBundleURLSchemes` also lists `sluice`, for the app's own commands.
- `LSUIElement = YES` — menu bar app, no dock icon (it joins the Dock while its window is open), **does not steal focus when
  handling a URL**, which keeps `frontmostApplication` accurate at click time.
- `CFBundleURLTypes` — register `http` and `https` schemes.
- `LSHandlerRank = Default` — eligible to be system default browser.

## Click-time data flow

1. macOS launches Sluice with URL(s) → `AppDelegate.application(_:open:)`.
2. **Immediately** call `SourceDetector.currentSourceApp()`. Implementation:
   `NSWorkspace.frontmostApplication` plus a ring buffer of recent
   `NSWorkspaceDidActivateApplicationNotification` events (covers races where
   the click is followed by an OS focus change before we get the URL).
3. `Router.route(urls:source:)` calls `RuleEngine.match` — first rule wins,
   default browser is the fallback.
4. `URLOpener.open(urls, with: bundleID)` via
   `NSWorkspace.openURLs(_:withApplicationAt:configuration:)`.
5. Append `RouteEvent` to the in-memory `RouteLog` and to `routes.jsonl`
   (trimmed to the last 200 once past 256 KB).
6. App stays alive as a menu bar agent, even with the icon hidden and no window.

## Rule model

```swift
struct Rule: Codable, Identifiable {
    let id: UUID
    var enabled: Bool
    var match: Match
    var target: String          // browser bundle ID
}

enum Match: Codable {
    case sourceApp(bundleID: String)
    case urlHost(glob: String)  // simple glob: "*", "?", literals
}

struct RuleSet: Codable {
    var version: Int            // 1
    var defaultBrowser: String  // bundle ID
    var rules: [Rule]
}
```

First-match-wins evaluation. No priority scores; ordering = priority.

## Config persistence

`~/Library/Application Support/Sluice/rules.json`, versioned for migration.
`RuleStore` is the only Core type that touches disk.

## Testing

- **Core**: pure unit tests via `swift test`. Inject fakes for `URLOpener`,
  catalogs, etc. through protocols.
- **SluiceSystem**: light integration tests via `swift test` —
  validate Safari shows up in `BrowserCatalog`, etc.
- **CLI**: name resolution tests; commands are thin wrappers over Core.
- **UI**: no automated tests. Debug builds expose `sluice://snapshot` for screenshots.

## Distribution

Direct distribution only (Mac App Store sandbox breaks Launch Services
default-handler APIs). Path:

- Dev: ad-hoc sign (`codesign --sign -`), users right-click → Open first time.
- Release: Developer ID + notarization, zip / DMG via GitHub Releases,
  optional Homebrew Cask.

## One subtlety

Calling `LSSetDefaultHandlerForURLScheme` triggers an OS confirmation prompt
since macOS 12. This is enforced by the system to block malware from silently
hijacking the default browser. Surface this in the "Set as default" UI flow.
