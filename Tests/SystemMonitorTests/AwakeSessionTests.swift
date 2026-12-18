import XCTest
@testable import SystemMonitor

final class AwakeSessionTests: XCTestCase {
    let start = Date(timeIntervalSince1970: 0)

    func testEveryTimedSessionDrainsProportionally() {
        for duration in KeepAwakeDuration.allCases where duration != .indefinite {
            let session = AwakeSession(start: start, duration: duration)
            for elapsed in [0.0, 0.25, 0.5, 0.75, 1] {
                let now = start.addingTimeInterval(duration.rawValue * elapsed)
                XCTAssertEqual(session.fraction(at: now), 1 - elapsed)
            }
            XCTAssertEqual(session.fraction(at: start.addingTimeInterval(-10)), 1)
            XCTAssertEqual(session.fraction(at: start.addingTimeInterval(15000)), 0)
        }
    }

    func testLastSecondStillShowsCoffeeInMenuBar() {
        let scale = StatusItemContentRenderer.contentHeight / CoffeeCupIcon.designSize
        let lastSecond = 1 / KeepAwakeDuration.fourHours.rawValue
        XCTAssertEqual(CoffeeCupIcon.liquidHeight(fraction: lastSecond, scale: scale), 2)
        XCTAssertEqual(CoffeeCupIcon.liquidHeight(fraction: 0, scale: scale), 0)
        XCTAssertEqual(CoffeeCupIcon.liquidHeight(fraction: 0.5, scale: scale), 3.4 * scale)
    }

    func testMenuBarOnlyChangesSixTimesBeforeExpiry() {
        for duration in KeepAwakeDuration.allCases where duration != .indefinite {
            let session = AwakeSession(start: start, duration: duration)
            var previous = CupState(session, at: start)
            var changes = 0
            for seconds in stride(from: 5, to: Int(duration.rawValue), by: 5) {
                let state = CupState(session, at: start.addingTimeInterval(Double(seconds)))
                if state != previous { changes += 1 }
                previous = state
            }
            XCTAssertEqual(changes, 6)
            XCTAssertEqual(previous.fraction, 0.4)
        }
    }

    func testExtensionOnlyMovesTheDeadline() throws {
        let original = AwakeSession(start: start, duration: .twoHours)
        let longer = original.extended().extended()
        XCTAssertEqual(longer.start, original.start)
        XCTAssertEqual(try XCTUnwrap(longer.end).timeIntervalSince(start), 9000)
        XCTAssertEqual(original.remaining(at: start), 7200)
        XCTAssertEqual(longer.fraction(at: start.addingTimeInterval(4500)), 0.5)
        XCTAssertNil(AwakeSession(start: start, duration: .indefinite).extended().end)
    }

    func testClockTimeRollsOverAtMidnight() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = start.addingTimeInterval(12 * 3600 + 30)
        let future = start.addingTimeInterval(13 * 3600)
        XCTAssertEqual(AwakeSession.deadline(time: future, after: now, calendar: calendar), future)
        XCTAssertEqual(AwakeSession.deadline(time: start, after: now, calendar: calendar), start.addingTimeInterval(86400))
        XCTAssertEqual(AwakeSession.deadline(time: now, after: now, calendar: calendar), start.addingTimeInterval(36 * 3600))
    }

    func testBatteryStopsOnlyWhenDischarging() {
        XCTAssertFalse(BatteryStop.twenty.blocks(percent: 10, onBattery: false))
        XCTAssertFalse(BatteryStop.twenty.blocks(percent: nil, onBattery: true))
        XCTAssertFalse(BatteryStop.twenty.blocks(percent: 21, onBattery: true))
        XCTAssertTrue(BatteryStop.twenty.blocks(percent: 20, onBattery: true))
        XCTAssertTrue(BatteryStop.unplugged.blocks(percent: 100, onBattery: true))
        XCTAssertFalse(BatteryStop.off.blocks(percent: 1, onBattery: true))
    }

    func testIndefiniteStaysFull() {
        let session = AwakeSession(start: start, duration: .indefinite)
        XCTAssertNil(session.end)
        XCTAssertNil(session.remaining(at: start))
        XCTAssertEqual(session.fraction(at: start.addingTimeInterval(86400)), 1)
    }
}
