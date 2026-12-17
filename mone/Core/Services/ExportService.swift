import Foundation

/// A transaction row parsed from CSV. Wallet/category are names, not
/// resolved references — matching them to existing records is the caller's
/// job (it needs repository access, which this pure service doesn't have).
struct ImportedTransactionRow {
    let date: Date?
    let type: TransactionType?
    let amountMinorUnits: Int64?
    let feeMinorUnits: Int64
    let walletName: String
    let destinationWalletName: String?
    let categoryName: String?
    let note: String
}

struct BackupPayload: Codable {
    let wallets: [WalletDTO]
    let categories: [CategoryDTO]
    let transactions: [TransactionDTO]
    let budgets: [BudgetDTO]
}

struct WalletDTO: Codable {
    let id: UUID
    let name: String
    let type: String
    let currencyCode: String
    let openingBalanceMinorUnits: Int64
    let isArchived: Bool
    let excludeFromTotal: Bool
    let createdAt: Date

    init(_ wallet: Wallet) {
        id = wallet.id
        name = wallet.name
        type = wallet.type.rawValue
        currencyCode = wallet.currencyCode
        openingBalanceMinorUnits = wallet.openingBalanceMinorUnits
        isArchived = wallet.isArchived
        excludeFromTotal = wallet.excludeFromTotal
        createdAt = wallet.createdAt
    }
}

struct CategoryDTO: Codable {
    let id: UUID
    let name: String
    let kind: String
    let iconName: String
    let isArchived: Bool
    let isDefault: Bool
    let sortOrder: Int

    init(_ category: Category) {
        id = category.id
        name = category.name
        kind = category.kind.rawValue
        iconName = category.iconName
        isArchived = category.isArchived
        isDefault = category.isDefault
        sortOrder = category.sortOrder
    }
}

struct TransactionDTO: Codable {
    let id: UUID
    let type: String
    let amountMinorUnits: Int64
    let feeMinorUnits: Int64
    let date: Date
    let note: String
    let tags: [String]
    let needsReview: Bool
    let isRecurringTemplate: Bool
    let sourceWalletID: UUID?
    let destinationWalletID: UUID?
    let categoryID: UUID?
    let createdAt: Date

    init(_ transaction: Transaction) {
        id = transaction.id
        type = transaction.type.rawValue
        amountMinorUnits = transaction.amountMinorUnits
        feeMinorUnits = transaction.feeMinorUnits
        date = transaction.date
        note = transaction.note
        tags = transaction.tags
        needsReview = transaction.needsReview
        isRecurringTemplate = transaction.isRecurringTemplate
        sourceWalletID = transaction.sourceWallet?.id
        destinationWalletID = transaction.destinationWallet?.id
        categoryID = transaction.category?.id
        createdAt = transaction.createdAt
    }
}

struct BudgetDTO: Codable {
    let id: UUID
    let period: String
    let limitMinorUnits: Int64
    let warnThresholdPercent: Int
    let isArchived: Bool
    let categoryID: UUID?

    init(_ budget: Budget) {
        id = budget.id
        period = budget.period.rawValue
        limitMinorUnits = budget.limitMinorUnits
        warnThresholdPercent = budget.warnThresholdPercent
        isArchived = budget.isArchived
        categoryID = budget.category?.id
    }
}

/// Pure, no SwiftData. Applying a restored `BackupPayload` back into the
/// store (matching/creating records) is the caller's job — it needs
/// repository access.
protocol ExportService {
    func exportTransactionsCSV(_ transactions: [Transaction]) -> String
    func parseTransactionsCSV(_ csv: String) -> [ImportedTransactionRow]
    func exportBackup(wallets: [Wallet], categories: [Category], transactions: [Transaction], budgets: [Budget]) throws -> Data
    func restoreBackup(_ data: Data) throws -> BackupPayload
}

struct DefaultExportService: ExportService {
    private static let csvHeader = "Date,Type,Amount,Fee,Wallet,DestinationWallet,Category,Note,NeedsReview"

    func exportTransactionsCSV(_ transactions: [Transaction]) -> String {
        let dateFormatter = ISO8601DateFormatter()
        var lines = [Self.csvHeader]
        for transaction in transactions {
            let fields = [
                dateFormatter.string(from: transaction.date),
                transaction.type.rawValue,
                String(transaction.amountMinorUnits),
                String(transaction.feeMinorUnits),
                transaction.sourceWallet?.name ?? "",
                transaction.destinationWallet?.name ?? "",
                transaction.category?.name ?? "",
                transaction.note,
                String(transaction.needsReview),
            ].map(csvEscape)
            lines.append(fields.joined(separator: ","))
        }
        return lines.joined(separator: "\n")
    }

    func parseTransactionsCSV(_ csv: String) -> [ImportedTransactionRow] {
        let dateFormatter = ISO8601DateFormatter()
        let lines = csv.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        guard lines.count > 1 else { return [] }

        return lines.dropFirst().compactMap { line in
            let fields = parseCSVLine(line)
            guard fields.count >= 9 else { return nil }
            return ImportedTransactionRow(
                date: dateFormatter.date(from: fields[0]),
                type: TransactionType(rawValue: fields[1]),
                amountMinorUnits: Int64(fields[2]),
                feeMinorUnits: Int64(fields[3]) ?? 0,
                walletName: fields[4],
                destinationWalletName: fields[5].isEmpty ? nil : fields[5],
                categoryName: fields[6].isEmpty ? nil : fields[6],
                note: fields[7]
            )
        }
    }

    func exportBackup(wallets: [Wallet], categories: [Category], transactions: [Transaction], budgets: [Budget]) throws -> Data {
        let payload = BackupPayload(
            wallets: wallets.map(WalletDTO.init),
            categories: categories.map(CategoryDTO.init),
            transactions: transactions.map(TransactionDTO.init),
            budgets: budgets.map(BudgetDTO.init)
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(payload)
    }

    func restoreBackup(_ data: Data) throws -> BackupPayload {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(BackupPayload.self, from: data)
    }

    private func csvEscape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }

    private func parseCSVLine(_ line: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        for char in line {
            if inQuotes {
                if char == "\"" {
                    inQuotes = false
                } else {
                    current.append(char)
                }
            } else if char == "\"" {
                inQuotes = true
            } else if char == "," {
                fields.append(current)
                current = ""
            } else {
                current.append(char)
            }
        }
        fields.append(current)
        return fields
    }
}
