import SwiftUI

struct ActiveWorkoutView: View {
    @EnvironmentObject var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var vm: ActiveWorkoutViewModel
    @State private var showExitConfirmation = false

    let onDismiss: () -> Void

    init(template: WorkoutTemplate, onDismiss: @escaping () -> Void) {
        _vm = StateObject(wrappedValue: ActiveWorkoutViewModel(template: template))
        self.onDismiss = onDismiss
    }

    var body: some View {
        ZStack {
            AppPalette.bgPrimary.ignoresSafeArea()

            VStack(spacing: 0) {

                // MARK: Top bar
                HStack {
                    Button {
                        showExitConfirmation = true
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Back")
                                .font(.system(size: 15, weight: .medium))
                        }
                        .foregroundColor(AppPalette.accent)
                    }

                    Spacer()

                    Text(vm.elapsedText)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundColor(AppPalette.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(AppPalette.bgSecondary)
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 4)

                // MARK: Progress bar (grows as sets/exercises complete)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(AppPalette.bgSecondary)
                        Capsule()
                            .fill(AppPalette.accent)
                            .frame(width: max(8, geo.size.width * vm.progress))
                    }
                }
                .frame(height: 8)
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 6)
                .animation(.easeOut(duration: 0.35), value: vm.progress)

                // MARK: Exercise header (workout title left, variation right)
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("WORKOUT")
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(11 * 0.16)
                            .foregroundColor(AppPalette.textSecondary)
                        Text(vm.currentExercise.name)
                            .font(.system(size: 24, weight: .black))
                            .foregroundColor(AppPalette.textPrimary)
                            .textCase(.uppercase)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }

                    Spacer(minLength: 12)

                    if let modifier = vm.currentExercise.modifier {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("VARIATION")
                                .font(.system(size: 11, weight: .semibold))
                                .tracking(11 * 0.16)
                                .foregroundColor(AppPalette.textSecondary)
                            Text(modifier)
                                .font(.system(size: 24, weight: .black))
                                .foregroundColor(AppPalette.textPrimary)
                                .textCase(.uppercase)
                                .multilineTextAlignment(.trailing)
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                // MARK: Exercise image — 1:1, padded with corner radius + shadow
                ZStack(alignment: .bottomTrailing) {
                    Rectangle()
                        .fill(AppPalette.bgSecondary)
                        .overlay(
                            ExerciseImageView(exercise: vm.currentExercise)
                        )

                    // Counter badge
                    Text("\(vm.currentIndex + 1) / \(vm.totalExercises)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(AppPalette.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(AppPalette.bgPrimary.opacity(0.85))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(8)

                    // Template badge
                    Text(vm.template.title)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(AppPalette.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(8)
                }
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .shadow(color: .black.opacity(0.12), radius: 18, x: 0, y: 10)
                .padding(16)

                // MARK: Sets indicator
                setsIndicator
                    .padding(.top, 4)

                Spacer()

                // MARK: Action buttons + next-exercise preview
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        ActionButton(
                            icon: "chevron.left",
                            label: "Previous",
                            style: .secondary,
                            disabled: vm.isFirst
                        ) { vm.previous() }

                        ActionButton(
                            icon: "chevron.right",
                            label: "Skip",
                            style: .secondary,
                            disabled: vm.isLast
                        ) { vm.skip() }

                        ActionButton(
                            icon: "checkmark",
                            label: vm.isLast ? "Finish" : "Done",
                            style: .primary(color: vm.template.color),
                            disabled: false
                        ) { vm.markDone() }
                    }

                    // Always reserve this row so the buttons don't shift on the
                    // last exercise (where there's no "next" to preview).
                    Text(vm.isLast ? " " : "NEXT · \(vm.template.exercises[vm.currentIndex + 1].name.uppercased())")
                        .font(.system(size: 11, weight: .medium))
                        .tracking(11 * 0.08)
                        .foregroundColor(AppPalette.textSecondary)
                        .lineLimit(1)
                        .opacity(vm.isLast ? 0 : 1)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 28)
                .padding(.top, 12)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // Catch the displayed time up to wall-clock time after backgrounding
            if phase == .active { vm.refreshElapsed() }
        }
        .confirmationDialog("End Workout?", isPresented: $showExitConfirmation, titleVisibility: .visible) {
            Button("End Workout", role: .destructive) {
                vm.stopTimer()
                onDismiss()
            }
            Button("Keep Going", role: .cancel) {}
        } message: {
            Text("Your progress won't be saved if you leave now.")
        }
        .sheet(isPresented: $vm.showSummary) {
            WorkoutSummaryView(
                template: vm.template,
                durationSeconds: vm.elapsedSeconds
            ) {
                store.completeWorkout(template: vm.template, durationSeconds: vm.elapsedSeconds)
                vm.stopTimer()
                onDismiss()
            }
        }
    }

    // MARK: - Sets indicator ("SETS" + reps pill, then one tappable circle per set)

    @ViewBuilder
    private var setsIndicator: some View {
        let count = vm.currentExercise.maxSetsCount
        if count > 0 {
            VStack(spacing: 16) {
                HStack {
                    Text("SETS")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(11 * 0.16)
                        .foregroundColor(AppPalette.textSecondary)

                    Spacer()

                    Text(vm.currentExercise.repsPillText)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(AppPalette.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(AppPalette.accent.opacity(0.12))
                        .clipShape(Capsule())
                }

                HStack(spacing: 12) {
                    ForEach(0..<count, id: \.self) { idx in
                        SetCircle(
                            repsText: vm.currentExercise.repTargetDisplay,
                            setNumber: idx + 1,
                            isCompleted: vm.isSetCompleted(exercise: vm.currentIndex, set: idx),
                            onTap: { toggleSet(idx) }
                        )
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
        }
    }

    private func toggleSet(_ idx: Int) {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        // Sets are stored on the view model keyed by exercise, so completion is
        // retained when navigating away and back.
        let willComplete = withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
            vm.toggleSet(idx)
        }

        // Auto-advance to the next exercise when every set has been ticked off
        if willComplete,
           vm.completedSetCount(forExercise: vm.currentIndex) == vm.currentExercise.maxSetsCount {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                vm.markDone()
            }
        }
    }
}

// MARK: - Set Circle (dashed ring w/ rep target; fills + checkmark when tapped)

struct SetCircle: View {
    let repsText: String
    let setNumber: Int
    let isCompleted: Bool
    let onTap: () -> Void

    private let size: CGFloat = 54

    var body: some View {
        VStack(spacing: 8) {
            Button(action: onTap) {
                ZStack {
                    if isCompleted {
                        Circle()
                            .fill(AppPalette.accent)
                            .frame(width: size, height: size)
                        Image(systemName: "checkmark")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundColor(.white)
                            .transition(.scale(scale: 0.2).combined(with: .opacity))
                    } else {
                        Circle()
                            .strokeBorder(
                                AppPalette.accent.opacity(0.7),
                                style: StrokeStyle(lineWidth: 2, dash: [4, 4])
                            )
                            .frame(width: size, height: size)
                        Text(repsText)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(AppPalette.accent)
                    }
                }
                .frame(width: size, height: size)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)

            Text("SET \(setNumber)")
                .font(.system(size: 10, weight: isCompleted ? .bold : .medium))
                .foregroundColor(isCompleted ? AppPalette.textPrimary : AppPalette.textSecondary)
        }
    }
}

// MARK: - Exercise image

struct ExerciseImageView: View {
    let exercise: Exercise

    var body: some View {
        Group {
            if let assetName = ExerciseImage.assetName(for: exercise.name),
               UIImage(named: assetName) != nil {
                Image(assetName)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Image(systemName: "figure.mixed.cardio")
                    .font(.system(size: 72))
                    .foregroundColor(AppPalette.textPrimary.opacity(0.18))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

// MARK: - Exercise → image asset mapping

enum ExerciseImage {
    /// Maps an exercise name to its image set in Assets.xcassets.
    private static let assetMap: [String: String] = [
        "Handstand Pushup":      "HandstandPushup",
        "Ring Dip":              "RingDip",
        "Archer Pushup":         "ArcherPushup",
        "Chest Fly":             "ChestFly",
        "Tricep Extension":      "TricepExtension",
        "Tricep Dip":            "TricepDip",
        "Wide Pullup":           "WidePullup",
        "L-Row":                 "LRow",
        "Pelican Curl":          "PelicanCurl",
        "Rear Delt Fly":         "RearDeltFly",
        "Ring Rollout":          "RingRollout",
        "Shoulder Pushup":       "ShoulderPushup",
        "Bulgarian Pushup":      "BulgarianPushup",
        "Waist Tap":             "WaistTap",
        "Diamond Pushup":        "DiamondPushup",
        "Archer Chinup":         "ArcherPullUp",
        "Single Arm Row":        "SingleArmRow",
        "Face Pull":             "FacePull",
        "Bodyweight Bicep Curl": "BodyweightBicepCurl",
        "One Arm Hang":          "OneArmHang",
    ]

    static func assetName(for exerciseName: String) -> String? {
        assetMap[exerciseName]
    }
}

// MARK: - Action Button

enum ActionButtonStyle {
    case secondary
    case primary(color: Color)
}

struct ActionButton: View {
    let icon: String
    let label: String
    let style: ActionButtonStyle
    let disabled: Bool
    let action: () -> Void

    var bgColor: Color {
        switch style {
        case .secondary: return AppPalette.bgSecondary
        case .primary(let c): return c
        }
    }

    var isSecondary: Bool {
        if case .secondary = style { return true }
        return false
    }

    var fgColor: Color {
        switch style {
        case .secondary: return disabled ? AppPalette.textPrimary.opacity(0.3) : AppPalette.textPrimary.opacity(0.75)
        case .primary: return .white
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundColor(fgColor)
            .frame(maxWidth: isSecondary ? nil : .infinity)
            .frame(minWidth: 60)
            .padding(.vertical, 10)
            .padding(.horizontal, 8)
            .background(bgColor)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .disabled(disabled)
    }
}

#Preview {
    ActiveWorkoutView(template: WorkoutData.pull1) {}
        .environmentObject(AppStore())
}
