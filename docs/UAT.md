# Mone — User Acceptance Testing

Nov 1, 2026 · @J

## 1. Purpose & Scope

This pass validates Mone's business logic end-to-end on a real or simulated iPhone running iOS 26+, ahead of any visual redesign. It covers correctness of money math, data integrity rules (archive-not-delete, undo, transfer-as-one-record), and the receipt-import pipeline — not visual polish, since the UI is intentionally system-default for this POC.

## 2. Test Environment

- Device or simulator running iOS 26.0+, iPhone only (the app no longer builds for iPad/macOS/visionOS).
- Receipt Import test cases (Section 7) need an Apple Intelligence–eligible device/region for the happy path; the fallback path can be tested on any device/simulator.
- Run once on a fresh install (empty data, default-seeded categories) and once with existing data (to catch migration/merge issues on restore).

## 3. Wallets

| ID | Steps | Expected Result |
| --- | --- | --- |
| W1 | Settings → set Default Currency to "IDR" → Wallets → Add | New Wallet form's currency pre-fills "IDR" |
| W2 | Wallets → Add → name "Cash", opening balance 500000 → Save | Wallet appears in list showing Rp 500.000 |
| W3 | Swipe-delete a wallet with existing transactions | Wallet is archived (disappears from active list), never hard-deleted; its past transactions still show correctly elsewhere |
| W4 | Settings → set Default Wallet to "Cash" → Transactions → Add | New transaction form's wallet picker pre-selects "Cash" |

## 4. Transactions

| ID | Steps | Expected Result |
| --- | --- | --- |
| T1 | Add an expense of Rp 50.000 from Wallet A, category "Makanan & Minuman" | Dashboard total balance and this-month expense both drop by Rp 50.000 |
| T2 | Add an income of Rp 1.000.000 to Wallet A | Balance and this-month income both rise by Rp 1.000.000 |
| T3 | Add a transfer Wallet A → Wallet B, amount Rp 100.000, fee Rp 2.500 | Wallet A balance −102.500, Wallet B balance +100.000; transfer excluded from income/expense totals |
| T4 | Swipe-delete any transaction, then tap "Undo" on the banner | Transaction reappears with identical amount/date/wallet/category; balances match the pre-delete state |
| T5 | Delete a transaction and do NOT tap Undo, then navigate away | Deletion persists; balances reflect the removal |

## 5. Budgets

| ID | Steps | Expected Result |
| --- | --- | --- |
| B1 | Create a category budget, limit Rp 500.000, warn at 80% | Budget appears with a 0% progress bar |
| B2 | Add expenses in that category totaling Rp 420.000 (84%) | Progress bar turns orange (warning threshold crossed) |
| B3 | Add more expenses past Rp 500.000 | Progress bar turns red, "over budget" state shown |
| B4 | Create an Overall budget (no category) | It sums ALL expense transactions in the period, not just one category |
| B5 | Swipe-delete a budget | Budget is archived, disappears from the active list |

## 6. Recurring Transactions

| ID | Steps | Expected Result |
| --- | --- | --- |
| R1 | Create a monthly recurring expense with "Confirm before posting" OFF, start date = today | Relaunch the app → transaction is auto-posted silently; `nextDueDate` advances by one month |
| R2 | Create a recurring expense with "Confirm before posting" ON, start date = yesterday | Relaunch the app → a confirmation sheet appears; tapping "Post" creates the transaction and advances `nextDueDate` |
| R3 | Same as R2, but tap "Skip" instead | No transaction is created; `nextDueDate` still advances to the next occurrence |
| R4 | Create a custom-frequency schedule, every 10 days | `nextDueDate` advances by exactly 10 days after each post/skip |
| R5 | Deactivate a schedule | It no longer generates pending/auto-posted transactions on future launches |

## 7. Receipt Import

| ID | Steps | Expected Result |
| --- | --- | --- |
| I1 | Import tab → pick a real QRIS/bank-transfer/e-wallet screenshot (Apple Intelligence–eligible device) | OCR text extracted, fields (amount/date/merchant/category/wallet hint) pre-filled in the review form |
| I2 | On a device/region where Apple Intelligence is unavailable, import a screenshot | Step fails gracefully; "Enter Manually" button leads to a blank, fully editable review form |
| I3 | Import a screenshot with no readable text (e.g. a blank image) | OCR reports no text found; same manual-entry fallback is reachable |
| I4 | Import a screenshot matching an existing transaction (same amount, within 24h) | Review form shows a "possible duplicate" warning; saving still works but sets `needsReview` |
| I5 | Edit any pre-filled field before saving | Saved transaction reflects the edited values, not the original OCR/model output |

## 8. Dashboard & Reporting

| ID | Steps | Expected Result |
| --- | --- | --- |
| D1 | Mark a wallet "Exclude from total" → check Dashboard | Total balance no longer includes that wallet |
| D2 | Archive a wallet → check Dashboard | Total balance no longer includes that wallet |
| D3 | Settings → set Month Starts On Day to 25 → add a transaction dated the 24th vs the 26th | The 24th counts in the previous period, the 26th in the current one, on both Dashboard and Budgets |
| D4 | Add 6+ transactions | Dashboard's Recent Transactions shows only the latest 5 |

## 9. Export / Backup / Restore

| ID | Steps | Expected Result |
| --- | --- | --- |
| E1 | Settings → Export Transactions (CSV) → share/save the file | CSV opens with a header row and one correct row per transaction |
| E2 | Settings → Export Backup (JSON) → save the file | JSON contains wallets/categories/transactions/budgets with stable ids |
| E3 | Restore the SAME JSON file just exported | No duplicate records are created (existing ids are matched, not recreated) |
| E4 | Import a CSV row referencing a wallet name that doesn't exist | That row is skipped (counted in "Imported X of Y"), app does not crash |
| E5 | Restore a JSON backup from a wallet/category that no longer exists in the current data | Missing wallets/categories are recreated from the backup, transactions linked correctly |

## 10. Settings & Security

| ID | Steps | Expected Result |
| --- | --- | --- |
| S1 | Change Appearance to Dark, then Light, then System | App visually switches each time, matching system when set to System |
| S2 | Enable "Require Face ID / passcode" → background the app (Home button/swipe) → reopen | App shows the lock screen again; Face ID/passcode is required to proceed |
| S3 | With app lock ON, foreground the app WITHOUT backgrounding it first (e.g. switch tabs) | App stays unlocked — no spurious re-lock |
| S4 | Disable app lock → background and reopen | App opens directly, no lock screen |
| S5 | On a device with no biometrics/passcode set at all, enable app lock | App does not get stuck locked out — treats "no lock capability" as unlocked |

## 11. Sign-off

| Field | Value |
| --- | --- |
| Tester |  |
| Date |  |
| Build / commit |  |
| Overall result | Pass / Fail / Pass with notes |

### Defects found

| ID | Section | Description | Severity |
| --- | --- | --- | --- |
|  |  |  |  |
