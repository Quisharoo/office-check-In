import XCTest
@testable import OfficeCheckIn

final class AttendanceTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Dublin")!
        return calendar
    }()

    private func date(_ key: String) throws -> Date {
        try XCTUnwrap(calendar.date(fromDayKey: key))
    }

    func testJanuaryBelongsToQuarterStartingInNovember() throws {
        let q = FlexLogic.fiscalQuarter(for: try date("2026-01-15"), calendar: calendar)
        XCTAssertEqual(q.name, "Q4")
        XCTAssertEqual(calendar.dayKey(for: q.start), "2025-11-01")
        XCTAssertEqual(calendar.dayKey(for: q.end), "2026-01-31")
    }

    func testSummaryAndPlanAgreeAcrossClockChange() throws {
        let start = try date("2026-03-26")
        let end = try date("2026-04-03")
        var log = DayLog()
        log.entries = [
            "2026-03-26": .inOffice, "2026-03-27": .pto, "2026-03-28": .inOffice,
            "2026-03-30": .sick, "2026-03-31": .exempt, "2026-04-03": .publicHoliday
        ]
        let summary = FlexLogic.attendance(log: log, startDate: start, endDate: end, calendar: calendar)
        let plan = FlexLogic.officeDayPlan(log: log, startDate: start, endDate: end,
            fromDate: start, targetPct: 50, calendar: calendar)
        XCTAssertEqual(summary.officeDays, 1)
        XCTAssertEqual(summary.eligibleWorkingDays, 3)
        XCTAssertEqual(summary.attendancePct, 100.0 / 3, accuracy: 0.001)
        XCTAssertEqual(plan.totalEligibleWorkingDays, summary.eligibleWorkingDays)
        XCTAssertEqual(plan.officeDaysSoFar, summary.officeDays)
        XCTAssertEqual(plan.requiredOfficeDays, 2)
        XCTAssertEqual(plan.recommendedDates.map(calendar.dayKey), ["2026-04-01"])
    }

    func testWeekOrderTakesPrecedenceOverPreferredDay() throws {
        let start = try date("2026-02-05")
        let plan = FlexLogic.officeDayPlan(log: DayLog(), startDate: start,
            endDate: try date("2026-02-11"), fromDate: start,
            targetPct: 60, calendar: calendar)
        XCTAssertEqual(plan.recommendedDates.map(calendar.dayKey), ["2026-02-05", "2026-02-06", "2026-02-10"])
    }

    func testRepeatedPreferenceCannotFillTwoSlotsWithOneVisit() throws {
        let start = try date("2026-02-02")
        let plan = FlexLogic.officeDayPlan(log: DayLog(), startDate: start,
            endDate: try date("2026-02-06"), fromDate: try date("2026-02-04"),
            targetPct: 100, preferredWeekdays: [4, 4, 3, 5], calendar: calendar)
        XCTAssertEqual(plan.remainingOfficeDaysNeeded, 5)
        XCTAssertEqual(plan.recommendedDates.map(calendar.dayKey), ["2026-02-04", "2026-02-05"])
    }

    func testOldSingleOfficeConfigDecodesWithDefaults() throws {
        let json = #"{"officeName":"HQ","officeLatitude":53.34,"officeLongitude":-6.26}"#
        let config = try JSONDecoder().decode(OfficeConfig.self, from: Data(json.utf8))
        XCTAssertEqual(config.targetPct, OfficeConfig.defaultTargetPct)
        XCTAssertEqual(config.preferredWeekdays, OfficeConfig.defaultPreferredWeekdays)
        XCTAssertEqual(config.offices.map(\.name), ["HQ"])
        XCTAssertEqual(config.offices.first?.radiusMeters, 250)
    }

    func testOneOffCheckUsesTheSameClampedRadiusAsMonitoring() {
        let tiny = OfficeLocation(name: "Tiny", latitude: 0, longitude: 0, radiusMeters: 10)
        XCTAssertEqual(tiny.effectiveRadiusMeters, 50)
        XCTAssertTrue(tiny.contains(distanceMeters: 40))

        let huge = OfficeLocation(name: "Huge", latitude: 0, longitude: 0, radiusMeters: 20_000)
        XCTAssertEqual(huge.effectiveRadiusMeters, 5000)
        XCTAssertFalse(huge.contains(distanceMeters: 6000))

        let normal = OfficeLocation(name: "HQ", latitude: 0, longitude: 0)
        XCTAssertTrue(normal.contains(distanceMeters: 250))
        XCTAssertFalse(normal.contains(distanceMeters: 251))
    }

    func testOnlyInOfficeDaysCountTowardsAttendance() {
        XCTAssertEqual(DayType.allCases.filter { !$0.isExcludedFromAttendance }, [.inOffice])
    }
}
