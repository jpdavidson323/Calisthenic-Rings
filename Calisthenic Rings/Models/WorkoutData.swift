import Foundation

struct WorkoutData {

    static let templates: [WorkoutTemplate] = [push1, pull1, push2, pull2]

    // MARK: Push 1 (PS1)
    static let push1 = WorkoutTemplate(
        code: "PS1",
        title: "Push 1",
        colorHex: "2E5D3D",
        exercises: [
            Exercise(code: "A1", name: "Handstand Pushup",   sets: "",    reps: "20 min acc", modifier: "Chest to wall", isTimeBased: true),
            Exercise(code: "B1", name: "Ring Dip",           sets: "3–5", reps: "5–8",        modifier: "Bulgarian"),
            Exercise(code: "C1", name: "Archer Pushup",      sets: "3–5", reps: "6–8 L&R",    modifier: "Same side", isBilateral: true),
            Exercise(code: "D1", name: "Chest Fly",          sets: "4–5", reps: "6–8"),
            Exercise(code: "E1", name: "Tricep Extension",   sets: "5–6", reps: "5–6"),
            Exercise(code: "F1", name: "Tricep Dip",         sets: "3–4", reps: "8–12"),
        ]
    )

    // MARK: Pull 1 (PL1)
    static let pull1 = WorkoutTemplate(
        code: "PL1",
        title: "Pull 1",
        colorHex: "1F4D2E",
        exercises: [
            Exercise(code: "A1", name: "Wide Pullup",     sets: "3–5", reps: "5–8",   modifier: "L-Sit"),
            Exercise(code: "B1", name: "L-Row",           sets: "3–5", reps: "3–8"),
            Exercise(code: "C1", name: "Pelican Curl",    sets: "3–4", reps: "6–10"),
            Exercise(code: "D1", name: "Rear Delt Fly",   sets: "3–4", reps: "8–15"),
            Exercise(code: "E1", name: "Ring Rollout",    sets: "3",   reps: "10–15"),
        ]
    )

    // MARK: Push 2 (PS2)
    static let push2 = WorkoutTemplate(
        code: "PS2",
        title: "Push 2",
        colorHex: "3D6B3E",
        exercises: [
            Exercise(code: "A1", name: "Ring Dip",         sets: "3–5", reps: "8–12",   modifier: "Elbows in"),
            Exercise(code: "B1", name: "Shoulder Pushup",  sets: "3–5", reps: "6–10",   modifier: "Feet elevated"),
            Exercise(code: "C1", name: "Bulgarian Pushup", sets: "3–5", reps: "10–15"),
            Exercise(code: "D1", name: "Waist Tap",        sets: "3–5", reps: "30–45s", modifier: "Chest to wall", isTimeBased: true),
            Exercise(code: "E1", name: "Tricep Dip",       sets: "3–4", reps: "10–12"),
            Exercise(code: "F1", name: "Diamond Pushup",   sets: "2",   reps: "8–12",   modifier: "Feet elevated", isDropSet: true),
        ]
    )

    // MARK: Pull 2 (PL2)
    static let pull2 = WorkoutTemplate(
        code: "PL2",
        title: "Pull 2",
        colorHex: "264F2D",
        exercises: [
            Exercise(code: "A1", name: "Archer Chinup",           sets: "3–5", reps: "4–8 L&R",  modifier: "Same side",  isBilateral: true),
            Exercise(code: "B1", name: "Single Arm Row",          sets: "3–5", reps: "6–10 L&R", isBilateral: true),
            Exercise(code: "C1", name: "Face Pull",               sets: "3–4", reps: "8–12"),
            Exercise(code: "D1", name: "Pelican Curl",            sets: "3",   reps: "6–8s",      isTimeBased: true),
            Exercise(code: "E1", name: "Bodyweight Bicep Curl",   sets: "3–4", reps: "6–10"),
            Exercise(code: "F1", name: "One Arm Hang",            sets: "2–4", reps: "acc",        isTimeBased: true),
        ]
    )
}
