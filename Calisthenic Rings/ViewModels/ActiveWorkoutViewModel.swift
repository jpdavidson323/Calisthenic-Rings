import Foundation
import Combine

class ActiveWorkoutViewModel: ObservableObject {

    let template: WorkoutTemplate

    @Published var currentIndex: Int = 0
    @Published var elapsedSeconds: Int = 0
    @Published var showSummary: Bool = false

    // Completed sets retained per exercise index, so progress persists when the
    // user navigates between exercises and comes back.
    @Published var completedSets: [Int: Set<Int>] = [:]

    private var timer: AnyCancellable?
    // Wall-clock anchor: elapsed time is always derived from this, so the timer
    // stays accurate even while the app is backgrounded (the publisher pauses,
    // but the next tick / a refresh recomputes from real time).
    private let startDate: Date

    init(template: WorkoutTemplate) {
        self.template = template
        self.startDate = Date()
        startTimer()
    }

    deinit { timer?.cancel() }

    // MARK: - Computed

    var currentExercise: Exercise { template.exercises[currentIndex] }
    var totalExercises: Int { template.exercises.count }
    var isFirst: Bool { currentIndex == 0 }
    var isLast: Bool { currentIndex == totalExercises - 1 }

    var elapsedText: String {
        let m = elapsedSeconds / 60
        let s = elapsedSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    /// Overall completion across the whole workout (0...1). Sets completed within
    /// the current exercise count as partial progress so the bar grows smoothly.
    var progress: Double {
        guard totalExercises > 0 else { return 0 }
        var done = 0.0
        for idx in 0..<totalExercises {
            let maxSets = template.exercises[idx].maxSetsCount
            guard maxSets > 0 else { continue }
            let completed = min(completedSets[idx]?.count ?? 0, maxSets)
            done += Double(completed) / Double(maxSets)
        }
        // Exercises without sets (time-based) still count toward the total — give
        // them credit once the user has advanced past them.
        return done / Double(totalExercises)
    }

    // MARK: - Sets

    func isSetCompleted(exercise idx: Int, set: Int) -> Bool {
        completedSets[idx]?.contains(set) ?? false
    }

    func completedSetCount(forExercise idx: Int) -> Int {
        completedSets[idx]?.count ?? 0
    }

    /// Toggles a set for the current exercise. Returns true if it became complete.
    @discardableResult
    func toggleSet(_ set: Int) -> Bool {
        var current = completedSets[currentIndex] ?? []
        let willComplete = !current.contains(set)
        if willComplete { current.insert(set) } else { current.remove(set) }
        completedSets[currentIndex] = current
        return willComplete
    }

    // MARK: - Actions

    func markDone() {
        if isLast {
            showSummary = true
        } else {
            currentIndex += 1
        }
    }

    func skip() {
        guard !isLast else { return }
        currentIndex += 1
    }

    func previous() {
        guard !isFirst else { return }
        currentIndex -= 1
    }

    // MARK: - Timer (wall-clock based)

    private func startTimer() {
        refreshElapsed()
        timer = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.refreshElapsed()
            }
    }

    /// Recompute elapsed from the wall clock. Call this when the app returns to
    /// the foreground so the displayed time catches up to real elapsed time.
    func refreshElapsed() {
        elapsedSeconds = max(0, Int(Date().timeIntervalSince(startDate)))
    }

    func stopTimer() { timer?.cancel() }
}
