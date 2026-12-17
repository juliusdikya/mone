import Foundation

/// Standalone checks compiled with the models, repositories, mocks and form view models.
@main
struct EditingChecks {
    @MainActor static func main() throws {
        let wallet = Wallet(name: "Cash", type: .cash, currencyCode: "IDR", openingBalanceMinorUnits: 1000)
        let other = Wallet(name: "Bank", type: .bank, currencyCode: "IDR")
        let category = Category(name: "Food", kind: .expense)
        let wallets = MockWalletRepository(wallets: [wallet, other])
        let walletForm = WalletFormViewModel(walletRepository: wallets, wallet: wallet)
        walletForm.name = "Pocket"
        walletForm.openingBalanceText = "9999"
        assert(wallet.name == "Cash", "Draft must not mutate wallet")
        assert(walletForm.save())
        assert(wallet.name == "Pocket" && wallet.openingBalanceMinorUnits == 1000)
        let walletCount = try wallets.fetchAll(includeArchived: true).count
        assert(walletCount == 2)

        let expense = Transaction(type: .expense, amountMinorUnits: 100, sourceWallet: wallet, category: category)
        let transactions = MockTransactionRepository(transactions: [expense])
        let form = TransactionFormViewModel(transactionRepository: transactions, wallets: [wallet, other], categories: [category], transaction: expense)
        form.amountText = "200"
        assert(expense.amountMinorUnits == 100)
        assert(form.save())
        assert(transactions.transactions.count == 1)
        assert(BalanceCalculator().balance(wallet: wallet, transactions: transactions.transactions) == 800)
        form.type = .transfer
        form.destinationWalletID = other.id
        form.feeText = "10"
        assert(form.save())
        assert(expense.category == nil)
        assert(BalanceCalculator().balance(wallet: wallet, transactions: transactions.transactions) == 790)
        assert(BalanceCalculator().balance(wallet: other, transactions: transactions.transactions) == 200)
        form.destinationWalletID = wallet.id
        assert(!form.save())
        assert(expense.destinationWallet?.id == other.id)

        let budget = Budget(limitMinorUnits: 500, category: category)
        let budgets = MockBudgetRepository(budgets: [budget])
        let budgetForm = BudgetFormViewModel(budgetRepository: budgets, categories: [category], budget: budget)
        budgetForm.limitText = "700"
        budgetForm.categoryID = nil
        assert(budgetForm.save())
        assert(budget.limitMinorUnits == 700 && budget.category == nil)
        let budgetCount = try budgets.fetchAll(includeArchived: true).count
        assert(budgetCount == 1)

        let template = Transaction(type: .expense, amountMinorUnits: 50, isRecurringTemplate: true, sourceWallet: wallet, category: category)
        let schedule = RecurringSchedule(frequency: .monthly, nextDueDate: .now, templateTransaction: template)
        let schedules = MockRecurringScheduleRepository(schedules: [schedule])
        let recurringForm = RecurringScheduleFormViewModel(transactionRepository: transactions, scheduleRepository: schedules, wallets: [wallet], categories: [category], schedule: schedule)
        recurringForm.amountText = "300"
        recurringForm.frequency = .custom
        recurringForm.customIntervalDaysText = "14"
        assert(recurringForm.save())
        assert(template.amountMinorUnits == 300 && template.isRecurringTemplate)
        assert(schedule.customIntervalDays == 14 && schedule.frequency == .custom)
        assert(transactions.transactions.count == 1 && expense.amountMinorUnits == 200)
        let scheduleCount = try schedules.fetchAll(includeInactive: true).count
        assert(scheduleCount == 1)
        print("Editing checks passed")
    }
}
