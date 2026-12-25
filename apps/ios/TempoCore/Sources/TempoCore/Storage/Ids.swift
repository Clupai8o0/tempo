import CryptoKit
import Foundation
import Synchronization

/// Row ids: lowercase UUID text made on the phone (docs/22).
enum Ids {
    /// UUIDv7: milliseconds, then a 12-bit counter, then random bits.
    static func v7(milliseconds: Int64, counter: UInt16, random: [UInt8]) -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        for i in 0..<6 {
            bytes[i] = UInt8(truncatingIfNeeded: milliseconds >> (8 * (5 - i)))
        }
        bytes[6] = 0x70 | UInt8((counter >> 8) & 0x0F)
        bytes[7] = UInt8(truncatingIfNeeded: counter)
        for (i, byte) in random.prefix(8).enumerated() {
            bytes[8 + i] = byte
        }
        bytes[8] = 0x80 | (bytes[8] & 0x3F)
        return text(bytes)
    }

    /// UUIDv5, so importing the same thing twice gives the same id.
    static func v5(namespace: UUID, name: String) -> String {
        var data = withUnsafeBytes(of: namespace.uuid) { Data($0) }
        data.append(contentsOf: name.utf8)
        var bytes = Array(Insecure.SHA1.hash(data: data).prefix(16))
        bytes[6] = 0x50 | (bytes[6] & 0x0F)
        bytes[8] = 0x80 | (bytes[8] & 0x3F)
        return text(bytes)
    }

    private static func text(_ bytes: [UInt8]) -> String {
        let digits = Array("0123456789abcdef")
        var out = ""
        for (i, byte) in bytes.enumerated() {
            if [4, 6, 8, 10].contains(i) {
                out.append("-")
            }
            out.append(digits[Int(byte >> 4)])
            out.append(digits[Int(byte & 0x0F)])
        }
        return out
    }
}

/// Hands out UUIDv7 ids that stay in order even within one millisecond.
final class IdSource: Sendable {
    private let state = Mutex<(milliseconds: Int64, counter: UInt16)>((-1, 0))

    func next(at instant: Date) -> String {
        let now = instant.epochMilliseconds
        let (milliseconds, counter) = state.withLock { last -> (Int64, UInt16) in
            // A clock that steps back keeps counting from the newest id, so order holds.
            if now > last.milliseconds {
                last = (now, 0)
            } else if last.counter < 0x0FFF {
                last.counter += 1
            } else {
                // The counter is full, so borrow the next millisecond.
                last = (last.milliseconds + 1, 0)
            }
            return (last.milliseconds, last.counter)
        }
        let random = (0..<8).map { _ in UInt8.random(in: .min ... .max) }
        return Ids.v7(milliseconds: milliseconds, counter: counter, random: random)
    }
}

extension Date {
    /// UTC milliseconds, the form every time takes in the database.
    var epochMilliseconds: Int64 {
        Int64((timeIntervalSince1970 * 1000).rounded(.down))
    }
}
