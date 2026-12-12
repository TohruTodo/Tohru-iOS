//
//  GitOID.swift
//  Tohru
//
//  Object identifiers and SHA-1 hashing.
//

import Foundation
import CryptoKit

struct GitOID: Hashable, Comparable, CustomStringConvertible, Sendable {
    let bytes: [UInt8]

    init(bytes: [UInt8]) {
        precondition(bytes.count == 20, "an object id is 20 bytes")
        self.bytes = bytes
    }

    init?(hex: String) {
        guard hex.count == 40 else { return nil }
        var result: [UInt8] = []
        result.reserveCapacity(20)
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<next], radix: 16) else { return nil }
            result.append(byte)
            index = next
        }
        self.bytes = result
    }

    var hex: String {
        bytes.map { String(format: "%02x", $0) }.joined()
    }

    var description: String { hex }

    static func hash(_ data: Data) -> GitOID {
        GitOID(bytes: Array(Insecure.SHA1.hash(data: data)))
    }

    static func < (lhs: GitOID, rhs: GitOID) -> Bool {
        lhs.bytes.lexicographicallyPrecedes(rhs.bytes)
    }
}
