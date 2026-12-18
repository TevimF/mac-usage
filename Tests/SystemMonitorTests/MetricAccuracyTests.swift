import XCTest
@testable import SystemMonitor

final class MetricAccuracyTests: XCTestCase {
    func testTunnelNotCountedTwiceAndResetsAreIndependent() {
        let sampler = NetworkSampler()
        let one = NetworkSampler.Counters(received: 1_000_000, sent: 2_000_000)
        let two = NetworkSampler.Counters(received: 3_000_000, sent: 0)
        _ = sampler.update(["en0": one, "utun4": one], at: 0)
        let rates = sampler.update(["en0": two, "utun4": two, "en1": one], at: 2)
        XCTAssertEqual(rates.downRate, 1)
        XCTAssertEqual(rates.upRate, 0)
    }

    func testUnevenHistoryAndRounding() {
        var sample = MetricSample()
        sample.cpuHistory = [5, 10, 15]
        sample.cpuTimes = [100, 105, 106]
        XCTAssertEqual(sample.historySeconds, 6)
        XCTAssertEqual(sample.historyPositions, [0, 5.0 / 6, 1])
        sample.cpuPercent = 18.47
        sample.cpuUserPercent = 8.9
        sample.cpuSystemPercent = 9.57
        XCTAssertEqual(sample.displayedSystemPercent, 9)
    }

    func testMissingGPUAndSmallSwap() {
        var sample = MetricSample()
        XCTAssertEqual(sample.gpuText, "—")
        sample.gpuPercent = 0
        XCTAssertEqual(sample.gpuText, "0%")
        sample.swapTotalGB = 2
        sample.swapUsedGB = 0.015
        XCTAssertEqual(sample.swapText, "15 MB")
    }
}
