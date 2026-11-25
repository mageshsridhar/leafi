/// Switches for whole features. Turning one off hides its screens; its code and saved data stay.
enum Features {
    /// Moneta is an expense tracker for now: budgets, rollover and budget health are hidden.
    /// Budgets people already set stay in the store and in backups.
    static let budgets = false
}
