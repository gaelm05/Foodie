2. Password hashing

New file PasswordHasher.swift. Never store the password itself, only a salted hash:

swift
import CryptoKit
import Foundation

enum PasswordHasher {
    static func makeSalt() -> String { UUID().uuidString }

    static func hash(_ password: String, salt: String) -> String {
        let digest = SHA256.hash(data: Data((salt + password).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}