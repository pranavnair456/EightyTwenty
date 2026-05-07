import SwiftUI
import SwiftData

/// Three plants — one per category — share a single garden bed. Each plant has 4 visual states
/// (0: empty plot, 1: sprout, 2: mid-growth, 3: full grown). Phase advances by one for every 1/3
/// of the category's daily-scheduled subtasks completed today, so a 3-task category and a 12-task
/// category both reach full bloom on the same beat.
///
/// All three plants share a green stem, a cotyledon V sprout (phase 1), and the brown soil strip.
/// Distinct silhouettes per category at higher phases:
///   - Mental:   closed blue tulip-bud → 8-petal blue flower with yellow center
///   - Physical: leafy stem with side-branch berry → multi-branch cherry-tomato bush, many berries
///   - Social:   stem with leaf pairs and curling top → tall fern with stacked leaves + fiddlehead curl
struct PlantView: View {
    @Query(sort: \Pillar.sortOrder) private var pillars: [Pillar]
    @Query private var allCompletions: [Completion]

    private let soilThickness: CGFloat = 8

    private var todayKey: String { PeriodKey.daily(for: .now) }

    private func scheduledToday(_ subtask: Subtask) -> Bool {
        switch subtask.cadence {
        case .daily:
            return true
        case .specificDays(let days):
            let logical = DailyReset.logicalDay(for: .now)
            return days.contains(Weekday.from(date: logical))
        case .weekly:
            return false
        }
    }

    private func phase(for cat: Category) -> Int {
        let dailyInCat = pillars
            .filter { $0.category == cat }
            .flatMap { $0.subtasks }
            .filter { scheduledToday($0) }
        let total = dailyInCat.count
        guard total > 0 else { return 0 }
        let done = allCompletions.filter { c in
            c.periodKey == todayKey && c.subtask?.pillar?.category == cat
        }.count
        return min(3, (done * 3) / total)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Subtle category labels at the top.
            HStack(spacing: 0) {
                ForEach(Category.allCases) { cat in
                    Text(cat.displayName.uppercased())
                        .font(.system(size: 10, weight: .medium))
                        .tracking(0.8)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 24)

            Spacer(minLength: 0)

            // Garden: three plant columns over a single shared soil strip.
            ZStack(alignment: .bottom) {
                HStack(spacing: 0) {
                    ForEach(Category.allCases) { cat in
                        plantColumn(for: cat)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    }
                }

                Rectangle()
                    .fill(Palette.soil)
                    .frame(height: soilThickness)
            }
            .frame(height: 380)

            Spacer().frame(height: 40)
        }
    }

    @ViewBuilder
    private func plantColumn(for cat: Category) -> some View {
        let p = phase(for: cat)
        ZStack(alignment: .bottom) {
            switch cat {
            case .mental:
                MentalPlant(phase: p, soilThickness: soilThickness)
            case .physical:
                PhysicalPlant(phase: p, soilThickness: soilThickness)
            case .social:
                SocialPlant(phase: p, soilThickness: soilThickness)
            }
        }
        .animation(.snappy, value: p)
    }
}

// MARK: - Palette

private enum Palette {
    static let soil          = Color(red: 0.42, green: 0.28, blue: 0.18)
    static let stem          = Color(red: 0.32, green: 0.62, blue: 0.36)
    static let mentalPetal   = Color(red: 0.31, green: 0.66, blue: 0.96)
    static let mentalCenter  = Color(red: 0.96, green: 0.85, blue: 0.36)
    static let physicalBerry = Color(red: 0.92, green: 0.27, blue: 0.21)
}

// MARK: - Teardrop shape (rounded base, pointed tip — drawn tip-up so rotation places the tip)

private struct Teardrop: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            let tip = CGPoint(x: rect.midX, y: rect.minY)
            let bottom = CGPoint(x: rect.midX, y: rect.maxY)
            let leftMid = CGPoint(x: rect.minX, y: rect.midY + rect.height * 0.10)
            let rightMid = CGPoint(x: rect.maxX, y: rect.midY + rect.height * 0.10)
            let cy = rect.minY + rect.height * 0.42

            p.move(to: tip)
            p.addQuadCurve(to: rightMid, control: CGPoint(x: rect.maxX, y: cy))
            p.addQuadCurve(to: bottom, control: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addQuadCurve(to: leftMid, control: CGPoint(x: rect.minX, y: rect.maxY))
            p.addQuadCurve(to: tip, control: CGPoint(x: rect.minX, y: cy))
            p.closeSubpath()
        }
    }
}

// MARK: - Mental plant

private struct MentalPlant: View {
    let phase: Int
    let soilThickness: CGFloat

    private var stemHeight: CGFloat {
        switch phase {
        case 0: return 0
        case 1: return 28
        case 2: return 130
        case 3: return 230
        default: return 0
        }
    }

    private var stemVisible: Bool      { phase >= 1 }
    private var cotyledonVisible: Bool { phase == 1 }
    private var rightLeafVisible: Bool { phase >= 2 }
    private var leftLeafVisible: Bool  { phase >= 3 }
    private var budVisible: Bool       { phase == 2 }
    private var flowerVisible: Bool    { phase >= 3 }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Stem is a flat-bottomed Rectangle so its base meets the soil edge cleanly.
            // Extra `soilThickness` of height extends below the visible surface and is covered
            // by the shared soil strip — visual rooting.
            if stemVisible {
                Rectangle()
                    .fill(Palette.stem)
                    .frame(width: 5, height: stemHeight + soilThickness)
                    .transition(.scale.combined(with: .opacity))
            }

            // Cotyledon V at the top of the sprout (phase 1 only).
            if cotyledonVisible {
                CotyledonPair()
                    .offset(y: -(soilThickness + stemHeight))
                    .transition(.scale.combined(with: .opacity))
            }

            // Right-side leaf at ~32% of stem height (phases 2 and 3).
            if rightLeafVisible {
                Teardrop()
                    .fill(Palette.stem)
                    .frame(width: 14, height: 28)
                    .rotationEffect(.degrees(60))
                    .offset(x: 12, y: -(soilThickness + stemHeight * 0.32))
                    .transition(.scale.combined(with: .opacity))
            }

            // Left-side leaf, higher on the stem (phase 3 only).
            if leftLeafVisible {
                Teardrop()
                    .fill(Palette.stem)
                    .frame(width: 14, height: 28)
                    .rotationEffect(.degrees(-60))
                    .offset(x: -12, y: -(soilThickness + stemHeight * 0.55))
                    .transition(.scale.combined(with: .opacity))
            }

            // Closed three-lobed bud at the top of the budding stem (phase 2).
            if budVisible {
                ClosedBud()
                    .offset(y: -(soilThickness + stemHeight))
                    .transition(.scale.combined(with: .opacity))
            }

            // Open 8-petal flower at the top of the bloom stem (phase 3). OpenFlower has an
            // explicit 80×80 frame; the offset accounts for the half-height (40) so the yellow
            // center sits exactly at the stem's tip without using `alignmentGuide` (which would
            // extend the MentalPlant ZStack's bounds below the stem and lift the whole plant
            // away from the soil).
            if flowerVisible {
                OpenFlower()
                    .offset(y: -(soilThickness + stemHeight - 40))
                    .transition(.scale.combined(with: .opacity))
            }
        }
    }
}

// MARK: - Mental plant components

/// Two small green Teardrops fanning out from a shared base — the very first growth.
private struct CotyledonPair: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Teardrop()
                .fill(Palette.stem)
                .frame(width: 11, height: 16)
                .rotationEffect(.degrees(-32), anchor: .bottom)
                .offset(x: -3)
            Teardrop()
                .fill(Palette.stem)
                .frame(width: 11, height: 16)
                .rotationEffect(.degrees(32), anchor: .bottom)
                .offset(x: 3)
        }
    }
}

/// Closed three-lobed bud: tall center teardrop flanked by two side teardrops fanning outward.
/// Sits with its base at the top of the stem.
private struct ClosedBud: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Teardrop()
                .fill(Palette.mentalPetal)
                .frame(width: 13, height: 20)
                .rotationEffect(.degrees(-22), anchor: .bottom)
                .offset(x: -3)
            Teardrop()
                .fill(Palette.mentalPetal)
                .frame(width: 13, height: 20)
                .rotationEffect(.degrees(22), anchor: .bottom)
                .offset(x: 3)
            Teardrop()
                .fill(Palette.mentalPetal)
                .frame(width: 15, height: 26)
        }
    }
}

/// Eight blue Teardrop petals radiating around a yellow circular center — full bloom.
/// Explicit 80×80 frame makes the half-height predictable for centering on the stem tip.
private struct OpenFlower: View {
    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                Teardrop()
                    .fill(Palette.mentalPetal)
                    .frame(width: 18, height: 38)
                    .offset(y: -22)
                    .rotationEffect(.degrees(Double(i) * 45))
            }
            Circle()
                .fill(Palette.mentalCenter)
                .frame(width: 22, height: 22)
        }
        .frame(width: 80, height: 80)
    }
}

// MARK: - Physical plant (cherry tomato)

/// Sprout → leafy stem with a top berry and one side-branch berry → multi-branch cherry-tomato bush.
private struct PhysicalPlant: View {
    let phase: Int
    let soilThickness: CGFloat

    private var stemHeight: CGFloat {
        switch phase {
        case 0: return 0
        case 1: return 28
        case 2: return 130
        case 3: return 230
        default: return 0
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Main stem
            if phase >= 1 {
                Rectangle()
                    .fill(Palette.stem)
                    .frame(width: 5, height: stemHeight + soilThickness)
                    .transition(.scale.combined(with: .opacity))
            }

            // Phase 1: cotyledon V
            if phase == 1 {
                CotyledonPair()
                    .offset(y: -(soilThickness + stemHeight))
                    .transition(.scale.combined(with: .opacity))
            }

            // Phase 2: top leaves + top berry + one curving side branch with berry
            if phase == 2 {
                phase2Top
                phase2SideBranch
            }

            // Phase 3: alternating side branches with leaves and berries + top cluster
            if phase == 3 {
                phase3Branches
                phase3TopCluster
            }
        }
    }

    @ViewBuilder
    private var phase2Top: some View {
        // Two small leaves flanking the top of the stem — pulled down to match the berries
        Teardrop()
            .fill(Palette.stem)
            .frame(width: 10, height: 14)
            .rotationEffect(.degrees(-50))
            .offset(x: -8, y: -(soilThickness + stemHeight) + 4)
            .transition(.scale.combined(with: .opacity))
        Teardrop()
            .fill(Palette.stem)
            .frame(width: 10, height: 14)
            .rotationEffect(.degrees(50))
            .offset(x: 8, y: -(soilThickness + stemHeight) + 4)
            .transition(.scale.combined(with: .opacity))

        // One berry sitting on top — pulled down to hang from the stem tip
        Circle()
            .fill(Palette.physicalBerry)
            .frame(width: 12, height: 12)
            .offset(y: -(soilThickness + stemHeight + 3))
            .transition(.scale.combined(with: .opacity))
    }

    @ViewBuilder
    private var phase2SideBranch: some View {
        let baseY = -(soilThickness + stemHeight * 0.35)
        let length: CGFloat = 26
        // 60° clockwise rotation around bottom anchor lands the tip at (sin60·L, -cos60·L) from base.
        let tipX: CGFloat = 0.866 * length
        let tipY = baseY - 0.5 * length

        // Branch starts AT the stem (x = 0) and rotates outward
        Capsule()
            .fill(Palette.stem)
            .frame(width: 2, height: length)
            .rotationEffect(.degrees(60), anchor: .bottom)
            .offset(x: 0, y: baseY)
            .transition(.scale.combined(with: .opacity))

        // Berry hanging from the branch tip
        Circle()
            .fill(Palette.physicalBerry)
            .frame(width: 11, height: 11)
            .offset(x: tipX, y: tipY + 5)
            .transition(.scale.combined(with: .opacity))
    }

    @ViewBuilder
    private var phase3Branches: some View {
        // 5 alternating side branches at varying heights, each ending in a hanging berry
        berryBranch(side: 1, fraction: 0.28, length: 22, berrySize: 12)
        berryBranch(side: -1, fraction: 0.42, length: 26, berrySize: 14)
        berryBranch(side: 1, fraction: 0.55, length: 28, berrySize: 14)
        berryBranch(side: -1, fraction: 0.68, length: 24, berrySize: 12)
        berryBranch(side: 1, fraction: 0.80, length: 22, berrySize: 12)
    }

    /// One side branch with a berry at its tip. `side` is +1 (right) or -1 (left).
    /// Branch base sits on the stem (x = 0) and rotates 60° outward around its bottom anchor.
    /// The tip lands at (sin60°·L, -cos60°·L) ≈ (0.866·L, -0.5·L) from the base — berry is
    /// placed there explicitly so it hangs from the branch end with no floating gap.
    @ViewBuilder
    private func berryBranch(side: CGFloat, fraction: CGFloat, length: CGFloat, berrySize: CGFloat) -> some View {
        let baseY = -(soilThickness + stemHeight * fraction)
        let tipX = 0.866 * length * side
        let tipY = baseY - 0.5 * length

        Capsule()
            .fill(Palette.stem)
            .frame(width: 2, height: length)
            .rotationEffect(.degrees(60 * Double(side)), anchor: .bottom)
            .offset(x: 0, y: baseY)
            .transition(.scale.combined(with: .opacity))

        Circle()
            .fill(Palette.physicalBerry)
            .frame(width: berrySize, height: berrySize)
            .offset(x: tipX, y: tipY + 5)
            .transition(.scale.combined(with: .opacity))
    }

    @ViewBuilder
    private var phase3TopCluster: some View {
        let tip = -(soilThickness + stemHeight)

        // Side berries flanking the stem tip — pulled down to hang from the tip
        Circle()
            .fill(Palette.physicalBerry)
            .frame(width: 11, height: 11)
            .offset(x: -10, y: tip + 5)
            .transition(.scale.combined(with: .opacity))
        Circle()
            .fill(Palette.physicalBerry)
            .frame(width: 11, height: 11)
            .offset(x: 10, y: tip + 5)
            .transition(.scale.combined(with: .opacity))

        // Central top berry — sits above the side berries
        Circle()
            .fill(Palette.physicalBerry)
            .frame(width: 13, height: 13)
            .offset(y: tip + 1)
            .transition(.scale.combined(with: .opacity))

        // Two upper berries flanking the top
        Circle()
            .fill(Palette.physicalBerry)
            .frame(width: 10, height: 10)
            .offset(x: -5, y: tip - 5)
            .transition(.scale.combined(with: .opacity))
        Circle()
            .fill(Palette.physicalBerry)
            .frame(width: 10, height: 10)
            .offset(x: 5, y: tip - 5)
            .transition(.scale.combined(with: .opacity))
    }
}

// MARK: - Social plant (fiddlehead fern)

/// Sprout → stem with leaf pairs and a curling top → tall fiddlehead with stacked leaves and forward curl.
private struct SocialPlant: View {
    let phase: Int
    let soilThickness: CGFloat

    private var stemHeight: CGFloat {
        switch phase {
        case 0: return 0
        case 1: return 28
        case 2: return 130
        case 3: return 230
        default: return 0
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Main stem (slightly thinner than Mental/Physical to read as a fern)
            if phase >= 1 {
                Rectangle()
                    .fill(Palette.stem)
                    .frame(width: 4, height: stemHeight + soilThickness)
                    .transition(.scale.combined(with: .opacity))
            }

            // Phase 1: cotyledon V
            if phase == 1 {
                CotyledonPair()
                    .offset(y: -(soilThickness + stemHeight))
                    .transition(.scale.combined(with: .opacity))
            }

            // Phase 2: 2 pairs of opposite oval leaves + small fiddlehead-start curl at top
            if phase == 2 {
                fernLeafPair(fraction: 0.30, leafW: 14, leafH: 18)
                fernLeafPair(fraction: 0.65, leafW: 16, leafH: 20)

                // A single leaf curling forward at the top — beginning of a fiddlehead
                Ellipse()
                    .fill(Palette.stem)
                    .frame(width: 14, height: 18)
                    .rotationEffect(.degrees(105))
                    .offset(x: 7, y: -(soilThickness + stemHeight + 2))
                    .transition(.scale.combined(with: .opacity))
            }

            // Phase 3: 7 stacked leaf pairs along the stem (largest in the middle, tapering at both ends)
            if phase == 3 {
                fernLeafPair(fraction: 0.13, leafW: 22, leafH: 28)
                fernLeafPair(fraction: 0.27, leafW: 26, leafH: 32)
                fernLeafPair(fraction: 0.41, leafW: 28, leafH: 36)
                fernLeafPair(fraction: 0.55, leafW: 28, leafH: 36)
                fernLeafPair(fraction: 0.69, leafW: 26, leafH: 34)
                fernLeafPair(fraction: 0.82, leafW: 22, leafH: 28)
                fernLeafPair(fraction: 0.96, leafW: 18, leafH: 24)
            }
        }
    }

    /// A pair of opposite oval leaves on either side of the stem at a given fraction of stem height.
    @ViewBuilder
    private func fernLeafPair(fraction: CGFloat, leafW: CGFloat, leafH: CGFloat) -> some View {
        let baseY = -(soilThickness + stemHeight * fraction)

        Ellipse()
            .fill(Palette.stem)
            .frame(width: leafW, height: leafH)
            .rotationEffect(.degrees(-65))
            .offset(x: -leafW / 2 - 2, y: baseY)
            .transition(.scale.combined(with: .opacity))

        Ellipse()
            .fill(Palette.stem)
            .frame(width: leafW, height: leafH)
            .rotationEffect(.degrees(65))
            .offset(x: leafW / 2 + 2, y: baseY)
            .transition(.scale.combined(with: .opacity))
    }

}
