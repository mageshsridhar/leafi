import CommonCrypto
import CryptoKit
import Foundation

enum BackupError: Error, Equatable {
    case wrongPassword
    case notABackup
    case unsupportedVersion
}

/// The backup file on disk: JSON with the key-derivation settings and the sealed data.
struct BackupEnvelope: Codable {
    var format = "leafi-backup"
    var version = 1
    var iterations: Int
    var salt: String
    /// AES-GCM combined box (nonce + ciphertext + tag), base64.
    var ciphertext: String
}

/// B-1: password-encrypted backups. PBKDF2-SHA256 derives a 256-bit key; AES-GCM seals the data,
/// so a wrong password or any change to the file is detected.
enum BackupCodec {
    static let defaultIterations = 600_000

    static func seal(_ data: Data, password: String, iterations: Int = defaultIterations) throws -> Data {
        var salt = Data(count: 16)
        _ = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        let key = try deriveKey(password: password, salt: salt, iterations: iterations)
        let box = try AES.GCM.seal(data, using: key)
        let envelope = BackupEnvelope(iterations: iterations, salt: salt.base64EncodedString(),
                                      ciphertext: box.combined!.base64EncodedString())
        return try JSONEncoder().encode(envelope)
    }

    /// What backups are tagged with: this app's, and the one it wrote while it was called Moneta.
    static let formats: Set<String> = ["leafi-backup", "moneta-backup"]

    static func open(_ file: Data, password: String) throws -> Data {
        guard let envelope = try? JSONDecoder().decode(BackupEnvelope.self, from: file), formats.contains(envelope.format),
              let salt = Data(base64Encoded: envelope.salt), let combined = Data(base64Encoded: envelope.ciphertext)
        else { throw BackupError.notABackup }
        guard envelope.version == 1 else { throw BackupError.unsupportedVersion }
        let key = try deriveKey(password: password, salt: salt, iterations: envelope.iterations)
        do {
            return try AES.GCM.open(AES.GCM.SealedBox(combined: combined), using: key)
        } catch {
            throw BackupError.wrongPassword
        }
    }

    private static func deriveKey(password: String, salt: Data, iterations: Int) throws -> SymmetricKey {
        var key = Data(count: 32)
        let passwordBytes = Array(password.utf8)
        let status = key.withUnsafeMutableBytes { keyBytes in
            salt.withUnsafeBytes { saltBytes in
                CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), passwordBytes.map { CChar(bitPattern: $0) }, passwordBytes.count,
                                     saltBytes.bindMemory(to: UInt8.self).baseAddress, salt.count,
                                     CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(iterations),
                                     keyBytes.bindMemory(to: UInt8.self).baseAddress, 32)
            }
        }
        guard status == kCCSuccess else { throw BackupError.notABackup }
        return SymmetricKey(data: key)
    }
}
