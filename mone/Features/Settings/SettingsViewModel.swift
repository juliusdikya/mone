import Foundation

@Observable
@MainActor
final class SettingsViewModel {
    private(set) var statusMessage: String?
    let wallets: [Wallet]

    let settingsStore: AppSettingsStore

    private let walletRepository: WalletRepository
    private let categoryRepository: CategoryRepository
    private let transactionRepository: TransactionRepository
    private let budgetRepository: BudgetRepository
    private let exportService: ExportService

    init(
        settingsStore: AppSettingsStore,
        walletRepository: WalletRepository,
        categoryRepository: CategoryRepository,
        transactionRepository: TransactionRepository,
        budgetRepository: BudgetRepository,
        exportService: ExportService
    ) {
        self.settingsStore = settingsStore
        self.walletRepository = walletRepository
        self.categoryRepository = categoryRepository
        self.transactionRepository = transactionRepository
        self.budgetRepository = budgetRepository
        self.exportService = exportService
        self.wallets = (try? walletRepository.fetchAll(includeArchived: false)) ?? []
    }

    func exportTransactionsCSVData() -> Data {
        let transactions = (try? transactionRepository.fetchAll(filter: .none)) ?? []
        return Data(exportService.exportTransactionsCSV(transactions).utf8)
    }

    func exportBackupData() -> Data? {
        do {
            let wallets = try walletRepository.fetchAll(includeArchived: true)
            let categories = try categoryRepository.fetchAll(kind: nil, includeArchived: true)
            let transactions = try transactionRepository.fetchAll(filter: TransactionFilter(includeRecurringTemplates: true))
            let budgets = try budgetRepository.fetchAll(includeArchived: true)
            return try exportService.exportBackup(
                wallets: wallets,
                categories: categories,
                transactions: transactions,
                budgets: budgets
            )
        } catch {
            statusMessage = error.localizedDescription
            return nil
        }
    }

    func restoreBackup(from data: Data) {
        do {
            let payload = try exportService.restoreBackup(data)
            try apply(payload)
            statusMessage = "Backup restored."
        } catch {
            statusMessage = "Restore failed: \(error.localizedDescription)"
        }
    }

    func importTransactionsCSV(from data: Data) {
        guard let csv = String(data: data, encoding: .utf8) else {
            statusMessage = "Could not read file as text."
            return
        }
        let rows = exportService.parseTransactionsCSV(csv)
        do {
            let wallets = try walletRepository.fetchAll(includeArchived: true)
            let categories = try categoryRepository.fetchAll(kind: nil, includeArchived: true)
            var imported = 0
            for row in rows {
                guard let type = row.type,
                      let amount = row.amountMinorUnits,
                      let wallet = wallets.first(where: { $0.name == row.walletName }) else { continue }
                let destination = row.destinationWalletName.flatMap { name in wallets.first { $0.name == name } }
                let category = row.categoryName.flatMap { name in categories.first { $0.name == name } }
                let transaction = Transaction(
                    type: type,
                    amountMinorUnits: amount,
                    feeMinorUnits: row.feeMinorUnits,
                    date: row.date ?? .now,
                    note: row.note,
                    needsReview: row.date == nil,
                    sourceWallet: wallet,
                    destinationWallet: destination,
                    category: category
                )
                try transactionRepository.create(transaction)
                imported += 1
            }
            statusMessage = "Imported \(imported) of \(rows.count) rows."
        } catch {
            statusMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    /// Merges a restored payload: existing records (matched by id) are left
    /// untouched, only missing ones are (re)created.
    private func apply(_ payload: BackupPayload) throws {
        var walletByOldID: [UUID: Wallet] = [:]
        let existingWallets = try walletRepository.fetchAll(includeArchived: true)
        for dto in payload.wallets {
            if let existing = existingWallets.first(where: { $0.id == dto.id }) {
                walletByOldID[dto.id] = existing
                continue
            }
            walletByOldID[dto.id] = try walletRepository.create(
                name: dto.name,
                type: WalletType(rawValue: dto.type) ?? .other,
                currencyCode: dto.currencyCode,
                openingBalanceMinorUnits: dto.openingBalanceMinorUnits,
                excludeFromTotal: dto.excludeFromTotal
            )
        }

        var categoryByOldID: [UUID: Category] = [:]
        let existingCategories = try categoryRepository.fetchAll(kind: nil, includeArchived: true)
        for dto in payload.categories {
            if let existing = existingCategories.first(where: { $0.id == dto.id }) {
                categoryByOldID[dto.id] = existing
                continue
            }
            categoryByOldID[dto.id] = try categoryRepository.create(
                name: dto.name,
                kind: CategoryKind(rawValue: dto.kind) ?? .expense,
                iconName: dto.iconName,
                sortOrder: dto.sortOrder
            )
        }

        let existingTransactionIDs = Set(
            try transactionRepository.fetchAll(filter: TransactionFilter(includeRecurringTemplates: true)).map(\.id)
        )
        for dto in payload.transactions where !existingTransactionIDs.contains(dto.id) {
            try transactionRepository.create(Transaction(
                type: TransactionType(rawValue: dto.type) ?? .expense,
                amountMinorUnits: dto.amountMinorUnits,
                feeMinorUnits: dto.feeMinorUnits,
                date: dto.date,
                note: dto.note,
                tags: dto.tags,
                needsReview: dto.needsReview,
                isRecurringTemplate: dto.isRecurringTemplate,
                sourceWallet: dto.sourceWalletID.flatMap { walletByOldID[$0] },
                destinationWallet: dto.destinationWalletID.flatMap { walletByOldID[$0] },
                category: dto.categoryID.flatMap { categoryByOldID[$0] }
            ))
        }

        let existingBudgetIDs = Set(try budgetRepository.fetchAll(includeArchived: true).map(\.id))
        for dto in payload.budgets where !existingBudgetIDs.contains(dto.id) {
            try budgetRepository.create(
                period: BudgetPeriod(rawValue: dto.period) ?? .monthly,
                limitMinorUnits: dto.limitMinorUnits,
                warnThresholdPercent: dto.warnThresholdPercent,
                category: dto.categoryID.flatMap { categoryByOldID[$0] }
            )
        }
    }
}
