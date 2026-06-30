import Foundation
import Combine

class AppStore: ObservableObject {

    static let shared = AppStore()

    @Published var templates: [WorkoutTemplate] = []
    @Published var history: [CompletedWorkout] = []

    private let templatesKey = "bbr_templates"
    private let historyKey   = "bbr_history"

    init() {
        loadTemplates()
        loadHistory()
    }

    // MARK: - Templates

    private func loadTemplates() {
        if let data = UserDefaults.standard.data(forKey: templatesKey),
           let saved = try? JSONDecoder().decode([WorkoutTemplate].self, from: data) {
            // Merge saved lastCompletedDate into fresh seed data so exercises always stay up to date
            templates = WorkoutData.templates.map { seed in
                var t = seed
                if let match = saved.first(where: { $0.code == seed.code }) {
                    t.lastCompletedDate = match.lastCompletedDate
                }
                return t
            }
        } else {
            templates = WorkoutData.templates
        }
    }

    private func saveTemplates() {
        if let data = try? JSONEncoder().encode(templates) {
            UserDefaults.standard.set(data, forKey: templatesKey)
        }
    }

    // MARK: - History

    private func loadHistory() {
        if let data = UserDefaults.standard.data(forKey: historyKey),
           let saved = try? JSONDecoder().decode([CompletedWorkout].self, from: data) {
            history = saved.sorted { $0.date > $1.date }
        }
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: historyKey)
        }
    }

    // MARK: - Actions

    func completeWorkout(template: WorkoutTemplate, durationSeconds: Int) {
        let entry = CompletedWorkout(
            templateCode: template.code,
            templateTitle: template.title,
            colorHex: template.colorHex,
            durationSeconds: durationSeconds,
            exerciseCount: template.exercises.count
        )
        history.insert(entry, at: 0)
        saveHistory()

        // Update last completed date on template
        if let idx = templates.firstIndex(where: { $0.id == template.id }) {
            templates[idx].lastCompletedDate = Date()
            saveTemplates()
        }
    }

    // MARK: - Grouped history

    var groupedHistory: [(key: String, entries: [CompletedWorkout])] {
        let order = ["This week", "Last week"]
        var dict: [String: [CompletedWorkout]] = [:]
        for entry in history {
            let key = entry.weekKey
            dict[key, default: []].append(entry)
        }
        var result: [(key: String, entries: [CompletedWorkout])] = []
        for key in order where dict[key] != nil {
            result.append((key: key, entries: dict[key]!))
        }
        for key in dict.keys.sorted() where !order.contains(key) {
            result.append((key: key, entries: dict[key]!))
        }
        return result
    }
}
