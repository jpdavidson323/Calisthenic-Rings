import SwiftUI
import SceneKit

// MARK: - Root View

enum TemplateDisplayMode {
    case ring
    case list
}

struct TemplateGridView: View {
    @EnvironmentObject var store: AppStore
    @State private var selectedTemplate: WorkoutTemplate?
    @State private var displayMode: TemplateDisplayMode = .ring

    // Manual carousel state (replaces ScrollView)
    @State private var virtualIndex: Double = 0       // continuous position; truncates to currentIndex
    @State private var dragStartIndex: Double? = nil  // captured at gesture start

    // Pendulum physics for the centered ring's "swing on snap"
    @StateObject private var pendulum = PendulumModel()

    private let ringSize: CGFloat = 240
    private let strapWidth: CGFloat = 46
    private let strapColor = Color(hex: "3F3F44")
    private let ringStrapOverlap: CGFloat = 28
    // How far the strap descends past the ring frame's top edge — tuned so it
    // covers just the top wooden band and stops where the hole opening begins.
    private let strapRingCover: CGFloat = 58

    var body: some View {
        NavigationStack {
            ZStack(alignment: .topLeading) {
                AppPalette.bgPrimary.ignoresSafeArea()

                // The 4 workouts, displayed either as the 3D ring carousel or a
                // vertical card list. Toggling only swaps this presentation.
                Group {
                    switch displayMode {
                    case .ring: ringContent
                    case .list: listContent
                    }
                }

                DisplayModeToggle(mode: $displayMode)
                    .padding(.leading, 16)
                    .padding(.top, 6)
            }
            .toolbar(.hidden, for: .navigationBar)
            .fullScreenCover(item: $selectedTemplate) { template in
                ActiveWorkoutView(template: template) { selectedTemplate = nil }
            }
            .onAppear {
                pendulum.start()
                if !store.templates.isEmpty {
                    virtualIndex = Double(nextWorkoutIndex)
                }
            }
            .onChange(of: selectedTemplate?.id) { _, newValue in
                // When the active workout closes, slide to the new next workout
                if newValue == nil, !store.templates.isEmpty {
                    snapToNextWorkout()
                }
            }
            .onDisappear {
                pendulum.stop()
            }
        }
    }

    // MARK: - Ring carousel presentation

    private var ringContent: some View {
        GeometryReader { geo in
            let itemWidth = ringSize + 32
            let cardSpacing = itemWidth
            let strapHeight = max(220, geo.size.height * 0.5)
            let topInset = geo.safeAreaInsets.top

            ZStack(alignment: .bottom) {
                carouselLayer(
                    cardSpacing: cardSpacing,
                    itemWidth: itemWidth,
                    strapHeight: strapHeight,
                    topInset: topInset
                )
                .frame(width: geo.size.width, height: geo.size.height)
                .ignoresSafeArea(edges: .top)

                if !isOnNextWorkout {
                    snapBackButton
                        .padding(.bottom, 16)
                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                }
            }
            .animation(.easeOut(duration: 0.2), value: isOnNextWorkout)
        }
    }

    // MARK: - List presentation (vertical stack of cards)

    private var listContent: some View {
        ScrollView {
            VStack(spacing: 14) {
                ForEach(Array(store.templates.enumerated()), id: \.element.id) { index, template in
                    TemplateListCard(
                        template: template,
                        isNext: index == nextWorkoutIndex
                    ) {
                        selectedTemplate = template
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 64)   // clear the toggle
            .padding(.bottom, 40)
        }
    }

    // MARK: - Carousel layer (manual offset-based, no ScrollView)

    private func carouselLayer(
        cardSpacing: CGFloat,
        itemWidth: CGFloat,
        strapHeight: CGFloat,
        topInset: CGFloat
    ) -> some View {
        // Render a window of ±2 rings around the nearest integer index. The
        // ForEach is keyed by the ABSOLUTE ring index (not a fixed slot) so each
        // ring is a stable view identity as the window slides — its center label
        // never swaps or cross-fades when it becomes centered.
        let nearest = Int(virtualIndex.rounded())
        let indices = Array((nearest - 2)...(nearest + 2))

        return ZStack {
            ForEach(indices, id: \.self) { absoluteIndex in
                let template = templateForOffset(absoluteIndex)
                let relativePosition = Double(absoluteIndex) - virtualIndex
                let abs = Swift.abs(relativePosition)

                // Real 3D cover-flow tilt: head-on at centre, turning to show the
                // pipe's side as it moves off-centre. Driven inside the torus mesh.
                let yRotation = min(max(relativePosition, -1.2), 1.2) * 42

                // Only the centred ring picks up the full pendulum swing.
                // Neighbouring rings carry a fraction so the assembly feels linked.
                let swingDegrees: Double = {
                    let centerWeight = max(0, 1 - abs * 1.2)
                    return pendulum.theta * 180 / .pi * centerWeight
                }()

                ringItem(
                    template: template,
                    templateIndex: absoluteIndex,
                    strapHeight: strapHeight,
                    topInset: topInset,
                    swingDegrees: swingDegrees,
                    yRotation: yRotation
                )
                .frame(width: itemWidth)
                .offset(x: CGFloat(relativePosition) * cardSpacing)
                .zIndex(-abs)
                .opacity(abs > 1.85 ? 0 : 1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(dragGesture(cardSpacing: cardSpacing))
    }

    // MARK: - Drag gesture (drives virtualIndex + pendulum impulse on release)

    private func dragGesture(cardSpacing: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { value in
                if dragStartIndex == nil { dragStartIndex = virtualIndex }
                guard let start = dragStartIndex else { return }
                virtualIndex = start - Double(value.translation.width / cardSpacing)
            }
            .onEnded { value in
                let predicted = value.predictedEndTranslation.width
                let target = (virtualIndex - Double(predicted / cardSpacing)).rounded()

                withAnimation(.interpolatingSpring(stiffness: 220, damping: 28)) {
                    virtualIndex = target
                }

                // Angular impulse from flick velocity. Sign: left swipe (negative
                // dx) → ring swings left first; right swipe → swings right.
                let impulse = Double(predicted) / 2500.0
                pendulum.applyImpulse(impulse)

                dragStartIndex = nil
            }
    }

    // MARK: - Ring item (strap + ring) with pendulum swing

    @ViewBuilder
    private func ringItem(
        template: WorkoutTemplate,
        templateIndex: Int,
        strapHeight: CGFloat,
        topInset: CGFloat,
        swingDegrees: Double,
        yRotation: Double
    ) -> some View {
        VStack(spacing: 0) {
            Spacer().frame(height: strapHeight - ringStrapOverlap)

            ZStack {
                // Real 3D torus mesh (SceneKit)
                TorusRingView(yRotation: yRotation)
                    .frame(width: ringSize, height: ringSize)

                // Text content sits in the ring's hole, tilted to match the mesh
                ringCenterLabel(template)
                    .rotation3DEffect(
                        .degrees(yRotation),
                        axis: (x: 0, y: 1, z: 0),
                        perspective: 0.55
                    )
            }
            .frame(width: ringSize, height: ringSize)

            Spacer(minLength: 0)
        }
        .overlay(alignment: .top) {
            // Strap bleeds to the device edge (topInset) and descends past the
            // ring's top edge by `strapRingCover`, overlaying the ring face.
            Rectangle()
                .fill(strapColor)
                .frame(
                    width: strapWidth,
                    height: strapHeight - ringStrapOverlap + strapRingCover + topInset
                )
                .padding(.top, -topInset)
        }
        // Pivot the swing from the top edge of the device — where the strap
        // would attach in real life.
        .rotationEffect(.degrees(swingDegrees), anchor: .top)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .onTapGesture { selectedTemplate = template }
    }

    // MARK: - Center label (sits inside the torus hole)

    @ViewBuilder
    private func ringCenterLabel(_ template: WorkoutTemplate) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                ClockIcon().frame(width: 11, height: 11)
                Text(template.lastDoneText)
                    .font(.system(size: 12))
                    .foregroundColor(AppPalette.textPrimary.opacity(0.55))
            }
            Text(template.title)
                .font(.system(size: 26, weight: .heavy))
                .tracking(26 * -0.02)
                .foregroundColor(AppPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("\(template.exercises.count) exercises")
                .font(.system(size: 13))
                .foregroundColor(AppPalette.textSecondary)
        }
        .frame(width: ringSize * 0.56)
    }

    // MARK: - Modular template lookup (infinite-scroll without a giant array)

    private func templateForOffset(_ offset: Int) -> WorkoutTemplate {
        let count = store.templates.count
        guard count > 0 else { return WorkoutData.push1 }
        let wrapped = ((offset % count) + count) % count
        return store.templates[wrapped]
    }

    // MARK: - Snap-back button

    private var snapBackButton: some View {
        Button {
            snapToNextWorkout()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.uturn.left")
                    .font(.system(size: 11, weight: .semibold))
                Text("Today's workout")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(AppPalette.accent)
            .clipShape(Capsule())
            .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 4)
        }
    }

    private var isOnNextWorkout: Bool {
        let count = store.templates.count
        guard count > 0 else { return true }
        let currentInt = Int(virtualIndex.rounded())
        let wrapped = ((currentInt % count) + count) % count
        return wrapped == nextWorkoutIndex
    }

    private func snapToNextWorkout() {
        let count = store.templates.count
        guard count > 0 else { return }
        let currentInt = Int(virtualIndex.rounded())
        let wrapped = ((currentInt % count) + count) % count
        // Take the shortest path (forwards or backwards through the cycle)
        var diff = nextWorkoutIndex - wrapped
        let half = count / 2
        while diff > half { diff -= count }
        while diff < -half { diff += count }

        let target = Double(currentInt + diff)

        withAnimation(.interpolatingSpring(stiffness: 200, damping: 25)) {
            virtualIndex = target
        }
        // Tiny landing swing in the direction the rings just moved
        pendulum.applyImpulse(Double(diff) * 1.2)
    }

    // MARK: - Next workout in the rotation
    //
    // Templates are ordered Push 1 → Pull 1 → Push 2 → Pull 2 → (back to Push 1).
    // The "next" one is whichever follows the most recently completed template
    // in that cycle. If nothing has been completed yet, default to the first.

    private var nextWorkoutIndex: Int {
        guard !store.templates.isEmpty else { return 0 }
        let completed = store.templates.enumerated().compactMap { idx, t -> (Int, Date)? in
            guard let date = t.lastCompletedDate else { return nil }
            return (idx, date)
        }
        guard let mostRecent = completed.max(by: { $0.1 < $1.1 }) else { return 0 }
        return (mostRecent.0 + 1) % store.templates.count
    }
}

// MARK: - Display Mode Toggle (glass)

struct DisplayModeToggle: View {
    @Binding var mode: TemplateDisplayMode

    var body: some View {
        HStack(spacing: 5) {
            segment(.ring, symbol: "circle")
            segment(.list, symbol: "list.bullet")
        }
        .padding(5)
        .modifier(GlassCapsuleBackground())
    }

    @ViewBuilder
    private func segment(_ value: TemplateDisplayMode, symbol: String) -> some View {
        let selected = mode == value
        Button {
            withAnimation(.snappy(duration: 0.25)) { mode = value }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 18.75, weight: .semibold))
                .foregroundColor(selected ? .white : AppPalette.textSecondary)
                .frame(width: 50, height: 42.5)
                .background {
                    if selected {
                        Capsule().fill(AppPalette.accent)
                    }
                }
        }
        .buttonStyle(.plain)
    }
}

/// Liquid Glass capsule background on iOS 26, with a material fallback below.
struct GlassCapsuleBackground: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular, in: Capsule())
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.5))
        }
    }
}

// MARK: - Template List Card

struct TemplateListCard: View {
    let template: WorkoutTemplate
    let isNext: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                Circle()
                    .fill(AppPalette.accent)
                    .frame(width: 12, height: 12)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(template.title)
                            .font(.system(size: 20, weight: .heavy))
                            .tracking(20 * -0.02)
                            .foregroundColor(AppPalette.textPrimary)

                        if isNext {
                            Text("NEXT")
                                .font(.system(size: 9, weight: .bold))
                                .tracking(9 * 0.12)
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(AppPalette.accent)
                                .clipShape(Capsule())
                        }
                    }
                    HStack(spacing: 4) {
                        ClockIcon().frame(width: 11, height: 11)
                        Text("\(template.exercises.count) exercises · \(template.lastDoneText)")
                            .font(.system(size: 13))
                            .foregroundColor(AppPalette.textSecondary)
                    }
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(AppPalette.textSecondary)
            }
            .padding(16)
            .background(AppPalette.bgSecondary)
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Pendulum Physics Model
//
// A small damped pendulum simulator that drives the "swing" of the centred
// ring after a snap. We integrate numerically with CADisplayLink (~60 fps) and
// publish the angle so the SwiftUI view re-renders each frame.
//
// Equation of motion:    theta'' = -(g / L) * sin(theta) - k * theta'
// where g=gravity, L=virtual length, k=linear damping coefficient.

final class PendulumModel: ObservableObject {
    @Published var theta: Double = 0       // current angle (radians)
    private var thetaDot: Double = 0       // angular velocity (rad/s)

    // Tunables — these were dialled in for a ~250pt ring on a ~600pt strap.
    private let gravity: Double = 9.8
    private let length: Double = 1.1
    private let damping: Double = 2.2

    private var displayLink: CADisplayLink?
    private var lastTime: CFTimeInterval = 0

    func start() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(step(link:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
        lastTime = CACurrentMediaTime()
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        theta = 0
        thetaDot = 0
    }

    /// Apply an angular impulse — positive = clockwise (rightward) swing,
    /// negative = counter-clockwise (leftward).
    func applyImpulse(_ omega: Double) {
        thetaDot += omega
    }

    @objc private func step(link: CADisplayLink) {
        let now = link.timestamp
        let dt = min(now - lastTime, 1.0 / 30.0)  // clamp big frame gaps
        lastTime = now
        guard dt > 0 else { return }

        // Nothing to integrate when at rest
        if Swift.abs(theta) < 0.0005, Swift.abs(thetaDot) < 0.0005 {
            theta = 0
            thetaDot = 0
            return
        }

        let accel = -(gravity / length) * sin(theta) - damping * thetaDot
        thetaDot += accel * dt
        theta += thetaDot * dt
    }
}

// MARK: - Wooden Ring Card

struct WoodenRingCard: View {
    let template: WorkoutTemplate
    let tiltOffset: CGFloat
    let index: Int
    var outerSize: CGFloat = 210
    var compact: Bool = false

    private var innerSize: CGFloat { outerSize * (160.0 / 210.0) }
    // Scale ratio used to scale stroke/blur values relative to the 210pt baseline
    private var s: CGFloat { outerSize / 210.0 }

    // Each ring has a slightly different hang multiplier so they
    // don't move in perfect lockstep — feels like independent rings
    private var hangMultiplier: CGFloat {
        let wrapped = ((index % 4) + 4) % 4   // Swift's % keeps the dividend's sign — wrap manually
        return [1.0, 0.88, 1.08, 0.94][wrapped]
    }

    var body: some View {
        ZStack {
            woodGradientRing
            GrainOverlay(
                outerSize: outerSize, innerSize: innerSize,
                angle: grainAngle, spacing: grainSpacing,
                strokeColor: grainStrokeColor, strokeOpacity: 0.13,
                secondaryOpacity: 0.07
            )

            // Inner hole — punched out to background
            Circle()
                .fill(AppPalette.bgPrimary)
                .frame(width: innerSize, height: innerSize)

            // Recessed inner-hole shadow (makes the hole look deep)
            Circle()
                .stroke(Color.black.opacity(0.45), lineWidth: 8 * s)
                .blur(radius: 5 * s)
                .frame(width: innerSize, height: innerSize)
                .mask(
                    Circle()
                        .frame(width: innerSize, height: innerSize)
                )

            // Inner rim highlight on top
            Circle()
                .trim(from: 0.55, to: 0.95)
                .stroke(Color.white.opacity(0.55), lineWidth: 1.2 * s)
                .blur(radius: 0.8 * s)
                .frame(width: innerSize + 1, height: innerSize + 1)

            // Outer rim highlight on top
            Circle()
                .trim(from: 0.55, to: 0.95)
                .stroke(Color.white.opacity(0.85), lineWidth: 1.5 * s)
                .blur(radius: 0.6 * s)
                .frame(width: outerSize - 1, height: outerSize - 1)

            // Outer rim shadow on bottom
            Circle()
                .trim(from: 0.05, to: 0.45)
                .stroke(Color.black.opacity(0.35), lineWidth: 1.5 * s)
                .blur(radius: 0.8 * s)
                .frame(width: outerSize - 1, height: outerSize - 1)

            cardContent
        }
        .frame(width: outerSize, height: outerSize)
        .offset(x: tiltOffset * hangMultiplier)
        .shadow(color: .black.opacity(0.18), radius: 4 * s, x: 0, y: 3 * s)
        .shadow(color: .black.opacity(0.28), radius: 18 * s,
                x: tiltOffset * hangMultiplier * 0.35, y: 12 * s)
    }

    // MARK: - Wood gradient ring

    private var woodGradientRing: some View {
        ZStack {
            // Base wood — light blonde/amber tones
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: Color(hex: "9E6E2A"), location: 0.00),
                            .init(color: Color(hex: "C89840"), location: 0.50),
                            .init(color: Color(hex: "F0D480"), location: 0.54),
                            .init(color: Color(hex: "E8C868"), location: 0.58),
                            .init(color: Color(hex: "DCBC58"), location: 0.64),
                            .init(color: Color(hex: "D0AC4C"), location: 0.70),
                            .init(color: Color(hex: "BC9038"), location: 0.74),
                            .init(color: Color(hex: "9E7028"), location: 0.82),
                            .init(color: Color(hex: "7A5018"), location: 0.90),
                            .init(color: Color(hex: "56380A"), location: 1.00),
                        ],
                        center: UnitPoint(x: 0.5, y: 0.42),
                        startRadius: 0,
                        endRadius: outerSize * 0.5
                    )
                )
                .frame(width: outerSize, height: outerSize)

            // Outer rim shadow
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: Color.clear,                        location: 0.68),
                            .init(color: Color(hex: "1A0C04").opacity(0.18), location: 0.72),
                            .init(color: Color(hex: "140800").opacity(0.34), location: 0.78),
                            .init(color: Color(hex: "1A0C04").opacity(0.12), location: 0.84),
                            .init(color: Color.clear,                        location: 0.88),
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: outerSize * 0.5
                    )
                )
                .frame(width: outerSize, height: outerSize)

            // Inner bevel
            Circle()
                .fill(
                    RadialGradient(
                        stops: [
                            .init(color: Color.clear,                        location: 0.52),
                            .init(color: Color(hex: "1C0E06").opacity(0.20), location: 0.55),
                            .init(color: Color.clear,                        location: 0.59),
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: outerSize * 0.5
                    )
                )
                .frame(width: outerSize, height: outerSize)

            // Top specular highlight
            Circle()
                .fill(
                    EllipticalGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.55), location: 0.0),
                            .init(color: Color.clear,               location: 1.0),
                        ],
                        center: UnitPoint(x: 0.5, y: 0.01),
                        startRadiusFraction: 0,
                        endRadiusFraction: 0.22
                    )
                )
                .frame(width: outerSize, height: outerSize)

            // Diagonal sheen
            Circle()
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color(hex: "F0D880").opacity(0.18), location: 0.00),
                            .init(color: Color.clear,                        location: 0.52),
                            .init(color: Color(hex: "2A1408").opacity(0.06), location: 1.00),
                        ],
                        startPoint: UnitPoint(x: 0.18, y: 0.0),
                        endPoint: UnitPoint(x: 0.82, y: 1.0)
                    )
                )
                .frame(width: outerSize, height: outerSize)

            // Punch out centre
            Circle()
                .fill(AppPalette.bgPrimary)
                .frame(width: innerSize, height: innerSize)
        }
    }

    // MARK: - Card content

    @ViewBuilder
    private var cardContent: some View {
        if compact {
            Text(template.title)
                .font(.system(size: 13, weight: .heavy))
                .tracking(13 * -0.02)
                .foregroundColor(AppPalette.textPrimary)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 8)
        } else {
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    ClockIcon().frame(width: 11, height: 11)
                    Text(template.lastDoneText)
                        .font(.system(size: 12))
                        .foregroundColor(AppPalette.textPrimary.opacity(0.55))
                }
                Text(template.title)
                    .font(.system(size: 28, weight: .heavy))
                    .tracking(28 * -0.02)
                    .foregroundColor(AppPalette.textPrimary)
                Text("\(template.exercises.count) exercises")
                    .font(.system(size: 13))
                    .foregroundColor(AppPalette.textSecondary)
            }
        }
    }

    // MARK: - Per-card grain params

    private var grainAngle: Double {
        switch template.code {
        case "PS1": return 5
        case "PL1": return 140
        case "PS2": return 5
        case "PL2": return 168
        default:    return 45
        }
    }

    private var grainSpacing: CGFloat {
        switch template.code {
        case "PS1": return 8
        case "PL1": return 10
        case "PS2": return 8
        case "PL2": return 6
        default:    return 8
        }
    }

    private var grainStrokeColor: String {
        switch template.code {
        case "PS1": return "281003"
        case "PL1": return "260e02"
        case "PS2": return "281003"
        case "PL2": return "2a1002"
        default:    return "281003"
        }
    }
}

// MARK: - Grain Texture Overlay

struct GrainOverlay: View {
    let outerSize: CGFloat
    let innerSize: CGFloat
    let angle: Double
    let spacing: CGFloat
    let strokeColor: String
    let strokeOpacity: Double
    let secondaryOpacity: Double

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outerR = outerSize / 2
            let innerR = innerSize / 2

            var clipPath = Path()
            clipPath.addArc(center: center, radius: outerR,
                            startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
            clipPath.addArc(center: center, radius: innerR,
                            startAngle: .degrees(0), endAngle: .degrees(360), clockwise: true)
            context.clip(to: clipPath, style: FillStyle(eoFill: true))

            let rad = angle * .pi / 180
            let diagLen = sqrt(size.width * size.width + size.height * size.height)
            let lineCount = Int(diagLen / spacing) + 4
            let c1 = Color(hex: strokeColor).opacity(strokeOpacity)
            let c2 = Color(hex: strokeColor).opacity(secondaryOpacity)

            for i in -lineCount...lineCount {
                let offset = CGFloat(i) * spacing

                var p1 = CGPoint(x: center.x + offset * cos(rad + .pi/2) - diagLen * cos(rad),
                                 y: center.y + offset * sin(rad + .pi/2) - diagLen * sin(rad))
                var p2 = CGPoint(x: center.x + offset * cos(rad + .pi/2) + diagLen * cos(rad),
                                 y: center.y + offset * sin(rad + .pi/2) + diagLen * sin(rad))
                var linePath = Path()
                linePath.move(to: p1)
                linePath.addLine(to: p2)
                context.stroke(linePath, with: .color(c1), lineWidth: 2)

                let secondaryOffset = offset + spacing * 0.6
                p1 = CGPoint(x: center.x + secondaryOffset * cos(rad + .pi/2) - diagLen * cos(rad),
                             y: center.y + secondaryOffset * sin(rad + .pi/2) - diagLen * sin(rad))
                p2 = CGPoint(x: center.x + secondaryOffset * cos(rad + .pi/2) + diagLen * cos(rad),
                             y: center.y + secondaryOffset * sin(rad + .pi/2) + diagLen * sin(rad))
                linePath = Path()
                linePath.move(to: p1)
                linePath.addLine(to: p2)
                context.stroke(linePath, with: .color(c2), lineWidth: 1.5)
            }
        }
        .frame(width: outerSize, height: outerSize)
        .allowsHitTesting(false)
    }
}

// MARK: - Torus Ring (true 3D, SceneKit)
//
// Renders a real torus mesh with a wood material and three-point lighting.
// `yRotation` (degrees) turns the ring about the vertical axis for the
// cover-flow peek — at 0° it faces the camera head-on; off-centre it reveals
// the rounded side of the pipe, giving genuine depth.

struct TorusRingView: UIViewRepresentable {
    var yRotation: Double

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.scene = Self.buildScene()
        view.antialiasingMode = .multisampling4X
        view.isUserInteractionEnabled = false
        view.rendersContinuously = false
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        guard let pivot = view.scene?.rootNode.childNode(withName: "pivot", recursively: false)
        else { return }
        pivot.eulerAngles.y = Float(yRotation * .pi / 180)
    }

    // MARK: Scene

    private static func buildScene() -> SCNScene {
        let scene = SCNScene()

        // Pivot carries the cover-flow Y rotation
        let pivot = SCNNode()
        pivot.name = "pivot"
        scene.rootNode.addChildNode(pivot)

        // Torus geometry, rotated so the hole faces the camera (+Z)
        let torus = SCNTorus(ringRadius: 1.0, pipeRadius: 0.2)
        torus.ringSegmentCount = 96
        torus.pipeSegmentCount = 48

        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = woodTexture
        material.diffuse.wrapS = .repeat
        material.diffuse.wrapT = .repeat
        material.roughness.contents = 0.72
        material.metalness.contents = 0.0
        torus.firstMaterial = material

        let torusNode = SCNNode(geometry: torus)
        torusNode.eulerAngles.x = .pi / 2
        pivot.addChildNode(torusNode)

        // Camera
        let camera = SCNCamera()
        camera.fieldOfView = 40
        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, 4.2)
        scene.rootNode.addChildNode(cameraNode)

        // Key light (upper-left) for a soft warm highlight
        let key = SCNLight()
        key.type = .omni
        key.intensity = 600
        key.temperature = 5200
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.position = SCNVector3(-2.4, 3.0, 4.0)
        scene.rootNode.addChildNode(keyNode)

        // Fill (directional) to soften the shadow side
        let fill = SCNLight()
        fill.type = .directional
        fill.intensity = 280
        let fillNode = SCNNode()
        fillNode.light = fill
        fillNode.eulerAngles = SCNVector3(-Float.pi / 4, Float.pi / 4, 0)
        scene.rootNode.addChildNode(fillNode)

        // Ambient so the dark side never goes fully black
        let ambient = SCNLight()
        ambient.type = .ambient
        ambient.intensity = 240
        let ambientNode = SCNNode()
        ambientNode.light = ambient
        scene.rootNode.addChildNode(ambientNode)

        return scene
    }

    // MARK: Procedural wood texture (built once)

    private static let woodTexture: UIImage = {
        let size = CGSize(width: 512, height: 128)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext

            // Base vertical gradient across the pipe cross-section
            let colors = [
                UIColor(Color(hex: "B5863C")).cgColor,
                UIColor(Color(hex: "7E561E")).cgColor,
                UIColor(Color(hex: "955F22")).cgColor,
                UIColor(Color(hex: "4A300E")).cgColor,
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: colors,
                                     locations: [0, 0.4, 0.7, 1]) {
                cg.drawLinearGradient(grad,
                                      start: CGPoint(x: 0, y: 0),
                                      end: CGPoint(x: 0, y: size.height),
                                      options: [])
            }

            // Grain streaks running along the ring (horizontal), gently wavy
            cg.setLineWidth(1)
            for i in 0..<80 {
                let y = CGFloat(i) / 80 * size.height
                let darkness = 0.08 + 0.10 * Swift.abs(sin(Double(i) * 1.7))
                cg.setStrokeColor(UIColor(white: 0.12, alpha: CGFloat(darkness)).cgColor)
                cg.move(to: CGPoint(x: 0, y: y))
                var x: CGFloat = 0
                while x <= size.width {
                    let yy = y + CGFloat(sin(Double(x) * 0.03 + Double(i))) * 1.4
                    cg.addLine(to: CGPoint(x: x, y: yy))
                    x += 8
                }
                cg.strokePath()
            }
        }
    }()
}

// MARK: - Custom Clock Icon

struct ClockIcon: View {
    var body: some View {
        Canvas { context, size in
            let cx = size.width / 2
            let cy = size.height / 2
            let r: CGFloat = size.width * 0.42
            let color = GraphicsContext.Shading.color(AppPalette.textPrimary.opacity(0.45))
            let lw: CGFloat = 0.9

            var circle = Path()
            circle.addArc(center: CGPoint(x: cx, y: cy), radius: r,
                          startAngle: .degrees(0), endAngle: .degrees(360), clockwise: false)
            context.stroke(circle, with: color, lineWidth: lw)

            var hour = Path()
            hour.move(to: CGPoint(x: cx, y: cy - r * 0.67))
            hour.addLine(to: CGPoint(x: cx, y: cy))
            context.stroke(hour, with: color, style: StrokeStyle(lineWidth: lw, lineCap: .round))

            var minute = Path()
            minute.move(to: CGPoint(x: cx, y: cy))
            minute.addLine(to: CGPoint(x: cx + r * 0.48, y: cy + r * 0.29))
            context.stroke(minute, with: color, style: StrokeStyle(lineWidth: lw, lineCap: .round))
        }
    }
}

// MARK: - Preview

#Preview {
    ZStack {
        AppPalette.bgPrimary.ignoresSafeArea()
        TemplateGridView()
            .environmentObject(AppStore())
    }
}
