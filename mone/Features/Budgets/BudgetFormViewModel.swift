import Foundation

@Observable
@MainActor
final class BudgetFormViewModel {
    var limitText: String = ""
    var warnThresholdPercent: Int = 80
    /// nil = overall budget across all expense categories.
    var categoryID: UUID?
    private(set) var errorMessage: String?

    let expenseCategories: [Category]

    private let budgetRepository: BudgetRepository
    private let budget: Budget?
    var isEditing: Bool { budget != nil }

    init(budgetRepository: BudgetRepository, categories: [Category], budget: Budget? = nil) {
        self.budgetRepository = budgetRepository
        self.budget = budget
        if let budget {
            limitText = String(budget.limitMinorUnits)
            warnThresholdPercent = budget.warnThresholdPercent
            categoryID = budget.category?.id
        }
        self.expenseCategories = categories.filter { $0.kind == .expense }
    }

    @discardableResult
    func save() -> Bool {
        guard let limit = CurrencyFormatting.parseMinorUnits(from: limitText), limit > 0 else {
            errorMessage = "Enter a limit greater than zero."
            return false
        }
        let category = expenseCategories.first { $0.id == categoryID }
        do {
            if let budget {
                let old = (budget.limitMinorUnits, budget.warnThresholdPercent, budget.category)
                budget.limitMinorUnits = limit
                budget.warnThresholdPercent = warnThresholdPercent
                budget.category = category
                do { try budgetRepository.update(budget) } catch {
                    (budget.limitMinorUnits, budget.warnThresholdPercent, budget.category) = old
                    throw error
                }
            } else {
                try budgetRepository.create(
                    period: .monthly,
                    limitMinorUnits: limit,
                    warnThresholdPercent: warnThresholdPercent,
                    category: category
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
