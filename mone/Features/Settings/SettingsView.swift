import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @State private var viewModel: SettingsViewModel
    @State private var csvExportURL: URL?
    @State private var backupExportURL: URL?
    @State private var showingCSVImporter = false
    @State private var showingRestoreImporter = false

    init(
        settingsStore: AppSettingsStore,
        walletRepository: WalletRepository,
        categoryRepository: CategoryRepository,
        transactionRepository: TransactionRepository,
        budgetRepository: BudgetRepository,
        exportService: ExportService
    ) {
        _viewModel = State(initialValue: SettingsViewModel(
            settingsStore: settingsStore,
            walletRepository: walletRepository,
            categoryRepository: categoryRepository,
            transactionRepository: transactionRepository,
            budgetRepository: budgetRepository,
            exportService: exportService
        ))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("General") {
                    Stepper(
                        "Month starts on day \(viewModel.settingsStore.monthStartDay)",
                        value: Binding(
                            get: { viewModel.settingsStore.monthStartDay },
                            set: { viewModel.settingsStore.monthStartDay = $0 }
                        ),
                        in: 1...28
                    )
                    Picker("Default wallet", selection: Binding(
                        get: { viewModel.settingsStore.defaultWalletID },
                        set: { viewModel.settingsStore.defaultWalletID = $0 }
                    )) {
                        Text("None").tag(UUID?.none)
                        ForEach(viewModel.wallets, id: \.id) { wallet in
                            Text(wallet.name).tag(Optional(wallet.id))
                        }
                    }
                    Picker("Appearance", selection: Binding(
                        get: { viewModel.settingsStore.colorScheme },
                        set: { viewModel.settingsStore.colorScheme = $0 }
                    )) {
                        ForEach(AppColorScheme.allCases) { scheme in
                            Text(scheme.rawValue.capitalized).tag(scheme)
                        }
                    }
                }

                Section("Security") {
                    Toggle("Require Face ID / passcode", isOn: Binding(
                        get: { viewModel.settingsStore.appLockEnabled },
                        set: { viewModel.settingsStore.appLockEnabled = $0 }
                    ))
                }

                Section("Data") {
                    Button("Export Transactions (CSV)") {
                        csvExportURL = writeTempFile(data: viewModel.exportTransactionsCSVData(), name: "transactions.csv")
                    }
                    if let csvExportURL {
                        ShareLink(item: csvExportURL)
                    }

                    Button("Export Backup (JSON)") {
                        if let data = viewModel.exportBackupData() {
                            backupExportURL = writeTempFile(data: data, name: "mone-backup.json")
                        }
                    }
                    if let backupExportURL {
                        ShareLink(item: backupExportURL)
                    }

                    Button("Import Transactions (CSV)") { showingCSVImporter = true }
                    Button("Restore Backup (JSON)") { showingRestoreImporter = true }

                    if let statusMessage = viewModel.statusMessage {
                        Text(statusMessage).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Settings")
            .fileImporter(isPresented: $showingCSVImporter, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
                handleImport(result) { data in viewModel.importTransactionsCSV(from: data) }
            }
            .fileImporter(isPresented: $showingRestoreImporter, allowedContentTypes: [.json]) { result in
                handleImport(result) { data in viewModel.restoreBackup(from: data) }
            }
        }
    }

    private func writeTempFile(data: Data, name: String) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    private func handleImport(_ result: Result<URL, Error>, _ onData: (Data) -> Void) {
        guard case .success(let url) = result else { return }
        let didStartAccess = url.startAccessingSecurityScopedResource()
        defer { if didStartAccess { url.stopAccessingSecurityScopedResource() } }
        if let data = try? Data(contentsOf: url) {
            onData(data)
        }
    }
}

#Preview {
    SettingsView(
        settingsStore: UserDefaultsAppSettingsStore(defaults: UserDefaults(suiteName: "preview") ?? .standard),
        walletRepository: MockWalletRepository(),
        categoryRepository: MockCategoryRepository(),
        transactionRepository: MockTransactionRepository(),
        budgetRepository: MockBudgetRepository(),
        exportService: DefaultExportService()
    )
}
