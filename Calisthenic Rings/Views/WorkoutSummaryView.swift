import SwiftUI

struct WorkoutSummaryView: View {
    let template: WorkoutTemplate
    let durationSeconds: Int
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss

    private var durationText: String {
        let m = durationSeconds / 60
        let s = durationSeconds % 60
        return s == 0 ? "\(m) min" : "\(m) min \(s) sec"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {

                    // MARK: Header
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(template.color)
                                .frame(width: 48, height: 48)
                            Image(systemName: "trophy.fill")
                                .font(.system(size: 20))
                                .foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(template.title) done!")
                                .font(.system(size: 20, weight: .bold))
                            Text("\(formattedDate) · \(durationText)")
                                .font(.system(size: 14))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // MARK: Stats
                    HStack(spacing: 10) {
                        StatPill(value: "\(template.exercises.count)", label: "exercises")
                        StatPill(value: durationText, label: "duration")
                        StatPill(value: template.code, label: "program")
                    }

                    // MARK: Exercise list
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Exercises completed")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.secondary)
                            .textCase(.uppercase)
                            .tracking(0.5)
                            .padding(.bottom, 4)

                        ForEach(template.exercises) { exercise in
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(exercise.name)
                                        .font(.system(size: 15, weight: .medium))
                                    if let mod = exercise.modifier {
                                        Text(mod)
                                            .font(.system(size: 12))
                                            .foregroundColor(.secondary)
                                    }
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 1) {
                                    if !exercise.sets.isEmpty {
                                        Text("\(exercise.sets) × \(exercise.reps)")
                                            .font(.system(size: 13))
                                            .foregroundColor(.secondary)
                                    } else {
                                        Text(exercise.reps)
                                            .font(.system(size: 13))
                                            .foregroundColor(.secondary)
                                    }
                                    HStack(spacing: 4) {
                                        if exercise.isBilateral {
                                            Badge(text: "L&R", color: .blue)
                                        }
                                        if exercise.isDropSet {
                                            Badge(text: "drop", color: .orange)
                                        }
                                        if exercise.isTimeBased {
                                            Badge(text: "timed", color: .purple)
                                        }
                                    }
                                }
                            }
                            .padding(.vertical, 8)
                            if exercise.id != template.exercises.last?.id {
                                Divider()
                            }
                        }
                    }
                    .padding()
                    .background(Color(.systemGray6))
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    // MARK: CTA
                    Button {
                        onDone()
                    } label: {
                        Text("Back to Workouts")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(template.color)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding()
            }
            .navigationTitle("Workout Complete")
            .navigationBarTitleDisplayMode(.inline)
            .interactiveDismissDisabled()
        }
    }

    private var formattedDate: String {
        let f = DateFormatter()
        f.dateFormat = "MMM d"
        return f.string(from: Date())
    }
}

struct StatPill: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .bold))
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct Badge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .semibold))
            .foregroundColor(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(color.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

#Preview {
    WorkoutSummaryView(template: WorkoutData.push1, durationSeconds: 1342) {}
}
