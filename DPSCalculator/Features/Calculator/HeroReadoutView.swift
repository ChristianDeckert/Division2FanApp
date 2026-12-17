import DamageEngine
import SwiftUI

struct HeroReadoutView: View {
    @Environment(CalculatorStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var metricsLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Spacing.l))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Sustained DPS")
                .font(.hudCaption)
                .textCase(.uppercase)
                .tracking(2)
                .foregroundStyle(Color.hudTextSecondary)

            if let report = store.report {
                let result = report[store.selectedTarget]
                Text(result.sustainedDPS.damageText)
                    .hudHeroNumber()
                    .foregroundStyle(Color.shdOrange)
                    .contentTransition(reduceMotion ? .identity : .numericText(value: result.sustainedDPS))
                    .animation(reduceMotion ? nil : .snappy, value: result.sustainedDPS)

                metricsLayout {
                    HeroMetric(title: "Burst DPS", value: result.burstDPS)
                    HeroMetric(title: "Average hit", value: result.averageHit)
                }

                Label {
                    Text(store.selectedTarget.title)
                } icon: {
                    Image(systemName: store.selectedTarget.systemImage)
                        .foregroundStyle(store.selectedTarget.accent)
                }
                .font(.hudLabel)
                .foregroundStyle(Color.hudTextPrimary)

                if report.critChanceIsCapped {
                    Label {
                        Text("Crit chance capped at \(Int(report.critChanceCap))\u{00A0}% (you have \(Int(report.uncappedCritChance))\u{00A0}%)")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                    }
                    .font(.hudCaption)
                    .foregroundStyle(Color.hudWarning)
                }
            } else {
                Text("Check your inputs")
                    .font(.hudTitle)
                    .foregroundStyle(Color.hudWarning)
                Text("\(store.issues.count) values need fixing below.")
                    .font(.hudLabel)
                    .foregroundStyle(Color.hudTextPrimary)
            }
        }
        .hudPanel(padding: Theme.Spacing.l)
        .overlay(HUDBrackets().padding(Theme.Spacing.xxs))
        .accessibilityElement(children: .combine)
    }
}

private struct HeroMetric: View {
    let title: LocalizedStringResource
    let value: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.hudCaption)
                .textCase(.uppercase)
                .foregroundStyle(Color.hudTextSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(value.damageText)
                .font(.hudValue)
                .foregroundStyle(Color.hudTextPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}
