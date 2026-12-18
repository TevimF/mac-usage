import Foundation
import Darwin

/// APFS volumes share free space. Use the same pool for both sides of the meter.
final class DiskSampler {
    struct Result {
        var usedGB: Double
        var totalGB: Double
    }

    private let volumePath = "/System/Volumes/Data"

    func sample() -> Result {
        var attrList = attrlist()
        attrList.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        attrList.volattr = ATTR_VOL_INFO | UInt32(ATTR_VOL_SIZE) | UInt32(ATTR_VOL_SPACEAVAIL) | UInt32(ATTR_VOL_SPACEUSED)

        // The kernel returns these tightly packed (length: 4 bytes, then
        // three 8-byte off_t values back to back, no alignment padding) —
        // a Swift/C struct with natural off_t alignment would read every
        // field 4 bytes off. Reading fixed offsets from raw bytes sidesteps
        // that mismatch entirely.
        var buffer = [UInt8](repeating: 0, count: Self.bufferSize)
        let result = buffer.withUnsafeMutableBytes { ptr -> Int32 in
            getattrlist(volumePath, &attrList, ptr.baseAddress, ptr.count, 0)
        }
        guard result == 0, let parsed = Self.parse(attributeBuffer: buffer) else {
            return fallback()
        }
        return parsed
    }

    static let bufferSize = 32

    static func parse(attributeBuffer buffer: [UInt8]) -> Result? {
        // 4-byte length, then ATTR_VOL_SIZE, ATTR_VOL_SPACEAVAIL and
        // ATTR_VOL_SPACEUSED as 8-byte off_t values, in the order the
        // attrlist requested them.
        let totalOffset = 4
        let availableOffset = 12
        let usedOffset = 20
        guard buffer.count >= usedOffset + 8 else { return nil }

        let total = buffer.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: totalOffset, as: Int64.self) }
        let available = buffer.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: availableOffset, as: Int64.self) }
        let used = buffer.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: usedOffset, as: Int64.self) }
        guard total > 0, used >= 0, used <= total, available >= 0, available <= total else { return nil }

        return Result(usedGB: Double(total - available) / 1e9, totalGB: Double(total) / 1e9)
    }

    private func fallback() -> Result {
        var stat = statfs()
        guard statfs("/", &stat) == 0 else {
            return Result(usedGB: 0, totalGB: 0)
        }
        let blockSize = Double(stat.f_bsize)
        let total = Double(stat.f_blocks) * blockSize
        let available = Double(stat.f_bavail) * blockSize
        let used = max(0, total - available)
        return Result(usedGB: used / 1e9, totalGB: total / 1e9)
    }
}
