import Foundation

// Financial domain models were split by bounded context:
// - Expense + bundle-facing payloads: `ExpenseBundle.swift`
// - Debt + obligation snapshot payloads: `Obligation.swift`
// - Generic list/currency decode utilities: `APIResponse.swift`
