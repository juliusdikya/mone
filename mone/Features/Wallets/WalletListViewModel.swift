import Foundation

@Observable
@MainActor
final class WalletListViewModel {
    private(set) var wallets: [Wallet] = []
    private(set) var balances: [UUID: Int64] = [:]
    private(set) var errorMessage: String?

    private let walletRepository: WalletRepository
    private let transactionRepository: TransactionRepository
    private let balanceCalculator: BalanceCalculating

    init(
        walletRepository: WalletRepository,
        transactionRepository: TransactionRepository,
        balanceCalculator: BalanceCalculating
    ) {
        self.walletRepository = walletRepository
        self.transactionRepository = transactionRepository
        self.balanceCalculator = balanceCalculator
    }

    func load() {
        do {
            let wallets = try walletRepository.fetchAll(includeArchived: false)
            let transactions = try transactionRepository.fetchAll(filter: .none)
            balances = Dictionary(uniqueKeysWithValues: wallets.map { wallet in
                (wallet.id, balanceCalculator.balance(wallet: wallet, transactions: transactions))
            })
            self.wallets = wallets
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func archive(_ wallet: Wallet) {
        do {
            try walletRepository.archive(wallet)
            load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
