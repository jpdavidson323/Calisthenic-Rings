import Foundation
import SwiftUI

// MARK: - Exercise

struct Exercise: Identifiable, Codable {
    let id: UUID
    let code: String         // "A1", "B1", etc.
    let name: String
    let sets: String         // "3–5", "3", nil → time-based
    let reps: String         // "5–8", "6–8 L&R", "20 min acc", "30–45s"
    let modifier: String?    // "Bulgarian", "Chest to wall", etc.
    let isDropSet: Bool
    let isBilateral: Bool    // L&R
    let isTimeBased: Bool    // acc / seconds

    init(
        id: UUID = UUID(),
        code: String,
        name: String,
        sets: String,
        reps: String,
        modifier: String? = nil,
        isDropSet: Bool = false,
        isBilateral: Bool = false,
        isTimeBased: Bool = false
    ) {
        self.id = id
        self.code = code
        self.name = name
        self.sets = sets
        self.reps = reps
        self.modifier = modifier
        self.isDropSet = isDropSet
        self.isBilateral = isBilateral
        self.isTimeBased = isTimeBased
    }

    var repDisplay: String {
        var parts: [String] = [reps]
        if let mod = modifier { parts.append(mod) }
        if isDropSet { parts.append("(drop set)") }
        return parts.joined(separator: " · ")
    }

    /// Upper bound of the sets range, used to render the set-count indicators.
    /// "3-4" / "3–5" → 4 or 5, "3" → 3, "" → 0 (time-based exercises).
    var maxSetsCount: Int {
        let digits = sets.split { !$0.isNumber }.compactMap { Int($0) }
        return digits.max() ?? 0
    }

    /// Upper bound of the reps range, shown inside each set circle.
    /// "5–8" → "8", "6–10 L&R" → "10", "acc" → "–".
    var repTargetDisplay: String {
        let digits = reps.split { !$0.isNumber }.compactMap { Int($0) }
        if let max = digits.max() { return "\(max)" }
        return "–"
    }

    /// Text for the reps pill beside the SETS label, e.g. "6–8 REPS".
    var repsPillText: String {
        isTimeBased ? reps.uppercased() : "\(reps) REPS"
    }
}

// MARK: - Workout Template

struct WorkoutTemplate: Identifiable, Codable {
    let id: UUID
    let code: String          // "PS1", "PL1", etc.
    let title: String         // "Push 1"
    let colorHex: String
    var exercises: [Exercise]
    var lastCompletedDate: Date?

    init(
        id: UUID = UUID(),
        code: String,
        title: String,
        colorHex: String,
        exercises: [Exercise],
        lastCompletedDate: Date? = nil
    ) {
        self.id = id
        self.code = code
        self.title = title
        self.colorHex = colorHex
        self.exercises = exercises
        self.lastCompletedDate = lastCompletedDate
    }

    var lastDoneText: String {
        guard let date = lastCompletedDate else { return "Never" }
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }

    var color: Color {
        Color(hex: colorHex)
    }
}

// MARK: - Completed Workout

struct CompletedWorkout: Identifiable, Codable {
    let id: UUID
    let templateCode: String
    let templateTitle: String
    let colorHex: String
    let date: Date
    let durationSeconds: Int
    let exerciseCount: Int

    init(
        id: UUID = UUID(),
        templateCode: String,
        templateTitle: String,
        colorHex: String,
        date: Date = Date(),
        durationSeconds: Int,
        exerciseCount: Int
    ) {
        self.id = id
        self.templateCode = templateCode
        self.templateTitle = templateTitle
        self.colorHex = colorHex
        self.date = date
        self.durationSeconds = durationSeconds
        self.exerciseCount = exerciseCount
    }

    var color: Color { Color(hex: colorHex) }

    var durationText: String {
        let m = durationSeconds / 60
        let s = durationSeconds % 60
        return s == 0 ? "\(m) min" : "\(m) min \(s) sec"
    }

    var dateText: String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInYesterday(date) { return "Yesterday" }
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f.string(from: date)
    }

    var weekKey: String {
        let cal = Calendar.current
        if cal.isDate(date, equalTo: Date(), toGranularity: .weekOfYear) { return "This week" }
        let oneWeekAgo = cal.date(byAdding: .weekOfYear, value: -1, to: Date())!
        if cal.isDate(date, equalTo: oneWeekAgo, toGranularity: .weekOfYear) { return "Last week" }
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        let start = cal.date(from: cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date))!
        return "Week of \(f.string(from: start))"
    }
}

// MARK: - Color extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255
        let g = Double((int >> 8) & 0xFF) / 255
        let b = Double(int & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - App palette (light theme)

enum AppPalette {
    static let bgPrimary       = Color(hex: "F5F1E8") // off-white, warm cream
    static let bgSecondary     = Color(hex: "EAE4D5") // slightly darker surface
    static let textPrimary     = Color(hex: "1A1A1A")
    static let textSecondary   = Color(hex: "5A5A5A")
    static let accent          = Color(hex: "2E5D3D") // dark forest green
    static let accentDeep      = Color(hex: "1F4D2E")
    static let divider         = Color.black.opacity(0.08)
}
