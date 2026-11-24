# Spike: Plaid Hosted Link without universal links

Date: 2026-11-23 · Result: **works** · Closes open item O-2.

## Question
Can Moneta link banks, including banks that log in on their own website (OAuth), using a free Apple ID? A free Apple ID can't use universal links, which Plaid's iOS SDK requires.

## Setup
- Plaid **Sandbox**, `/link/token/create` with:
  - `hosted_link.completion_redirect_uri = "moneta://link-complete"`
  - `hosted_link.is_mobile_app = false` (browser mode)
  - no `redirect_uri`
- A throwaway iOS app (not committed) opens `hosted_link_url` in `ASWebAuthenticationSession` with callback scheme `moneta`.
- Institution: **Platypus OAuth Bank**, Plaid's Sandbox bank that logs in on its own website (`user_good` / `pass_good`, code `1234`).

## Findings
1. **Mobile-app mode is not an option.** Plaid rejects `is_mobile_app = true` unless `redirect_uri` is also set, and on iOS that must be a universal link. **Browser mode** accepts a custom-scheme `completion_redirect_uri`.
2. **OAuth stays inside the sheet.** The bank's login page opened in the same `ASWebAuthenticationSession` sheet and returned to Plaid inside it, with no app switch and no universal link.
3. **The app gets control back automatically.** When the flow finished, Plaid redirected to `moneta://link-complete`, the sheet closed on its own, and the app received the callback. The callback URL carries no token.
4. **The token comes from `/link/token/get`.** After the callback, `/link/token/get` returned one link session with the `public_token` in `results.item_add_results`. `/item/public_token/exchange` returned an access token, and `/transactions/sync` returned the linked account and transactions (`HISTORICAL_UPDATE_COMPLETE`).

| Bank login inside the sheet | Back in Plaid | App received the callback |
|---|---|---|
| ![](hosted-link/1-bank-login.png) | ![](hosted-link/2-back-in-plaid.png) | ![](hosted-link/3-app-callback.png) |

## Decision
Moneta links banks with Hosted Link in browser mode inside `ASWebAuthenticationSession`, using the callback `moneta://link-complete`. When the callback arrives, it calls `/link/token/get`, then `/item/public_token/exchange`.

## Still to verify during development
- What the sheet returns when the user exits Plaid early or closes the sheet (covered by AA-3 tests).
- Update mode (PL-7) uses the same flow.
