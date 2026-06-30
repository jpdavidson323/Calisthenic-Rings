import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        NavigationStack {
            ZStack {
                AppPalette.bgPrimary.ignoresSafeArea()

                Group {
                    if store.history.isEmpty {
                        emptyState
                    } else {
                        historyList
                    }
                }
            }
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.large)
            .toolbarColorScheme(.light, for: .navigationBar)
            .toolbarBackground(AppPalette.bgPrimary, for: .navigationBar)
        }
    }

    // MARK: - History List

    private var historyList: some View {
        List {
            ForEach(store.groupedHistory, id: \.key) { group in
                Section {
                    ForEach(group.entries) { entry in
                        HistoryRowView(entry: entry)
                            .listRowBackground(AppPalette.bgSecondary)
                            .listRowSeparatorTint(AppPalette.divider)
                    }
                } header: {
                    Text(group.key)
                        .foregroundColor(AppPalette.textSecondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(AppPalette.bgPrimary)
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 48))
                .foregroundColor(AppPalette.textSecondary)
            Text("No workouts yet")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(AppPalette.textPrimary)
            Text("Complete a workout to see it here.")
                .font(.system(size: 14))
                .foregroundColor(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - History Row

struct HistoryRowView: View {
    let entry: CompletedWorkout

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(entry.color)
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.templateTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(AppPalette.textPrimary)
                Text("\(entry.dateText) · \(entry.durationText)")
                    .font(.system(size: 12))
                    .foregroundColor(AppPalette.textSecondary)
            }

            Spacer()

            Text("\(entry.exerciseCount) exercises")
                .font(.system(size: 12))
                .foregroundColor(AppPalette.textSecondary)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    HistoryView()
        .environmentObject(AppStore())
}
