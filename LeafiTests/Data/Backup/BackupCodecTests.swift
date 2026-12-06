import Foundation
import Testing
@testable import Leafi

struct BackupCodecTests {
    let data = Data("budgets and notes".utf8)

    @Test func roundTripsWithTheRightPassword() throws {
        let file = try BackupCodec.seal(data, password: "correct horse", iterations: 1_000)
        #expect(try BackupCodec.open(file, password: "correct horse") == data)
    }

    @Test func wrongPasswordFails() throws {
        let file = try BackupCodec.seal(data, password: "correct horse", iterations: 1_000)
        #expect(throws: BackupError.wrongPassword) { try BackupCodec.open(file, password: "battery staple") }
    }

    @Test func tamperedFilesFail() throws {
        var file = try BackupCodec.seal(data, password: "pw", iterations: 1_000)
        var envelope = try JSONDecoder().decode(BackupEnvelope.self, from: file)
        var bytes = Data(base64Encoded: envelope.ciphertext)!
        bytes[bytes.count - 1] ^= 0xFF
        envelope.ciphertext = bytes.base64EncodedString()
        file = try JSONEncoder().encode(envelope)
        #expect(throws: BackupError.wrongPassword) { try BackupCodec.open(file, password: "pw") }
    }

    @Test func eachBackupUsesFreshSaltAndNonce() throws {
        let a = try BackupCodec.seal(data, password: "pw", iterations: 1_000)
        let b = try BackupCodec.seal(data, password: "pw", iterations: 1_000)
        #expect(a != b)
    }

    @Test func defaultStrengthMeetsTheCriteria() throws {
        #expect(BackupCodec.defaultIterations >= 600_000)
        let file = try BackupCodec.seal(data, password: "pw")
        let envelope = try JSONDecoder().decode(BackupEnvelope.self, from: file)
        #expect(envelope.format == "leafi-backup" && envelope.version == 1 && envelope.iterations >= 600_000)
    }

    /// The app used to be called Moneta: its backups are tagged "moneta-backup" and must still
    /// restore, since a backup is how data moves from the old app to this one.
    @Test func backupsFromMonetaStillOpen() throws {
        let file = try BackupCodec.seal(data, password: "pw", iterations: 1_000)
        var envelope = try JSONDecoder().decode(BackupEnvelope.self, from: file)
        envelope.format = "moneta-backup"
        #expect(try BackupCodec.open(try JSONEncoder().encode(envelope), password: "pw") == data)
    }

    @Test func notABackupIsRejected() {
        #expect(throws: BackupError.notABackup) { try BackupCodec.open(Data("hello".utf8), password: "pw") }
    }
}
