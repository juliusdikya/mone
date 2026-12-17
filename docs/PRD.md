# Mone — Product Requirements Document

Nov 1, 2026 · @J

## 1. Overview

Mone is an iOS proof-of-concept for personal finance: a multi-wallet expense and income tracker whose differentiator is importing transactions straight from screenshots (receipts, payment confirmations, bank/e-wallet transfer proofs) instead of manual entry. It targets Indonesian users (IDR, QRIS, GoPay/OVO/DANA/ShopeePay, BCA/Mandiri/BRI/BNI transfers) and runs fully on-device — no backend, no network calls, no third-party SDKs — using SwiftData for storage and Apple's Foundation Models + Vision for the import pipeline.

## 2. Goals & Success Criteria

- Prove the full business-logic surface (wallets, transactions, transfers, budgets, recurring, reporting, screenshot import, export/backup, settings/security) works correctly end-to-end on-device.
- Money math is never wrong: integer minor units, derived balances, transfers excluded from income/expense totals.
- Screenshot import produces a reviewable, editable draft — never an auto-saved transaction.
- Explicitly NOT a goal: visual design. UI is System-default controls only (List/Form/NavigationStack); the real UI is designed separately later, and every View is swappable without touching ViewModels/Services/Models.

## 3. Target Users

Indonesian individuals juggling multiple wallets (cash, bank, e-wallet) who want to log spending faster than manual entry by importing a screenshot. Locale assumptions: IDR currency (zero minor-unit decimals), dd/MM/yyyy dates, a "month starts on day N" pay-cycle setting (many are paid the 25th–1st, not calendar month), and OCR tuned for Indonesian + English receipt text.

## 4. Scope — Core (P0)

## 4. Scope — Core (P0, built)

| Feature | What's implemented |
| --- | --- |
| Dashboard | Total balance (excl. archived/excluded wallets), this-month income/expense/net, 5 most recent transactions |
| Wallets | Create, archive (never hard delete), opening balance, type (cash/bank/e-wallet/other) |
| Transactions | Income, expense, transfer (one record, optional fee), delete with undo; adjustment type reserved for balance corrections |
| Categories | Default seeded set (income + expense), archive-only |
| Budgets | Monthly, overall or per-category, warn-threshold %, progress/over-budget state |
| Recurring | Daily/weekly/monthly/custom schedules, auto-post or confirm-before-posting queue on launch |
| Receipt Import | PhotosPicker → Vision OCR → Foundation Models structuring → deterministic validation → editable review → manual-entry fallback |
| Reports | Pure `ReportingService`: configurable month boundary, income/expense/net, daily average |
| Export/Backup | CSV export/import, JSON backup export/restore (merge by id) |
| Settings & Security | Month-start-day, default wallet/currency, appearance, Face ID/passcode app lock |

## 5. Scope — Stretch / Deferred

- Share Extension / App Intent import (import a screenshot straight from the Photos share sheet or Shortcuts) — not built.
- Savings goals — not built.
- Receipt image attachment (keeping the original screenshot on the transaction) — not built; only the extracted text is kept.
- Fuzzy wallet/category suggestion on import — currently simple case-insensitive string matching.
- A dedicated unit-test target — `Tests/` exists as a folder but isn't wired to an XCTest/Swift Testing target yet.

## 6. Money & Data Integrity Rules

- Every amount is `Int64` minor units — `Double` is never used for money.
- A transfer is ONE transaction record (source + destination wallet, optional fee); it never counts as income or expense in any report.
- A wallet's balance is never a stored value — it's always `openingBalance + every transaction touching it`, computed by `BalanceCalculator`.
- Wallets and categories with history are archived, never hard-deleted.
- Deleting a transaction supports undo (a plain-value snapshot, not a dangling model reference).
- Month boundaries respect a configurable "month starts on day N" (1–28) setting instead of the calendar month.

## 7. Architecture Overview

Strict MVVM. Models are SwiftData entities + pure value types; ViewModels are `@Observable @MainActor` and depend only on protocols; Views are declarative and dumb. All dependency injection is via initializers — no singletons, no hidden global state — composed once in a single `DependencyContainer` (the app's composition root).

Services/repositories, all protocol-first: `WalletRepository`, `CategoryRepository`, `TransactionRepository`, `BudgetRepository`, `RecurringScheduleRepository`, `BalanceCalculating`, `ReportingService`, `BudgetProgressCalculating`, `RecurringTransactionService`, `ReceiptOCRService`, `ReceiptParsingService`, `ReceiptValidationService`, `ExportService`, `AppSettingsStore`, `AppLockService`.

Folder structure: `App/` (entry point, composition), `Core/Models|Services|Utilities|DesignTokens`, `Features/<Dashboard, Wallets, Transactions, Budgets, ReceiptImport, Settings>`, `Resources/`, `Tests/`.

## 8. Receipt Import Pipeline

1. `PhotosPicker` — user picks a screenshot.
2. Vision `RecognizeTextRequest` (iOS 18+ Swift-native API) — OCR in Indonesian + English, accurate mode.
3. `LanguageModelSession` (Foundation Models) with a `@Generable` `ParsedReceipt` schema — structures the OCR'd **text** into amount, currency, merchant, date, suggested category/wallet, transaction kind, note.
4. `ReceiptValidationService` — deterministic re-check in plain Swift: amount > 0, date not in the future, duplicate detection against existing transactions. The model's output is never trusted directly.
5. Editable review screen — nothing is saved without explicit user confirmation; a "needs review" flag is set when validation found issues or a possible duplicate.

Important platform note: Apple's multimodal `Attachment` API (sending the *image itself* to the model) requires **iOS 27**, confirmed against current Apple documentation. This project's minimum is iOS 26, so the pipeline sends only OCR'd **text** to the model — never the image — by design, not as a workaround.

## 9. Platform & Technical Constraints

- Swift (latest stable), SwiftUI, Swift Concurrency; no Combine.
- Minimum iOS 26, **iPhone only** (`TARGETED_DEVICE_FAMILY = 1`; iPad/macOS/visionOS deliberately excluded from `SUPPORTED_PLATFORMS`).
- Persistence: SwiftData only. No backend, no network calls, no third-party SDKs.
- Receipt parsing requires an Apple Intelligence–eligible device/region; `SystemLanguageModel.availability` is checked and the UI falls back to fully manual entry ("Enter Manually") when unavailable.

## 10. Known Limitations

- App lock re-locks when the app backgrounds, but there's no finer-grained re-check (e.g. an idle timeout while foregrounded).
- The original receipt screenshot isn't persisted — only the OCR text and parsed fields.
- Wallet/category suggestion on import is simple case-insensitive string matching, not fuzzy matching.
- CSV import and JSON restore assume well-formed exports from this app; malformed rows are skipped silently (counted in the "Imported X of Y" status), not individually reported.
- `Tests/` is an empty folder; no automated test target exists yet despite the architecture being written to be testable.

## 11. Open Questions

- [ ] Final UI design — explicitly deferred; who owns it and on what timeline?
- [ ] Do multi-currency wallets need cross-currency conversion for the Dashboard's total balance, or is per-wallet-currency display enough?
- [ ] Is bumping the minimum OS to iOS 27 (to unlock true multimodal image prompting) worth it later, trading reach for a simpler/stronger import pipeline?
- [ ] Should the receipt image itself be retained (with user consent) for audit/review purposes?
