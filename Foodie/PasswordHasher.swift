//
//  PasswordHasher.swift
//  Foodie
//
//  Created by gael martinez on 11/30/26.
//
import CryptoKit
import Foundation

enum PasswordHasher {
    static func makeSalt() -> String { UUID().uuidString }

    static func hash(_ password: String, salt: String) -> String {
        let digest = SHA256.hash(data: Data((salt + password).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
