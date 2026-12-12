import Foundation

struct AttendanceSummary {
    var officeDays: Int
    var eligibleWorkingDays: Int
    var attendancePct: Double
}

struct OfficeDayPlan {
    var targetPct: Double
    var totalEligibleWorkingDays: Int
    var requiredOfficeDays: Int
    var officeDaysSoFar: Int
    var remainingOfficeDaysNeeded: Int
    var recommendedDates: [Date]
}

enum FlexLogic {
    // MARK: - Workday Fiscal Quarters (Q1=Feb-Apr, Q2=May-Jul, Q3=Aug-Oct, Q4=Nov-Jan)
    
    static func fiscalQuarter(for date: Date, calendar: Calendar = .current) -> (name: String, start: Date, end: Date) {
        let month = calendar.component(.month, from: date)
        let year = calendar.component(.year, from: date)
        
        // Workday fiscal year starts Feb 1
        // Q1: Feb-Apr, Q2: May-Jul, Q3: Aug-Oct, Q4: Nov-Jan
        let (qName, startMonth, startYear, endMonth, endYear): (String, Int, Int, Int, Int)
        
        switch month {
        case 2, 3, 4:  // Q1: Feb-Apr
            qName = "Q1"
            startMonth = 2; startYear = year
            endMonth = 4; endYear = year
        case 5, 6, 7:  // Q2: May-Jul
            qName = "Q2"
            startMonth = 5; startYear = year
            endMonth = 7; endYear = year
        case 8, 9, 10: // Q3: Aug-Oct
            qName = "Q3"
            startMonth = 8; startYear = year
            endMonth = 10; endYear = year
        case 11, 12:   // Q4: Nov-Dec (part 1)
            qName = "Q4"
            startMonth = 11; startYear = year
            endMonth = 1; endYear = year + 1
        default:       // 1 (Jan) - Q4: Nov(prev year)-Jan
            qName = "Q4"
            startMonth = 11; startYear = year - 1
            endMonth = 1; endYear = year
        }
        
        let start = calendar.date(from: DateComponents(year: startYear, month: startMonth, day: 1))!
        // End of endMonth
        let endMonthStart = calendar.date(from: DateComponents(year: endYear, month: endMonth, day: 1))!
        let end = calendar.date(byAdding: DateComponents(month: 1, day: -1), to: endMonthStart)!
        
        return (qName, start, end)
    }
    
    static func fiscalQuarterLabel(for date: Date, calendar: Calendar = .current) -> String {
        let q = fiscalQuarter(for: date, calendar: calendar)
        let fy = calendar.component(.year, from: q.end) // FY is the year the quarter ends
        return "\(q.name) FY\(fy)"
    }

    static func isWeekday(_ date: Date, calendar: Calendar = .current) -> Bool {
        let wd = calendar.component(.weekday, from: date) // 1..7 (Sun..Sat)
        return wd >= 2 && wd <= 6
    }

    static func listDays(from start: Date, to end: Date, calendar: Calendar = .current) -> [Date] {
        var out: [Date] = []
        var d = calendar.startOfDay(for: start)
        let e = calendar.startOfDay(for: end)
        while d <= e {
            out.append(d)
            guard let next = calendar.date(byAdding: .day, value: 1, to: d) else { break }
            d = next
        }
        return out
    }

    static func eligibleWorkingDays(
        log: DayLog,
        startDate: Date,
        endDate: Date,
        calendar: Calendar = .current
    ) -> [Date] {
        let days = listDays(from: startDate, to: endDate, calendar: calendar)
        return days.filter { day in
            guard isWeekday(day, calendar: calendar) else { return false }
            let key = calendar.dayKey(for: day)
            switch log.entries[key] {
            case .pto, .sick, .exempt, .publicHoliday:
                return false
            default:
                return true
            }
        }
    }

    /// Calculate attendance for the FULL period (not just elapsed days).
    /// officeDays = days marked .inOffice within the period
    /// eligibleWorkingDays = all weekdays in the period minus PTO/Sick/Exempt/Holiday
    static func attendance(
        log: DayLog,
        startDate: Date,
        endDate: Date,
        calendar: Calendar = .current
    ) -> AttendanceSummary {
        let eligible = eligibleWorkingDays(log: log, startDate: startDate, endDate: endDate, calendar: calendar)
        return summary(for: eligible, log: log, calendar: calendar)
    }

    private static func summary(for eligible: [Date], log: DayLog, calendar: Calendar) -> AttendanceSummary {
        let eligibleCount = eligible.count

        let officeCount = eligible
            .map { calendar.dayKey(for: $0) }
            .filter { log.entries[$0] == .inOffice }
            .count

        let pct: Double
        if eligibleCount == 0 {
            pct = 0
        } else {
            pct = (Double(officeCount) * 100.0) / Double(eligibleCount)
        }

        return AttendanceSummary(officeDays: officeCount, eligibleWorkingDays: eligibleCount, attendancePct: pct)
    }

    /// Preferred weekdays use Swift's weekday integers: Sun=1 ... Sat=7.
    /// Default is Tue/Wed/Thu then Mon/Fri: [3,4,5,2,6]
    static func officeDayPlan(
        log: DayLog,
        startDate: Date,
        endDate: Date,
        fromDate: Date,
        targetPct: Double,
        preferredWeekdays: [Int] = [3, 4, 5, 2, 6],
        calendar: Calendar = .current
    ) -> OfficeDayPlan {
        let eligible = eligibleWorkingDays(log: log, startDate: startDate, endDate: endDate, calendar: calendar)
        let attendance = summary(for: eligible, log: log, calendar: calendar)
        let totalEligible = attendance.eligibleWorkingDays
        let requiredOfficeDays = Int(ceil((targetPct / 100.0) * Double(totalEligible)))
        let officeSoFar = attendance.officeDays
        let remaining = max(0, requiredOfficeDays - officeSoFar)

        // Each eligible day occurs once. Rank preferences within each Monday-based week.
        var cal = calendar
        cal.firstWeekday = 2
        let from = cal.startOfDay(for: fromDate)
        let candidates = eligible.compactMap { day -> (day: Date, rank: Int)? in
            guard day >= from, log.entries[cal.dayKey(for: day)] != .inOffice,
                  let rank = preferredWeekdays.firstIndex(of: cal.component(.weekday, from: day))
            else { return nil }
            return (day, rank)
        }
        let recommended = candidates.sorted { lhs, rhs in
            if cal.isDate(lhs.day, equalTo: rhs.day, toGranularity: .weekOfYear) {
                return lhs.rank < rhs.rank
            }
            return lhs.day < rhs.day
        }.prefix(remaining).map { $0.day }

        return OfficeDayPlan(
            targetPct: targetPct,
            totalEligibleWorkingDays: totalEligible,
            requiredOfficeDays: requiredOfficeDays,
            officeDaysSoFar: officeSoFar,
            remainingOfficeDaysNeeded: remaining,
            recommendedDates: recommended
        )
    }
}

