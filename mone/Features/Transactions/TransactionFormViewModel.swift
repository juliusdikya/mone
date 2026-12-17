import Foundation

/// Covers income/expense/transfer entry. `adjustment` transactions are
/// created only through the wallet balance-correction flow, not this form.
@Observable
@MainActor
final class TransactionFormViewModel {
    var type: TransactionType = .expense
    var amountText: String = ""
    var feeText: String = ""
    var date: Date = .now
    var note: String = ""
    var sourceWalletID: UUID?
    var destinationWalletID: UUID?
    var categoryID: UUID?
    private(set) var errorMessage: String?

    let wallets: [Wallet]
    let categories: [Category]

    private let transactionRepository: TransactionRepository
    private let transaction: Transaction?
    var isEditing: Bool { transaction != nil }

    init(
        transactionRepository: TransactionRepository,
        wallets: [Wallet],
        categories: [Category],
        defaultWalletID: UUID? = nil,
        transaction: Transaction? = nil
    ) {
        self.transactionRepository = transactionRepository
        self.transaction = transaction
        self.wallets = wallets
        self.categories = categories
        if let defaultWalletID, wallets.contains(where: { $0.id == defaultWalletID }) {
            self.sourceWalletID = defaultWalletID
        } else {
            self.sourceWalletID = wallets.first?.id
        }
        if let transaction {
            type = transaction.type
            amountText = String(transaction.amountMinorUnits)
            feeText = String(transaction.feeMinorUnits)
            date = transaction.date
            note = transaction.note
            sourceWalletID = transaction.sourceWallet?.id
            destinationWalletID = transaction.destinationWallet?.id
            categoryID = transaction.category?.id
        }
    }

    var categoriesForSelectedType: [Category] {
        guard type != .transfer else { return [] }
        let kind: CategoryKind = type == .income ? .income : .expense
        return categories.filter { $0.kind == kind }
    }

    @discardableResult
    func save() -> Bool {
        guard let magnitude = CurrencyFormatting.parseMinorUnits(from: amountText), magnitude > 0 else {
            errorMessage = "Enter an amount greater than zero."
            return false
        }
        let amount = type == .adjustment && amountText.trimmingCharacters(in: .whitespaces).hasPrefix("-") ? -magnitude : magnitude
        guard let sourceWalletID, let sourceWallet = wallets.first(where: { $0.id == sourceWalletID }) else {
            errorMessage = "Select a wallet."
            return false
        }

        var destinationWallet: Wallet?
        var fee: Int64 = 0
        if type == .transfer {
            guard let destinationWalletID, let destination = wallets.first(where: { $0.id == destinationWalletID }) else {
                errorMessage = "Select a destination wallet."
                return false
            }
            guard destination.id != sourceWallet.id else {
                errorMessage = "Source and destination wallets must differ."
                return false
            }
            destinationWallet = destination
            fee = CurrencyFormatting.parseMinorUnits(from: feeText) ?? 0
        }

        var category: Category?
        if type != .transfer && type != .adjustment {
            guard let categoryID, let selected = categoriesForSelectedType.first(where: { $0.id == categoryID }) else {
                errorMessage = "Select a category."
                return false
            }
            category = selected
        }

        let edited = Transaction(
            type: type,
            amountMinorUnits: amount,
            feeMinorUnits: fee,
            date: date,
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            sourceWallet: sourceWallet,
            destinationWallet: destinationWallet,
            category: category
        )

        do {
            if let transaction {
                let old = (transaction.type, transaction.amountMinorUnits, transaction.feeMinorUnits,
                           transaction.date, transaction.note, transaction.sourceWallet,
                           transaction.destinationWallet, transaction.category)
                transaction.type = edited.type
                transaction.amountMinorUnits = edited.amountMinorUnits
                transaction.feeMinorUnits = edited.feeMinorUnits
                transaction.date = edited.date
                transaction.note = edited.note
                transaction.sourceWallet = edited.sourceWallet
                transaction.destinationWallet = edited.destinationWallet
                transaction.category = edited.category
                do { try transactionRepository.update(transaction) } catch {
                    (transaction.type, transaction.amountMinorUnits, transaction.feeMinorUnits,
                     transaction.date, transaction.note, transaction.sourceWallet,
                     transaction.destinationWallet, transaction.category) = old
                    throw error
                }
            } else {
                try transactionRepository.create(edited)
            }
            errorMessage = nil
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
