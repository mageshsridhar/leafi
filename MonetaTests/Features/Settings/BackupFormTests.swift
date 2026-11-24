import Foundation
import Testing
@testable import Moneta

struct BackupFormTests {
    @Test func passwordNeedsEightCharactersAndAMatch() {
        #expect(BackupForm.problem(password: "short", confirm: "short") == "Use at least 8 characters.")
        #expect(BackupForm.problem(password: "longenough", confirm: "different") == "Passwords don't match.")
        #expect(BackupForm.problem(password: "longenough", confirm: "longenough") == nil)
    }

    @Test func fileNameIncludesTheDate() {
        #expect(BackupForm.fileName(on: LocalDate(year: 2026, month: 11, day: 23)) == "Moneta Backup 2026-11-23")
    }

    @Test func restoreMessages() {
        #expect(BackupForm.message(for: BackupError.wrongPassword) == "Wrong password, or the file was changed. Nothing was restored.")
        #expect(BackupForm.message(for: BackupError.notABackup) == "That file isn't a Moneta backup.")
        #expect(BackupForm.restoredMessage == "Restored. If any cards are missing, re-link them and your edits will reappear.")
    }
}
