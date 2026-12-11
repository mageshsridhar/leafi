# Leafi

A personal expense tracker for iPhone. It links your spending cards through Plaid and shows your transactions, recurring bills and subscriptions, and spending analytics. It's built for one person and installed from Xcode, not the App Store.

- **Wallet:** your cards as a stack, this month's spending, and every transaction by day, with search and filters.
- **Analytics:** spending this month by category, upcoming bills, this week, top category, by card, and a 6-month view.
- **Recurring:** upcoming bills, subscriptions with price-increase alerts, and income.
- **Private by design:** all data stays on the phone, protected by Face ID and iOS file protection. It's excluded from iCloud backups, and encrypted export/restore is built in.

The scope and rules are in [`docs/acceptance-criteria.md`](docs/acceptance-criteria.md). The design is in [`docs/mockups/`](docs/mockups).

## Setup

Requirements: Xcode 27+, iOS 26+ on the phone, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
xcodegen generate     # creates Leafi.xcodeproj from project.yml (not committed)
open Leafi.xcodeproj
```

### Plaid keys
1. Sign up at [dashboard.plaid.com](https://dashboard.plaid.com). New US teams get the free **Trial plan**, which allows 10 bank connections in total. Removing a bank doesn't give the slot back.
2. In the app, open **Settings** (the initials button on Wallet), go to **API keys**, and paste your `client_id` and secret. Keys are saved per mode, only in the phone's Keychain.
3. Start in **Sandbox** mode with Plaid's test banks. For example, *Platypus OAuth Bank* with `user_good` / `pass_good`, code `1234`.
4. Switch **Mode** to **Live · Trial plan** to link your real cards. Each mode keeps its own data.

> **Security note:** Never hardcode Plaid credentials in source files or distribute compiled builds containing your Plaid keys. Direct device-to-Plaid calls are intended solely for personal self-built installs; multi-user or App Store distribution requires a backend server per Plaid's terms.

### Installing on your iPhone (free Apple ID)
1. In Xcode, select the **Leafi** target → **Signing & Capabilities** → choose your Personal Team. If the bundle ID is taken, change `PRODUCT_BUNDLE_IDENTIFIER` in `project.yml` and run `xcodegen generate` again.
2. Plug in the phone and press Run. The first time, trust the developer under Settings → General → VPN & Device Management.
3. With a free Apple ID the app expires after **7 days**. Run it from Xcode again to renew. **Your data is kept** as long as you don't delete the app.

## Development

Run the tests from Xcode (⌘U) or the command line:

```sh
xcodebuild test -project Leafi.xcodeproj -scheme Leafi \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

Development is test-first, and every change goes through a small pull request. UI changes include screenshots, which are stored on the `pr-assets` branch so they don't bloat `main`.

Budgets (monthly budgets with rollover, pace and health colors) are built but hidden. Set `Features.budgets` in `Leafi/App/Features.swift` to `true` to bring them back; saved budgets are kept either way.

Debug-only launch arguments:
- `-SampleData`: realistic example data in memory. It never touches the real store and skips the lock. Used for screenshots.
- `-DesignGallery`: a page of design-system components.

### Layout

| Folder | Contents |
|---|---|
| `Leafi/App` | Entry point, `AppModel` (dependencies and shared state), tab shell, debug sample data |
| `Leafi/Features` | One folder per screen: Wallet, Cards, Transactions, Budgets (hidden), Analytics, Recurring, Linking, Settings, Lock, Background |
| `Leafi/DesignSystem` | Shared pieces used everywhere: theme, money format, card face, badges, banner, rows, skeletons |
| `Leafi/Domain` | Business rules as pure Swift (rollover, pace, health, spending, recurring) |
| `Leafi/Data` | Storage (SwiftData), Ledger (reads and edits), Plaid client, sync, Keychain, linking, backup, settings |
| `LeafiTests` | Tests, mirroring the folders above |

### Changing stored data safely

Saved data must survive every update (criteria E-10 to E-13). The rules:

- **Never edit a released `SchemaVn`.** `SchemaFreezeTests` fails if you do.
- **To change a model:**
  1. Copy `Leafi/Data/Storage/SchemaV1.swift` to `SchemaV2.swift`, rename the enum, bump `versionIdentifier`, and make your change there.
  2. Add `SchemaV2.self` to `LeafiMigrationPlan.schemas`, and add a `MigrationStage` from V1 to V2. Use `.lightweight` for added optional or defaulted fields, and `.custom` when data needs transforming.
  3. Point the `typealias`es in `LeafiStore.swift` at the V2 models, and use `SchemaV2` in `LeafiStore.currentSchema`.
  4. Add a migration test: create a store with V1 and fill it with user data, open it with the current schema, and check that every user record survived.
  5. Record `SchemaFingerprint.v2` and add a freeze test for V2.
- **Your edits live in separate records from Plaid's synced data,** linked by Plaid IDs, so a sync never overwrites them.
- **New settings must have a default** (see `AppSettings`).
