import Foundation
import Darwin

/// Aggregate app bundles before ranking. The baseline includes process
/// start time so that a reused PID never inherits another app's CPU time.
final class ProcessSampler {
    struct Result {
        var byCPU: [ProcessUsage]
        var byMemory: [ProcessUsage]

        static let empty = Result(byCPU: [], byMemory: [])
    }

    private struct Baseline {
        let start: UInt64
        let ticks: UInt64
        let name: String
        let key: String
    }

    private var previous: [Int32: Baseline] = [:]
    private var lastTime: TimeInterval?
    private let cores = max(1, ProcessInfo.processInfo.activeProcessorCount)
    private let secondsPerTick: Double = {
        var info = mach_timebase_info()
        mach_timebase_info(&info)
        return Double(info.numer) / Double(info.denom) / 1e9
    }()

    static func percent(seconds: Double, elapsed: Double, cores: Int) -> Double {
        guard elapsed > 0, cores > 0 else { return 0 }
        return min(100, max(0, seconds / elapsed / Double(cores) * 100))
    }

    static func identity(path: String, fallback: String) -> (key: String, name: String) {
        if let range = path.range(of: ".app/Contents/") {
            let root = String(path[..<range.lowerBound])
            return (root + ".app", (root as NSString).lastPathComponent)
        }
        return (path.isEmpty ? fallback : path, fallback)
    }

    func seed() {
        _ = sample(limit: 0)
    }

    func sample(limit: Int) -> Result {
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = now - (lastTime ?? now)
        lastTime = now
        var current: [Int32: Baseline] = [:]
        var groups: [String: ProcessUsage] = [:]
        let ownPID = ProcessInfo.processInfo.processIdentifier
        for pid in Self.listPIDs() where pid != ownPID {
            var info = rusage_info_v2()
            let rc = withUnsafeMutablePointer(to: &info) { ptr in
                ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V2, $0)
                }
            }
            guard rc == 0 else { continue }
            let ticks = info.ri_user_time + info.ri_system_time
            let start = info.ri_proc_start_abstime
            let prior = previous[pid]
            let item: Baseline
            var seconds = 0.0
            if let prior, prior.start == start, ticks >= prior.ticks {
                seconds = Double(ticks - prior.ticks) * secondsPerTick
                item = Baseline(start: start, ticks: ticks, name: prior.name, key: prior.key)
            } else {
                var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
                let size = proc_pidpath(pid, &path, UInt32(path.count))
                let app = Self.identity(path: size > 0 ? String(cString: path) : "", fallback: Self.processName(pid: pid))
                item = Baseline(start: start, ticks: ticks, name: app.name, key: app.key)
            }
            current[pid] = item
            guard limit > 0 else { continue }
            let group = groups[item.key]
            let cpu = Self.percent(seconds: seconds, elapsed: elapsed, cores: cores)
            groups[item.key] = ProcessUsage(
                id: min(pid, group?.id ?? pid), name: item.name,
                cpuPercent: min(100, (group?.cpuPercent ?? 0) + cpu),
                memoryMB: (group?.memoryMB ?? 0) + Double(info.ri_phys_footprint) / 1_048_576
            )
        }
        previous = current
        let cpu = groups.values.filter { $0.cpuPercent > 0 }.sorted { $0.cpuPercent > $1.cpuPercent }
        let memory = groups.values.filter { $0.memoryMB > 1 }.sorted { $0.memoryMB > $1.memoryMB }
        return Result(byCPU: Array(cpu.prefix(limit)), byMemory: Array(memory.prefix(limit)))
    }

    private static func listPIDs() -> [Int32] {
        let bufferSize = proc_listpids(UInt32(PROC_ALL_PIDS), 0, nil, 0)
        guard bufferSize > 0 else { return [] }
        let capacity = Int(bufferSize) / MemoryLayout<Int32>.stride
        var pids = [Int32](repeating: 0, count: capacity)
        let actualSize = proc_listpids(UInt32(PROC_ALL_PIDS), 0, &pids, bufferSize)
        guard actualSize > 0 else { return [] }
        let count = Int(actualSize) / MemoryLayout<Int32>.stride
        return pids.prefix(count).filter { $0 > 0 }
    }

    private static func processName(pid: Int32) -> String {
        var buffer = [CChar](repeating: 0, count: 64)
        let result = proc_name(pid, &buffer, UInt32(buffer.count))
        guard result > 0 else { return "pid \(pid)" }
        return String(cString: buffer)
    }
}
