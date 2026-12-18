import Foundation
import Darwin

/// Count traffic on physical interfaces, not a second time on a VPN tunnel.
final class NetworkSampler {
    struct Result {
        let downRate: Double
        let upRate: Double
    }

    struct Counters {
        let received: UInt64
        let sent: UInt64
    }

    private var previous: [String: Counters] = [:]
    private var lastTime: TimeInterval?

    func sample() -> Result {
        guard let counters = Self.read() else { return Result(downRate: 0, upRate: 0) }
        return update(counters, at: ProcessInfo.processInfo.systemUptime)
    }

    func update(_ counters: [String: Counters], at now: TimeInterval) -> Result {
        defer {
            lastTime = now
            previous = counters
        }
        guard let lastTime, now > lastTime else { return Result(downRate: 0, upRate: 0) }
        var down = 0.0, up = 0.0
        for (name, current) in counters where name.hasPrefix("en") || name.hasPrefix("pdp_ip") {
            guard let old = previous[name] else { continue }
            if current.received >= old.received { down += Double(current.received - old.received) }
            if current.sent >= old.sent { up += Double(current.sent - old.sent) }
        }
        let divisor = (now - lastTime) * 1e6
        return Result(downRate: down / divisor, upRate: up / divisor)
    }

    private static func read() -> [String: Counters]? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var size = 0
        guard sysctl(&mib, 6, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var data = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 6, &data, &size, nil, 0) == 0 else { return nil }
        var result: [String: Counters] = [:]
        data.withUnsafeBytes { bytes in
            var offset = 0
            while offset + 4 <= size {
                let length = Int(bytes.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
                guard length >= 4, length <= size - offset else { break }
                defer { offset += length }
                guard bytes[offset + 3] == RTM_IFINFO2, length >= MemoryLayout<if_msghdr2>.size else { continue }
                let info = bytes.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                guard info.ifm_flags & IFF_UP != 0 else { continue }
                var name = [CChar](repeating: 0, count: Int(IF_NAMESIZE))
                guard if_indextoname(UInt32(info.ifm_index), &name) != nil else { continue }
                result[String(cString: name)] = Counters(received: info.ifm_data.ifi_ibytes, sent: info.ifm_data.ifi_obytes)
            }
        }
        return result
    }
}
