import DamageEngine
import SwiftUI

struct ShotBreakdownView: View {
    let result: TargetResult
    let magazineSize: Double
    let timeToEmptySeconds: Double
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var cells: [(title: LocalizedStringResource, value: Double)] {
        [("Body", result.body), ("Crit body", result.critBody), ("Head", result.head), ("Crit head", result.critHead)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Damage per hit")
                .font(.hudCaption)
                .textCase(.uppercase)
                .tracking(2)
                .foregroundStyle(Color.hudTextSecondary)
            let maximum = max(cells.map(\.value).max() ?? 1, 1)
            let columns = dynamicTypeSize.isAccessibilitySize
                ? [GridItem(.flexible())]
                : [GridItem(.flexible(), spacing: Theme.Spacing.m), GridItem(.flexible())]
            LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Spacing.m) {
                ForEach(cells.indices, id: \.self) { index in
                    HitCell(title: cells[index].title, value: cells[index].value, fraction: cells[index].value / maximum)
                }
            }
            Divider().overlay(Color.hudHairline)
            LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Spacing.m) {
                MagazineCell(title: "Full magazine (\(magazineSize.roundsText) rounds)",
                             value: result.magazineDamage.damageText)
                MagazineCell(title: "Time to empty", value: timeToEmptySeconds.secondsText)
            }
        }
        .hudPanel()
    }
}

private struct MagazineCell: View {
    let title: LocalizedStringResource
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(.hudLabel)
                .foregroundStyle(Color.hudTextSecondary)
            Text(value)
                .font(.hudValue)
                .foregroundStyle(Color.hudTextPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct HitCell: View {
    let title: LocalizedStringResource
    let value: Double
    let fraction: Double

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(.hudLabel)
                .foregroundStyle(Color.hudTextSecondary)
            Text(value.damageText)
                .font(.hudValue)
                .foregroundStyle(Color.hudTextPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12))
                    Capsule().fill(Color.shdOrange).frame(width: proxy.size.width * fraction)
                }
            }
            .frame(height: 4)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

struct DamageBreakdownView: View {
    let steps: [BreakdownStep]
    let averageHit: Double
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            DisclosureHeader(title: "Why this number", isExpanded: $isExpanded)
            if isExpanded {
                ForEach(steps.filter { $0.kind == .weaponDamage || abs($0.value - 1) > 0.0005 }) { step in
                    HStack(alignment: .firstTextBaseline) {
                        Text(step.kind.title)
                            .font(.hudLabel)
                            .foregroundStyle(Color.hudTextPrimary)
                        Spacer(minLength: Theme.Spacing.s)
                        Text(step.kind == .weaponDamage ? step.value.damageText : step.value.multiplierText)
                            .font(.hudSmallValue)
                            .foregroundStyle(step.kind == .weaponDamage ? Color.hudTextPrimary : Color.shdOrange)
                    }
                    .accessibilityElement(children: .combine)
                }
                Divider().overlay(Color.hudHairline)
                HStack {
                    Text("Average hit")
                        .font(.hudLabel)
                        .foregroundStyle(Color.hudTextPrimary)
                    Spacer()
                    Text(averageHit.damageText)
                        .font(.hudSmallValue)
                        .foregroundStyle(Color.hudTextPrimary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .hudPanel()
    }
}

struct TargetMatrixView: View {
    let report: DamageReport
    @Environment(CalculatorStore.self) private var store
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            DisclosureHeader(title: "All targets", isExpanded: $isExpanded)
            if isExpanded {
                ForEach(Target.allCases) { target in
                    Button {
                        store.selectedTarget = target
                    } label: {
                        HStack(spacing: Theme.Spacing.s) {
                            Image(systemName: target.systemImage)
                                .foregroundStyle(target.accent)
                                .frame(width: 24)
                            Text(target.title)
                                .font(.hudLabel)
                                .foregroundStyle(Color.hudTextPrimary)
                            Spacer(minLength: Theme.Spacing.xs)
                            Text(report[target].sustainedDPS.damageText)
                                .font(.hudSmallValue)
                                .foregroundStyle(target == store.selectedTarget ? Color.shdOrange : Color.hudTextPrimary)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(target == store.selectedTarget ? .isSelected : [])
                }
            }
        }
        .hudPanel()
    }
}

struct DisclosureHeader: View {
    let title: LocalizedStringResource
    @Binding var isExpanded: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) { isExpanded.toggle() }
        } label: {
            HStack {
                Text(title)
                    .font(.hudHeadline)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.hudTextPrimary)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.body.weight(.bold))
                    .foregroundStyle(Color.shdOrange)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
    }
}
