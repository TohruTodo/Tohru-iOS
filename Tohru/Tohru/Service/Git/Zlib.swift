//
//  Zlib.swift
//  Tohru
//
//  zlib framing around Apple's Compression framework. `COMPRESSION_ZLIB`
//  produces raw DEFLATE, while Git stores loose objects in the RFC 1950 zlib
//  format, so the two-byte header and the Adler-32 trailer are added here.
//

import Foundation
import Compression

enum ZlibError: Error {
    case malformed
    case inflateFailed
}

enum Zlib {
    static func deflate(_ data: Data) -> Data {
        if data.isEmpty {
            // zlib-compressed empty deflate block.
            return Data([0x78, 0x01, 0x03, 0x00, 0x00, 0x00, 0x00, 0x01])
        }

        var capacity = max(data.count + 64, 256)
        var compressed = Data()

        while capacity <= 1 << 26 {
            var buffer = [UInt8](repeating: 0, count: capacity)
            let written: Int = data.withUnsafeBytes { source in
                buffer.withUnsafeMutableBufferPointer { destination in
                    guard let src = source.bindMemory(to: UInt8.self).baseAddress,
                          let dst = destination.baseAddress
                    else { return 0 }
                    return compression_encode_buffer(
                        dst, destination.count, src, data.count, nil, COMPRESSION_ZLIB
                    )
                }
            }
            if written > 0 {
                compressed = Data(buffer.prefix(written))
                break
            }
            capacity *= 2
        }

        guard !compressed.isEmpty else { return Data() }

        var framed = Data([0x78, 0x01])
        framed.append(compressed)
        var checksum = adler32(Array(data)).bigEndian
        withUnsafeBytes(of: &checksum) { framed.append(contentsOf: $0) }
        return framed
    }

    static func inflate(_ data: Data) throws -> Data {
        guard data.count > 2 else {
            if data.isEmpty { return Data() }
            throw ZlibError.malformed
        }

        // Strip the zlib header; the Adler-32 trailer is not needed to decode.
        let raw = data.subdata(in: 2..<data.count)
        var capacity = max(raw.count * 8, 1024)

        while capacity <= 1 << 27 {
            var buffer = [UInt8](repeating: 0, count: capacity)
            let written: Int = raw.withUnsafeBytes { source in
                buffer.withUnsafeMutableBufferPointer { destination in
                    guard let src = source.bindMemory(to: UInt8.self).baseAddress,
                          let dst = destination.baseAddress
                    else { return 0 }
                    return compression_decode_buffer(
                        dst, destination.count, src, raw.count, nil, COMPRESSION_ZLIB
                    )
                }
            }
            if written > 0, written < capacity {
                return Data(buffer.prefix(written))
            }
            if written == 0, capacity > 1 << 20 {
                // A zero-length payload is legal; distinguish it from failure
                // by checking the empty deflate block.
                if raw == Data([0x03, 0x00]) { return Data() }
            }
            capacity *= 2
        }

        if raw == Data([0x03, 0x00]) { return Data() }
        throw ZlibError.inflateFailed
    }

    static func adler32(_ bytes: [UInt8]) -> UInt32 {
        var a: UInt32 = 1
        var b: UInt32 = 0
        let modulus: UInt32 = 65_521

        for byte in bytes {
            a = (a + UInt32(byte)) % modulus
            b = (b + a) % modulus
        }
        return (b << 16) | a
    }
}
