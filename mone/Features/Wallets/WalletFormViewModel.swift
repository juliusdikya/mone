import Foundation

@Observable
@MainActor
final class WalletFormViewModel {
    var name: String = ""
    var type: WalletType = .cash
    var currencyCode: String = "IDR"
    var openingBalanceText: String = ""
    var excludeFromTotal: Bool = false
    private(set) var errorMessage: String?

    private let walletRepository: WalletRepository
    private let wallet: Wallet?
    var isEditing: Bool { wallet != nil }

    init(walletRepository: WalletRepository, defaultCurrencyCode: String = "IDR", wallet: Wallet? = nil) {
        self.walletRepository = walletRepository
        self.wallet = wallet
        self.currencyCode = wallet?.currencyCode ?? defaultCurrencyCode
        if let wallet {
            name = wallet.name
            type = wallet.type
            openingBalanceText = String(wallet.openingBalanceMinorUnits)
            excludeFromTotal = wallet.excludeFromTotal
        }
    }

    var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    @discardableResult
    func save() -> Bool {
        guard canSave else {
            errorMessage = "Wallet name is required."
            return false
        }
        let openingBalance = CurrencyFormatting.parseMinorUnits(from: openingBalanceText) ?? 0
        do {
            if let wallet {
                let old = (wallet.name, wallet.type, wallet.excludeFromTotal)
                wallet.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                wallet.type = type
                wallet.excludeFromTotal = excludeFromTotal
                do { try walletRepository.update(wallet) } catch {
                    (wallet.name, wallet.type, wallet.excludeFromTotal) = old
                    throw error
                }
            } else {
                try walletRepository.create(
                    name: name.trimmingCharacters(in: .whitespaces),
                    type: type,
                    currencyCode: currencyCode,
                    openingBalanceMinorUnits: openingBalance,
                    excludeFromTotal: excludeFromTotal
                )
            }
            errorMessage = nil
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
