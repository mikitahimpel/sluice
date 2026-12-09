![Sluice — route every link to the right browser.](docs/assets/github-preview.png)

# Sluice

A macOS URL router that opens links from different source apps in different browsers.

**Use case:** "When I click a link in Conductor, open it in Chrome. Everything else — Safari."

## Install

**Homebrew (recommended):**

```sh
brew install --cask mikitahimpel/sluice/sluice
```

**One-line installer:**

```sh
curl -fsSL https://raw.githubusercontent.com/mikitahimpel/sluice/main/install.sh | bash
```

**Manual:** download the latest [release zip](https://github.com/mikitahimpel/sluice/releases/latest), unzip, drag into `/Applications`.

After installing: System Settings → Default web browser → Sluice (or `sluice make-default`). Then add routing rules from the menu bar icon, the Sluice window, or the CLI.

Requires macOS 26 (Tahoe) or later. Builds are notarized by Apple, so Gatekeeper accepts them without warnings.

## Features

- Register as system default browser
- Route URLs to any installed browser based on rules
- Match by source app (which app the click came from)
- Match by URL host pattern (`*.figma.com` → Figma desktop)
- Menu bar app with no Dock icon; the menu bar icon can be turned off
- A native macOS 26 window: rules, a live link tester, recent activity, settings
- Hold ⌥ at click time to pick the browser from a glass chooser
- Universal-link / tracking-redirect unwrapping
- Per-Chrome-profile routing
- Import/export rules as JSON, or write them with any AI chat
- The `sluice` command-line tool, and a skill that teaches coding agents to use it

## Command line

The app ships `sluice` in `Sluice.app/Contents/Helpers/`; the Homebrew cask links it onto
your PATH. Every change reaches the running app at once.

```sh
sluice status                                      # receiving links? fallback, rules
sluice rules add --from Slack --open Chrome --profile "Profile 1"
sluice rules add --host '*.figma.com' --open Figma --at 1
sluice rules                                       # list, in the order they run
sluice test https://figma.com/file/x --from Slack  # where would it open, and why
sluice log                                         # what Sluice did recently
sluice fallback Safari
sluice menubar hide                                # run `sluice settings` to open the window
```

`sluice --help` lists the rest. Listings take `--json`.

## Agent skill

[`skills/sluice/SKILL.md`](skills/sluice/SKILL.md) teaches Claude Code (or any agent that
reads skills) to manage Sluice with the CLI. Link or copy it into `~/.claude/skills/sluice/`.

## Architecture

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Building

Requires macOS 26+, Xcode 26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```sh
brew install xcodegen
xcodegen generate
open Sluice.xcodeproj
```

## Testing

Core logic, the Launch Services layer and the CLI are a Swift package and test without
Xcode:

```sh
swift test
swift run sluice --help
```

App tests run via Xcode:

```sh
xcodebuild test -scheme Sluice -destination 'platform=macOS'
```

## Project layout

- `Sources/SluiceCore/` — rule engine, router, models, rule file and route history. No AppKit.
- `Sources/SluiceSystem/` — Launch Services / NSWorkspace: browser and app discovery,
  default-browser registration, URL opening.
- `Sources/sluice/` — the CLI.
- `Tests/` — unit tests for the three.
- `Sluice/App/` — `@main` entry point, AppDelegate, coordinator, Info.plist.
- `Sluice/UI/` — SwiftUI window, menu bar extra, ⌥-click chooser.
- `skills/sluice/` — the agent skill.

Debug builds answer `sluice://page/<rules|activity|general>`, `sluice://add-rule`,
`sluice://override` and `sluice://snapshot?path=<png>`, which writes the front window to a
PNG without Screen Recording permission. Use them to check UI changes from a terminal.

## Releasing

`scripts/release.sh <version>` does the whole pipeline: builds Release, signs with Developer ID, submits to Apple's notary service, staples the ticket, and writes the final zip to `release-artifacts/`. Then:

```sh
gh release create v<version> release-artifacts/Sluice-<version>.zip
```

The Homebrew Cask formula lives in [mikitahimpel/homebrew-sluice](https://github.com/mikitahimpel/homebrew-sluice) — update its `version` and `sha256` after each release. From 0.2.0 it also needs
`binary "#{appdir}/Sluice.app/Contents/Helpers/sluice"` and `depends_on macos: ">= :tahoe"`.

## License

MIT
