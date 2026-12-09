---
name: sluice
description: Route clicked links to different browsers on the Mac with the `sluice` CLI. Use when the user wants links from an app (Slack, Mail, Linear, a terminal) or to a site (*.figma.com, github.com) to open in a particular browser or Chrome profile, asks why a link opened in the wrong browser, wants to change the fallback browser, or mentions Sluice, its rules or its menu bar icon.
---

# Sluice

Sluice is the macOS default browser. It forwards every clicked link to a real browser by
rules: the first enabled rule that matches wins, and links no rule matches open in the
fallback browser. A rule matches either the **app the link was clicked in** or the
**link's host**. It runs only on the Mac (the client), never on a host.

The `sluice` CLI edits the same `~/Library/Application Support/Sluice/rules.json` as the app
window, and the running app picks every change up at once. Prefer the CLI over editing the
JSON by hand.

## Start by looking

```sh
sluice status            # does Sluice receive links? fallback, rule count
sluice rules             # rules in the order they run, with positions and short ids
sluice browsers          # installed browsers: name and bundle id
sluice apps slack        # apps that can be a source, filtered
sluice profiles          # Google Chrome profile directories
```

If `status` says Sluice doesn't receive links, no rule has any effect. `sluice make-default`
asks macOS to switch; the user must click "Use Sluice" in the dialog, so tell them to.

## Change rules

Apps and browsers take a name ("chrome", "Google Chrome") or a bundle id. An ambiguous
name fails with the candidates listed; retry with the bundle id.

```sh
sluice rules add --from Slack --open Chrome --profile "Profile 1"
sluice rules add --host '*.figma.com' --open Figma --at 1   # --at 1 runs it first
sluice rules disable 2          # by position or id prefix
sluice rules enable 2
sluice rules move 3 --to 1
sluice rules remove 4
sluice fallback Safari          # where unmatched links go
```

Host patterns: `*` is any run of characters, `?` one character, matched against the host
only (no scheme or path). `*.github.com` does not match `github.com` itself; add both when
both are wanted. Order matters: put specific host rules above broad source-app rules.

Several rules at once: pipe JSON to `import`. Ids and `enabled` are optional.

```sh
cat <<'JSON' | sluice import - --append
[
  { "match": { "type": "sourceApp", "bundleID": "com.tinyspeck.slackmacgap" }, "target": "com.google.Chrome", "chromeProfile": "Profile 1" },
  { "match": { "type": "urlHost", "glob": "*.figma.com" }, "target": "com.figma.Desktop" }
]
JSON
```

`--replace` instead of `--append` replaces every rule and, if given, the fallback
(`{"defaultBrowser": "...", "rules": [...]}`). Before `--replace`, save the current set with
`sluice export -o <file>` and confirm with the user.

## Check and debug

```sh
sluice test https://www.figma.com/file/x --from Slack   # where it would open, and why
sluice log -n 10                                         # what Sluice actually did
```

`test` unwraps Google, Outlook Safe Links and LinkedIn redirects first, as the app does, and
names the rule that matched. When a link "opened in the wrong browser", read `sluice log`:
the FROM column is the app Sluice saw as the source. A link opened from a background app
or a notification can be attributed to whatever app was in front.

Every listing takes `--json` for exact fields (`rules list --json`, `test --json`,
`log --json`, `browsers --json`, `status --json`).

## The app

- `sluice settings` opens the window. `sluice menubar hide|show` toggles the menu bar icon;
  with it hidden, launching Sluice again also opens the window.
- Holding ⌥ Option while clicking a link makes Sluice ask which browser to use.
- `sluice open <url> [--from App | --in Browser]` opens a link now, through the rules or in a
  named browser.

If `sluice` isn't on PATH, it ships inside the app at
`/Applications/Sluice.app/Contents/Helpers/sluice`.
