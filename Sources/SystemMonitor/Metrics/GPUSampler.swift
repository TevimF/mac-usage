import Foundation
import IOKit

/// Read the busiest reporting accelerator. Missing counters are not zero load.
final class GPUSampler {
    static let shared = GPUSampler()
    private let devices: [io_service_t]
    let supported: Bool

    private init() {
        var found: [io_service_t] = []
        var iterator: io_iterator_t = 0
        if IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS {
            defer { IOObjectRelease(iterator) }
            while true {
                let service = IOIteratorNext(iterator)
                guard service != 0 else { break }
                found.append(service)
            }
        }
        devices = found
        supported = found.contains { Self.load($0) != nil }
    }

    deinit { devices.forEach { IOObjectRelease($0) } }

    private static func load(_ service: io_service_t) -> Double? {
        guard let stats = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, nil, 0)?
            .takeRetainedValue() as? [String: Any],
              let value = (stats["Device Utilization %"] as? NSNumber)?.doubleValue,
              (0...100).contains(value) else { return nil }
        return value
    }

    func sample() -> Double? { devices.compactMap(Self.load).max() }
}
