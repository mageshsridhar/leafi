# Acceptance Criteria — Moneta (v1)

Status: draft for sign-off · 2026-11-23
Design reference: `Moneta/docs/mockups/screens.html` (all screens) and `Moneta/docs/mockups/banner-motion.html` (banner motion, option 1).

This document bounds v1. Anything not listed under **In scope** is out of scope. A change to scope means editing this document first.

> **Expense tracker mode (2026-11-25).** Moneta is now an expense tracker. Budgets are hidden behind `Features.budgets = false` (`Moneta/App/Features.swift`): no Budgets tab, no budget figures or health colors anywhere, and no budget controls in Transaction detail. The budget code, the stored budget records and the backup format are kept, so turning the flag back on restores sections 8.5, 8.6 and the budget parts of W-1, T-4, T-5 and V-6. Criteria changed for this mode are marked **(expense mode)**.

---

## 0. Scope

### In scope
- **Moneta**, an iPhone app for one person (the owner), installed from Xcode. The Xcode project, target and display name are all `Moneta`.
- Linking spending cards and accounts through Plaid.
- Transactions, recurring bills and subscriptions, spending analytics. Monthly budgets with rollover are built but hidden (expense mode).
- Light and dark mode.

### Out of scope (v1)
- Balances, net worth, credit limits, statement or payment-due tracking, investments.
- Webhooks, push notifications, ntfy alerts, any server or backend.
- iPad layouts, Apple Watch, home-screen widgets, Android, App Store release.
- Cloud sync, multiple users, sharing.
- Custom (user-created) categories, rearranging Analytics widgets, reordering cards by drag.
- Splitting a transaction across categories.
- Apple Wallet / FinanceKit card data.
- Card photos as card faces (cards are solid colors only).

### Open items (must be closed before the related work starts)
| # | Item | Blocks |
|---|------|--------|
| O-3 | App icon (name decided: **Moneta**) | Final build |

---

## 1. Platform and distribution
- **P-1** Runs on iPhone only, iOS 26.0 or later (Liquid Glass). iPad is not a supported destination.
- **P-2** Built with SwiftUI and SwiftData. No third-party analytics or tracking SDKs.
- **P-3** Installs and runs when signed with a free Apple ID (Personal Team). The app uses no capability that requires a paid account: no push, associated domains, or App Groups.
- **P-4** Reinstalling from Xcode over an existing install keeps all app data.
- **P-5** Background Modes → Background fetch is enabled. This is the only background capability.

## 2. Plaid connection
- **PL-1** Plaid `client_id` and `secret` are entered once in Settings and stored only in the Keychain. They never appear in logs, exports, or the UI after saving; the UI shows "Saved in Keychain".
- **PL-2** The mode is switchable between **Sandbox** and **Live (Trial plan)**. Each mode keeps its own data; switching never mixes transactions.
- **PL-3** Adding an account opens Plaid **Hosted Link** in browser mode (`is_mobile_app = false`, no `redirect_uri`) in an `ASWebAuthenticationSession` sheet. Plaid sends the user back via `completion_redirect_uri = moneta://link-complete`. On that callback the app reads the `public_token` from `/link/token/get`. No universal links are used (see `docs/spikes/hosted-link.md`).
- **PL-4** Banks that log in on their own website (OAuth) complete successfully in Sandbox, tested with Plaid's Sandbox OAuth institution.
- **PL-5** After linking, the temporary token is exchanged for an access token. The access token is stored only in the Keychain with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.
- **PL-6** The Add-account sheet shows **"N of 10 used"** connections. At 10 the Continue button is disabled and the sheet explains why.
- **PL-7** A connection that needs re-login (Plaid `ITEM_LOGIN_REQUIRED`) shows "Needs attention" on its card(s). Tapping it reconnects through Hosted Link **update mode**, which does not use up a new connection.
- **PL-8** Removing a card asks for confirmation and warns that the connection slot is not returned.
- **PL-9** The app requests the maximum transaction history Plaid allows (target: 24 months) when linking.
- **PL-10** The only Plaid products used are Transactions (including Recurring) and Transactions Refresh. Balance is not called.

## 3. Sync
- **S-1** Sync runs (a) on app launch, (b) on pull-to-refresh on Wallet, and (c) in background via `BGAppRefreshTask`.
- **S-2** Transactions use `/transactions/sync` with a stored cursor per connection. Added, modified and removed transactions are applied correctly, with no duplicates after repeated syncs.
- **S-3** Pending transactions appear marked **Pending**. When Plaid posts them, the pending row is replaced, not duplicated.
- **S-4** Recurring streams (`/transactions/recurring/get`) refresh at most once every 12 hours, or when the user opens the Recurring page and the data is older than that.
- **S-5** Settings → "Check banks for new transactions" calls `/transactions/refresh` for every connection, then syncs.
- **S-6** A background task first checks `UIApplication.isProtectedDataAvailable`. If the data is locked, it exits without touching the database and reschedules.
- **S-7** Background tasks finish within the system time limit. If cancelled, partial work is discarded, not half-written.
- **S-8** Settings shows "Last synced" as a relative time. Sync errors are shown as a non-blocking message on Wallet; the app never crashes on a network error.
- **S-9** With no network, the app opens and shows the last synced data.

## 4. Security and privacy
- **SEC-1** The SwiftData store uses file protection **Complete** (`NSFileProtectionComplete`).
- **SEC-2** The store directory is excluded from iCloud and Finder backups.
- **SEC-3** With "Require Face ID" on (the default), the app asks for Face ID, falling back to the device passcode, on launch and when returning after more than 60 seconds in the background. App content is hidden behind a plain cover in the app switcher.
- **SEC-4** No data leaves the device except calls to Plaid's API and downloads of merchant logos.

## 5. Backup
- **B-1** Settings → "Export encrypted backup" asks for a password and writes one file, shared via the share sheet. The file is encrypted with a key derived from the password (PBKDF2, at least 600k iterations, AES-GCM).
- **B-2** The backup contains budgets, rollover settings, category changes, exclusions, notes, recurring edits, card colors and nicknames, and settings. It does **not** contain Plaid keys or access tokens.
- **B-3** "Restore from backup" with the right password restores all of B-2. A wrong password shows an error and changes nothing.
- **B-4** After a restore, the user is told to re-link cards. Once re-linked, restored edits re-attach to the matching transactions by Plaid transaction ID.

## 6. Navigation
- **N-1** **(expense mode)** The tabs, in order: **Wallet** (opens on launch), **Analytics**, **Settings**. With budgets on, **Budgets** sits between Wallet and Analytics.
- **N-2** Recurring has no tab. It opens from (a) "All recurring ›" under Wallet's Recurring filter and (b) the Upcoming bills widget in Analytics.
- **N-3** Settings opens from the initials button on Wallet.
- **N-4** Add account opens from the **+** button on Wallet as a sheet.
- **N-5** Pushed screens show a back button labelled with the previous screen.

## 7. Global visual design
### 7.1 Theme and type
- **V-1** The app follows the system light/dark setting. Every screen works in both modes, matching the mockups.
- **V-2** All text uses the system font (SF Pro) and supports Dynamic Type up to at least the largest standard size (xxxLarge) without overlapping text. Large money figures may scale down to fit.
- **V-3** The accent color is orange (light mode `#FF5B2E`, dark mode `#FF6A3D`). It is used for selected tabs, back buttons, links and highlights.
- **V-4** Money uses tabular (fixed-width) digits. Outflows show "−$", refunds and inflows show "+$" in green.

### 7.2 Gradient banner
- **V-5** The gradient banner appears at the top of **Wallet, Budgets and Analytics**, and on **Budget detail**. It does not appear on any other screen.
- **V-6** **(expense mode)** Wallet and Analytics use a soft, fixed blue glow (the accent) with dark text instead of health colors. With budgets on: the banner color reflects budget health (see BR-6): **green** = on track, **orange** = spending fast, **red** = over budget. Budget detail uses that category's health; the other screens use overall health.
- **V-7** The banner animates as a **flowing mesh**: a 3×3 `MeshGradient` whose inner points drift slowly by about 8–10% of the banner size, with one full drift cycle taking at least 20 seconds. The motion matches `banner-motion.html` option 1.
- **V-8** When health changes, the colors cross-fade over about 1.2 s, and the main figure counts to its new value over about 0.7 s.
- **V-9** With Reduce Motion on, the banner is static and changes are instant.
- **V-10** The animation pauses when the banner is off screen or the app is in the background.
- **V-11** Text on the banner is white and stays readable (WCAG AA for large text) in all three colors.

### 7.3 Cards
- **V-12** Each card is a solid color, with no gradient or shine.
- **V-13** The default card color is the bank's primary color from Plaid institution metadata. If Plaid has none, a preset color is used.
- **V-14** Text and logo color are chosen automatically from the card color's lightness: dark on light cards, white on dark cards. Light cards also get a hairline outline and a softer shadow so they stay visible on light backgrounds.
- **V-15** The card face shows the bank logo (or initials), the card nickname, the bank name, the last 4 digits, and "**spent in {Month}**" with this month's spending on that card.
- **V-16** Merchant rows show the merchant logo (Plaid `logo_url`, cached; otherwise initials on a color) with a **mini card badge** in the bottom-right corner. The badge is the card's color, with a hairline outline when the color is light.

## 8. Screens
### 8.1 Wallet (home)
- **W-1** The banner shows the title, Search, + and initials buttons, "**$X spent in {Month}**" (Wallet total, BR-1), and a pill "● **$Y left in budgets** · {health}". **(expense mode)** Only the spent figure shows; the pinned bar has no budget line.
- **W-2** Cards are shown as a stack, each overlapping the one above with only its top strip visible; the last card is fully visible. With more than 4 cards the overlap tightens so the stack is never taller than 5 strips plus one full card.
- **W-3** Tapping a card opens Card detail.
- **W-4** Filter pills: **All**, **↻ Recurring**, then categories that have spending this month, ordered by amount.
- **W-5** With All selected, transactions from all cards are listed newest first, grouped by day, with a net total per day.
- **W-6** With Recurring selected, the screen shows **Coming up** (the next 3 predicted bills, with date, merchant, card badge and amount, plus price-increase notes per BR-9) and "All recurring ›".
- **W-7** Search filters by merchant name, amount (exact or partial match) and note.
- **W-8** Tapping a transaction opens Transaction detail.

### 8.2 Card look (••• on Card detail)
- **CL-1** A color row offers the bank color (V-13, the default) plus 7 preset solid colors. Any of them can be chosen, including white. The chosen color is used everywhere the card appears: stack, Card detail and mini badges.
- **CL-2** **Nickname** can be edited.
- **CL-3** The **Count toward budgets** switch is on by default. When off, that card's spending is left out of Budgets and Analytics budget figures but still appears in the Wallet total and lists.

### 8.3 Card detail
- **CD-1** Shows the card face, this month's spending on the card compared with last month, a breakdown by category, and that card's transactions grouped by day.
- **CD-2** No gradient banner. The card is shown in its solid color (V-12) at the top, as in the mockup.

### 8.4 Transaction detail
- **T-1** Shows a large merchant logo with the card badge, the merchant name, the amount, date and time, and Pending status when applicable.
- **T-2** **Category** can be changed. The change applies to this transaction only, is kept across syncs, and updates budgets immediately.
- **T-3** **Card** row shows the mini card, nickname and last 4 digits. **Location** row is shown when Plaid provides it.
- **T-4** The budget card shows the category's remaining amount, with this purchase's share of the bar striped, plus "This purchase used N% of the month's {category} budget". Hidden when the category has no budget.
- **T-5** **Exclude from budgets** switch, saved per transaction. **(expense mode)** T-4 and T-5 are hidden.
- **T-6** **Note**: free text up to 280 characters. It is saved per transaction, shown under the merchant name in lists, found by search (W-7), and included in backups (B-2).

### 8.5 Budgets (hidden in expense mode)
- **BU-1** The banner shows "**$X left of $Y**" for the month, a segmented bar of spending by category, and "**+$Z rolled in from {last month}**" (or "−$Z"), hidden when it is zero.
- **BU-2** The month switcher (‹ Nov ›) moves between past months and the current month. Future months are not available.
- **BU-3** Each category row shows a colored icon, name, rollover chip (+$ green / −$ red), "$spent of $available", the amount left (or "−$N over" in red), a progress bar, and a pace tick (BR-4).
- **BU-4** "+ New budget" lets the user pick a category without a budget, enter a monthly amount, and choose a rollover mode (default: Roll over all).
- **BU-5** Tapping a row opens Budget detail.

### 8.6 Budget detail (hidden in expense mode)
- **BD-1** The banner shows "{Category} · {Month}", "$N left" (or over), "$spent of $available · $budget budget + $rollover rolled in", a progress bar with a pace tick, and a health pill.
- **BD-2** **Last 6 months** chart: for each month, available and spent amounts; overspent months are shown in red.
- **BD-3** **Leftover money** control: *Roll over all* / *Only savings* / *Don't roll* (BR-3). Changes take effect from the current month.
- **BD-4** This category's transactions for the month, with card badges.
- **BD-5** **Edit** allows changing the monthly amount (takes effect from the current month) and deleting the budget, with confirmation.

### 8.7 Analytics
- **A-1** **(expense mode)** The header has the title over a soft blue glow, and a tile with "Spent in {Month}" (Wallet total, BR-1), a segmented bar of spending by category, and the top four categories with amounts (the same breakdown as Card detail).
- **A-2** Widgets, in a fixed order:
  - **Upcoming bills**: the next 3 bills, plus "{n} subscriptions · $M/mo ›". Tapping it opens Recurring.
  - **This week**: total spending Mon–Sun with daily bars; today is highlighted.
  - **Top category**: the category with the most spending this month, with a ring showing its share of the month's spending.
  - **By card**: spending split by card for this month.
  - **6 months**: the average of monthly totals over the last 6 months, with bars.
- **A-3** **(expense mode)** All figures follow the Wallet total rules (BR-1): every category except transfers, card payments and income.

### 8.8 Recurring
- **R-1** Header shows "About **$N** a month in bills & subscriptions" (the sum of active outflow streams, converted to monthly).
- **R-2** Segments: **Upcoming**, **Subscriptions**, **Income**.
- **R-3** Upcoming is a timeline grouped into This week / Next week / Later, showing day, date, merchant logo with card badge, frequency, and amount. The next item is highlighted.
- **R-4** Subscriptions shows per-month and per-year totals, plus a list with frequency and amount. Yearly items show their yearly amount.
- **R-5** Income lists inflow streams (for example payroll) with next expected date and amount.
- **R-6** A "Found N possible subscription(s)" card lists streams Plaid marks as early detection. **Track** adds the stream; **Dismiss** hides it permanently.
- **R-7** Swiping a stream left offers **Hide**, which removes it from totals. A hidden stream can be shown again from a "Hidden" row at the bottom of the list.

### 8.9 Add an account
- **AA-1** The sheet over Wallet explains that sign-in happens on Plaid's secure page, shows the connection meter (PL-6), and has **Continue to Plaid** and **Cancel**.
- **AA-2** On success, the new card(s) appear in the stack, and their first sync runs with a progress indicator.
- **AA-3** If the user cancels or an error occurs, the sheet closes with a short message, and nothing changes.

### 8.10 Settings
- **ST-1** Sections and rows exactly as in the mockup:
  - **Security**: Require Face ID
  - **Sync**: Last synced, Background refresh switch, Check banks for new transactions
  - **Plaid**: Mode, Connections N of 10, API keys
  - **Data**: Export encrypted backup, Restore from backup
  - **Appearance**: Theme (System / Light / Dark)
- **ST-2** Turning Background refresh off cancels scheduled background tasks.

## 9. Business rules
- **BR-1 Wallet total**: the sum of outflows on all linked cards in the month, minus refunds. Transfers between your own accounts, credit-card payments and income (Plaid categories `TRANSFER_IN`, `TRANSFER_OUT`, `LOAN_PAYMENTS`, `INCOME`) are excluded.
- **BR-2 Budgeted spending**: the sum of transactions that
  1. are in categories that have a budget,
  2. are on cards with Count toward budgets on,
  3. are not individually excluded.

  Pending transactions count. Refunds in a category reduce its spending.
- **BR-3 Rollover**: available(month) = budget(month) + carry(previous month). The carry depends on the category's rollover mode:
  - *Roll over all*: carry = available − spent of the previous month. It can be negative.
  - *Only savings*: carry = max(0, available − spent).
  - *Don't roll*: carry = 0.

  The first month a budget exists has carry 0.
- **BR-4 Pace for today** = available × (day of month ÷ days in month). The tick on bars marks this position.
- **BR-5 Daily allowance** = left ÷ days remaining in the month, including today. It is shown only when left > 0.
- **BR-6 Health**:
  - **over**, if spent > available;
  - otherwise **spending fast**, if spent > pace for today × 1.05;
  - otherwise **on track**.

  Overall health uses the totals across all budgets.
- **BR-7 Month**: calendar month in the phone's time zone. Transactions are dated by Plaid's `date` (`authorized_date` when available).
- **BR-8 Categories**: the list of categories is Plaid's `personal_finance_category.primary`, with readable names. A user's category change overrides Plaid's for that transaction.
- **BR-9 Price increase**: shown when a stream's latest amount is at least $0.50 higher than the previous occurrence ("↑ $N more").
- **BR-10 Subscriptions vs bills**: by default, a stream is a subscription if its category is entertainment, music, TV, software or cloud services; all other outflow streams are bills. The user can switch any stream between the two.

## 10. Quality and Definition of Done
- **Q-1** Unit tests cover BR-1 to BR-6 and BR-9, including:
  - overspending carried into the next month,
  - month boundaries and 28/29/30/31-day months,
  - a budget amount changed mid-month,
  - refunds,
  - pending transactions that later post,
  - transactions removed by sync.
- **Q-2** Unit tests cover the sync merge (S-2, S-3) using recorded Sandbox responses.
- **Q-3** Before any real account is linked, every criterion is checked manually in Sandbox in the iOS Simulator, in both light and dark mode.
- **Q-4** On the owner's iPhone: link one real card in Live mode; its last 30 days of transactions match the bank's app (count and total).
- **Q-5** No crashes and no visual issues on the smallest and largest supported iPhone screen sizes, at default and largest text size.
- **Q-6** Launching to cached content on device takes under 1 second (warm launch).
- **v1 is done** when every in-scope criterion passes, Open items are closed or explicitly deferred, and the owner signs off.

## 11. Engineering and process
### 11.1 Workflow
- **E-1** Source lives in a **private** GitHub repository, `moneta`. `main` is always buildable, and its tests pass.
- **E-2** All changes after the initial commit go through pull requests, one at a time. Each PR is small and does one thing (target: under about 300 changed lines excluding generated files), so it can be reviewed quickly. Dependent work uses stacked PRs.
- **E-3** Every PR description states what changed, how it was tested, and which acceptance criteria it covers (by ID). PRs with UI changes include Simulator screenshots in light and dark mode.
- **E-4** Development is test-first (TDD): a failing test is written before the code that makes it pass. Logic, sync and storage code is not merged without tests.
- **E-5** Development of the app starts only after the owner reviews the Hosted Link spike result and approves.

### 11.2 Structure and reuse
- **E-6** The folder structure is organized by feature with a shared layer, for example:
  - `App/`: entry point, tabs, dependency setup
  - `Features/`: Wallet, Budgets, Analytics, Recurring, Transactions, Cards, Settings, Linking
  - `DesignSystem/`: colors, typography, banner, card, badges, tiles, rows, pills
  - `Domain/`: models and business rules (pure Swift, no UI)
  - `Data/`: storage, migrations, Plaid client, sync, Keychain
  - `Tests/`: mirrors the folders above
- **E-7** Shared UI is built once in `DesignSystem` and reused. For example, the card face, mini badge, gradient banner, widget tile, transaction row and filter pill each have exactly one implementation.
- **E-8** Business rules (BR-1 to BR-10) live in `Domain` as pure functions or types with no SwiftUI, SwiftData or network dependencies, so they can be tested and reused.
- **E-9** Plaid, storage, Keychain and clock are accessed through protocols, so tests can use fakes and the implementations can be swapped later.

### 11.3 Data safety across versions
- **E-10** The SwiftData model is versioned (`VersionedSchema`) from the first release, and every schema change ships with a `SchemaMigrationPlan` stage. No change may delete or reset existing user data.
- **E-11** Each schema change includes a migration test that opens a store created by the previous schema version, migrates it, and checks that all user data survived: budgets, rollover settings, category changes, exclusions, notes, recurring edits, card colors and nicknames.
- **E-12** User-entered data is stored separately from data synced from Plaid, so re-syncing or changing sync logic never overwrites user edits. Edits are linked to Plaid data by stable IDs (transaction ID, account ID, stream ID).
- **E-13** Settings and feature flags have defaults, so a newly added setting never breaks existing installs.

### 11.4 Performance
- **E-14** All network, sync, Keychain and file work uses Swift concurrency (`async`/`await`) and never blocks the main thread. The UI stays responsive during sync.
- **E-15** Screens show **skeleton placeholders** in the shape of the real content while data loads for the first time, for example the card stack, transaction rows and widget tiles. They never show a blank screen or a lone spinner. Later refreshes keep the existing content on screen.
