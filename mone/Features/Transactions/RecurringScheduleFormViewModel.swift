import Foundation

/// Covers income/expense only. Transfers aren't supported as recurring
/// templates in this POC — bills/salary/subscriptions are the target use case.
@Observable
@MainActor
final class RecurringScheduleFormViewModel {
    var type: TransactionType = .expense
    var amountText: String = ""
    var note: String = ""
    var sourceWalletID: UUID?
    var categoryID: UUID?
    var frequency: RecurrenceFrequency = .monthly
    var customIntervalDaysText: String = "30"
    var startDate: Date = .now
    var requiresConfirmation: Bool = true
    private(set) var errorMessage: String?

    let wallets: [Wallet]
    let categories: [Category]

    private let transactionRepository: TransactionRepository
    private let scheduleRepository: RecurringScheduleRepository
    private let schedule: RecurringSchedule?
    var isEditing: Bool { schedule != nil }

    init(
        transactionRepository: TransactionRepository,
        scheduleRepository: RecurringScheduleRepository,
        wallets: [Wallet],
        categories: [Category],
        schedule: RecurringSchedule? = nil
    ) {
        self.transactionRepository = transactionRepository
        self.scheduleRepository = scheduleRepository
        self.schedule = schedule
        self.wallets = wallets
        self.categories = categories
        self.sourceWalletID = wallets.first?.id
        if let schedule {
            let template = schedule.templateTransaction
            type = template.type
            amountText = String(template.amountMinorUnits)
            note = template.note
            sourceWalletID = template.sourceWallet?.id
            categoryID = template.category?.id
            frequency = schedule.frequency
            customIntervalDaysText = String(schedule.customIntervalDays ?? 30)
            startDate = schedule.nextDueDate
            requiresConfirmation = schedule.requiresConfirmation
        }
    }

    var categoriesForSelectedType: [Category] {
        let kind: CategoryKind = type == .income ? .income : .expense
        return categories.filter { $0.kind == kind }
    }

    @discardableResult
    func save() -> Bool {
        guard let amount = CurrencyFormatting.parseMinorUnits(from: amountText), amount > 0 else {
            errorMessage = "Enter an amount greater than zero."
            return false
        }
        guard let sourceWalletID, let wallet = wallets.first(where: { $0.id == sourceWalletID }) else {
            errorMessage = "Select a wallet."
            return false
        }
        guard let categoryID, let category = categoriesForSelectedType.first(where: { $0.id == categoryID }) else {
            errorMessage = "Select a category."
            return false
        }

        var customIntervalDays: Int?
        if frequency == .custom {
            guard let days = Int(customIntervalDaysText), days > 0 else {
                errorMessage = "Enter a custom interval in days."
                return false
            }
            customIntervalDays = days
        }

        do {
            if let schedule {
                let template = schedule.templateTransaction
                let oldTemplate = (template.type, template.amountMinorUnits, template.note, template.sourceWallet, template.category)
                let oldSchedule = (schedule.frequency, schedule.customIntervalDays, schedule.nextDueDate, schedule.requiresConfirmation)
                template.type = type
                template.amountMinorUnits = amount
                template.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
                template.sourceWallet = wallet
                template.category = category
                schedule.frequency = frequency
                schedule.customIntervalDays = customIntervalDays
                schedule.nextDueDate = startDate
                schedule.requiresConfirmation = requiresConfirmation
                do {
                    try scheduleRepository.update(schedule)
                } catch {
                    (template.type, template.amountMinorUnits, template.note, template.sourceWallet, template.category) = oldTemplate
                    (schedule.frequency, schedule.customIntervalDays, schedule.nextDueDate, schedule.requiresConfirmation) = oldSchedule
                    throw error
                }
            } else {
                let template = try transactionRepository.create(
                    Transaction(
                        type: type,
                        amountMinorUnits: amount,
                        note: note.trimmingCharacters(in: .whitespacesAndNewlines),
                        isRecurringTemplate: true,
                        sourceWallet: wallet,
                        category: category
                    )
                )
                try scheduleRepository.create(
                    templateTransaction: template,
                    frequency: frequency,
                    customIntervalDays: customIntervalDays,
                    nextDueDate: startDate,
                    requiresConfirmation: requiresConfirmation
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
