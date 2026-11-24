# Moneta

A personal budgeting app for iPhone. It links spending cards through Plaid and tracks transactions, monthly budgets with rollover, and recurring bills. It is built for one person and installed from Xcode, not the App Store.

Named after Moneta, the Roman goddess the word "money" comes from.

## Development

Requirements: Xcode 27+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
xcodegen generate            # creates Moneta.xcodeproj from project.yml (not committed)
open Moneta.xcodeproj
```

Run the tests from Xcode (⌘U) or the command line:

```sh
xcodebuild test -project Moneta.xcodeproj -scheme Moneta \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

### Layout

| Folder | Contents |
|---|---|
| `Moneta/App` | App entry point and top-level setup |
| `MonetaTests` | Tests, mirroring the app folders |

More folders (`Features`, `DesignSystem`, `Domain`, `Data`) are added as the first code needs them. See E-6 in `docs/acceptance-criteria.md`.
