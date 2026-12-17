import SwiftUI

struct WalletListView: View {
    @State private var viewModel: WalletListViewModel
    @State private var showingForm = false
    @State private var selectedWallet: Wallet?
    private let walletRepository: WalletRepository
    private let defaultCurrencyCode: String

    init(
        walletRepository: WalletRepository,
        transactionRepository: TransactionRepository,
        balanceCalculator: BalanceCalculating,
        defaultCurrencyCode: String = "IDR"
    ) {
        self.walletRepository = walletRepository
        self.defaultCurrencyCode = defaultCurrencyCode
        _viewModel = State(initialValue: WalletListViewModel(
            walletRepository: walletRepository,
            transactionRepository: transactionRepository,
            balanceCalculator: balanceCalculator
        ))
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.wallets.isEmpty {
                    ContentUnavailableView("No wallets yet", systemImage: "wallet.pass")
                } else {
                    List {
                        ForEach(viewModel.wallets, id: \.id) { wallet in
                            VStack(alignment: .leading, spacing: DesignTokens.Spacing.xs) {
                                Text(wallet.name)
                                Text(CurrencyFormatting.format(
                                    minorUnits: viewModel.balances[wallet.id] ?? wallet.openingBalanceMinorUnits,
                                    currencyCode: wallet.currencyCode
                                ))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { selectedWallet = wallet }
                            .accessibilityAddTraits(.isButton)
                        }
                        .onDelete { indexSet in
                            for index in indexSet {
                                viewModel.archive(viewModel.wallets[index])
                            }
                        }
                    }
                }
            }
            .navigationTitle("Wallets")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Add", systemImage: "plus") { showingForm = true }
                }
            }
            .sheet(isPresented: $showingForm, onDismiss: { viewModel.load() }) {
                WalletFormView(walletRepository: walletRepository, defaultCurrencyCode: defaultCurrencyCode)
            }
            .sheet(item: $selectedWallet, onDismiss: { viewModel.load() }) { wallet in
                WalletFormView(walletRepository: walletRepository, defaultCurrencyCode: defaultCurrencyCode, wallet: wallet)
            }
            .onAppear { viewModel.load() }
        }
    }
}

#Preview {
    WalletListView(
        walletRepository: MockWalletRepository(),
        transactionRepository: MockTransactionRepository(),
        balanceCalculator: BalanceCalculator()
    )
}
