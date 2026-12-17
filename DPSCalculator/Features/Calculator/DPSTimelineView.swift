import Accessibility
import Charts
import DamageEngine
import SwiftUI

/// Collapsible "DPS over time" panel: expected damage of nonstop fire, with reloads and stacking
/// bonuses building up.
struct DPSTimelineView: View {
    static let durations = [15, DamageTimeline.defaultSeconds, 60]

    @Environment(CalculatorStore.self) private var store
    @State private var isExpanded = false
    @State private var seconds = DamageTimeline.defaultSeconds

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            DisclosureHeader(title: "DPS over time", isExpanded: $isExpanded)
                .accessibilityIdentifier("dpsOverTime")
            if isExpanded {
                Text("Expected damage of nonstop fire at the selected target. The line averages one magazine and its reload.")
                    .font(.hudCaption)
                    .foregroundStyle(Color.hudTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Theme.Spacing.xs) {
                    ForEach(Self.durations, id: \.self) { duration in
                        HUDChip(title: "\(duration)\u{00A0}s", isSelected: duration == seconds) {
                            seconds = duration
                        }
                    }
                }
                switch store.timeline(seconds: seconds) {
                case let .success(timeline):
                    TimelineContent(timeline: timeline)
                case let .failure(error):
                    Label {
                        Text(error.message)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Color.hudWarning)
                    }
                    .font(.hudLabel)
                    .foregroundStyle(Color.hudTextPrimary)
                }
            }
        }
        .hudPanel()
    }
}

private struct TimelineContent: View {
    let timeline: DamageTimeline
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var chartHeight: CGFloat = 220
    @State private var selectedTime: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(timeline.summary)
                .font(.hudLabel)
                .foregroundStyle(Color.hudTextPrimary)
                .fixedSize(horizontal: false, vertical: true)
            TimelineChart(timeline: timeline, selectedTime: $selectedTime)
                .frame(height: min(chartHeight, 360))
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: timeline)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("DPS over time chart"))
                .accessibilityValue(Text(timeline.summary))
                .accessibilityChartDescriptor(TimelineChartDescriptor(timeline: timeline))
                .accessibilityIdentifier("dpsOverTimeChart")
            TimelineLegend()
            if !timeline.rampingModifiers.isEmpty {
                Text("Builds up from 0 stacks: \(timeline.rampingModifiers.map(\.name).formatted(.list(type: .and)))")
                    .font(.hudCaption)
                    .foregroundStyle(Color.hudTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider().overlay(Color.hudHairline)
            let columns = dynamicTypeSize.isAccessibilitySize
                ? [GridItem(.flexible())]
                : [GridItem(.flexible(), spacing: Theme.Spacing.m), GridItem(.flexible())]
            LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Spacing.m) {
                TimelineStat(title: "Damage in \(timeline.seconds)\u{00A0}s",
                             value: timeline.totalDamage.damageText)
                if !timeline.rampingModifiers.isEmpty {
                    TimelineStat(title: "Full stacks after", value: timeline.stacksFullText)
                }
            }
        }
    }
}

private struct TimelineChart: View {
    let timeline: DamageTimeline
    @Binding var selectedTime: Double?

    /// Per-second damage as a step that starts at 0 s: second `n` covers `n − 1` to `n`.
    private var steps: [(time: Double, damage: Double)] {
        [(0, 0)] + timeline.points.map { (Double($0.second), $0.damage) }
    }

    private var yMaximum: Double {
        max(timeline.peakDPS, timeline.sustainedDPS, 1) * 1.15
    }

    private var selectedPoint: DamageTimeline.Point? {
        guard let selectedTime else { return nil }
        let second = min(max(Int(selectedTime.rounded(.up)), 1), timeline.seconds)
        return timeline.points[second - 1]
    }

    var body: some View {
        Chart {
            ForEach(timeline.reloads, id: \.self) { reload in
                RectangleMark(xStart: .value(PlotKey.time, reload.start), xEnd: .value(PlotKey.time, reload.end))
                    .foregroundStyle(TimelineStyle.reload)
            }
            ForEach(steps, id: \.time) { step in
                AreaMark(x: .value(PlotKey.time, step.time), y: .value(PlotKey.damage, step.damage))
                    .interpolationMethod(.stepStart)
                    .foregroundStyle(TimelineStyle.perSecond)
            }
            ForEach(timeline.points) { point in
                LineMark(x: .value(PlotKey.time, Double(point.second)), y: .value(PlotKey.damage, point.rollingDPS),
                         series: .value(PlotKey.series, PlotKey.rolling))
                    .foregroundStyle(Color.shdOrange)
                    .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            RuleMark(y: .value(PlotKey.damage, timeline.sustainedDPS))
                .foregroundStyle(Color.hudTextSecondary)
                .lineStyle(TimelineStyle.sustained)
            if let point = selectedPoint {
                RuleMark(x: .value(PlotKey.time, Double(point.second)))
                    .foregroundStyle(Color.hudTextPrimary.opacity(0.6))
                    .annotation(position: .top, spacing: 0,
                                overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))) {
                        SelectionCallout(point: point)
                    }
            }
        }
        .chartXScale(domain: 0...Double(timeline.seconds))
        .chartYScale(domain: 0...yMaximum)
        .chartXSelection(value: $selectedTime)
        .chartXAxis {
            AxisMarks(values: .stride(by: timeline.seconds > 30 ? 10 : 5)) { value in
                AxisGridLine(stroke: TimelineStyle.gridStroke).foregroundStyle(TimelineStyle.grid)
                AxisTick(stroke: TimelineStyle.gridStroke).foregroundStyle(TimelineStyle.grid)
                AxisValueLabel {
                    if let seconds = value.as(Double.self) {
                        Text(seconds, format: .number.precision(.fractionLength(0)))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Color.hudTextSecondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: TimelineStyle.gridStroke).foregroundStyle(TimelineStyle.grid)
                AxisValueLabel {
                    if let damage = value.as(Double.self) {
                        Text(damage.compactDamageText)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Color.hudTextSecondary)
                    }
                }
            }
        }
        .chartXAxisLabel(position: .bottom, alignment: .center) {
            Text("Seconds")
                .font(.hudCaption)
                .foregroundStyle(Color.hudTextSecondary)
        }
        .chartYAxisLabel(position: .top, alignment: .leading) {
            Text("DPS")
                .font(.hudCaption)
                .foregroundStyle(Color.hudTextSecondary)
        }
    }
}

/// Plot value names. The chart is one accessibility element with an audio graph, so these are
/// never read out and stay untranslated.
private enum PlotKey {
    static let time = "time"
    static let damage = "damage"
    static let series = "series"
    static let rolling = "rolling"
}

private enum TimelineStyle {
    // Hue and lightness keep the bars, the reload bands and the orange line apart, also with
    // color-vision deficiencies. The bands are darker so the damage stays in front.
    static let perSecond = RGBColor(hex: 0x7C73C9).color
    static let reload = RGBColor(hex: 0x134F3C).color
    static let grid = Color.white.opacity(0.14)
    static let gridStroke = StrokeStyle(lineWidth: 0.5)
    static let sustained = StrokeStyle(lineWidth: 1, dash: [4, 3])
}

private struct SelectionCallout: View {
    let point: DamageTimeline.Point

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text("After \(point.second)\u{00A0}s")
                .font(.hudCaption)
                .foregroundStyle(Color.hudTextSecondary)
            Grid(alignment: .leading, horizontalSpacing: Theme.Spacing.s, verticalSpacing: Theme.Spacing.xxs) {
                row(TimelineSeries.rollingDPS, value: point.rollingDPS)
                row("This second", value: point.damage)
            }
        }
        .padding(Theme.Spacing.xs)
        .background(Color.hudPanel, in: RoundedRectangle(cornerRadius: Theme.chipRadius))
        .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius).stroke(Color.hudHairline, lineWidth: 1))
    }

    private func row(_ title: LocalizedStringResource, value: Double) -> some View {
        GridRow(alignment: .firstTextBaseline) {
            Text(title)
                .font(.hudCaption)
                .foregroundStyle(Color.hudTextSecondary)
            Text(value.damageText)
                .font(.hudSmallValue)
                .foregroundStyle(Color.hudTextPrimary)
                .gridColumnAlignment(.trailing)
        }
    }
}

private struct TimelineLegend: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let columns = dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible(), alignment: .leading)]
            : [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)]
        LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Spacing.xs) {
            LegendItem(title: TimelineSeries.rollingDPS) {
                Capsule().fill(Color.shdOrange).frame(width: 16, height: 3)
            }
            LegendItem(title: TimelineSeries.perSecond) {
                RoundedRectangle(cornerRadius: 2).fill(TimelineStyle.perSecond).frame(width: 16, height: 10)
            }
            LegendItem(title: TimelineSeries.sustained) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 1))
                    path.addLine(to: CGPoint(x: 16, y: 1))
                }
                .stroke(Color.hudTextSecondary, style: TimelineStyle.sustained)
                .frame(width: 16, height: 2)
            }
            LegendItem(title: TimelineSeries.reload) {
                RoundedRectangle(cornerRadius: 2).fill(TimelineStyle.reload).frame(width: 16, height: 10)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct LegendItem<Swatch: View>: View {
    let title: LocalizedStringResource
    @ViewBuilder var swatch: Swatch

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            swatch
                .frame(width: 16)
                .accessibilityHidden(true)
            Text(title)
                .font(.hudCaption)
                .foregroundStyle(Color.hudTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct TimelineStat: View {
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

private enum TimelineSeries {
    static let rollingDPS: LocalizedStringResource = "Rolling DPS"
    static let perSecond: LocalizedStringResource = "Damage in each second"
    static let sustained: LocalizedStringResource = "Sustained DPS"
    static let reload: LocalizedStringResource = "Reload"
}

/// The audio graph VoiceOver offers for the chart.
private struct TimelineChartDescriptor: AXChartDescriptorRepresentable {
    let timeline: DamageTimeline

    func makeChartDescriptor() -> AXChartDescriptor {
        let xAxis = AXNumericDataAxisDescriptor(
            title: String(localized: "Seconds"),
            range: 0...Double(timeline.seconds),
            gridlinePositions: []
        ) { value in
            String(localized: "\(Int(value.rounded()))\u{00A0}s")
        }
        let yAxis = AXNumericDataAxisDescriptor(
            title: String(localized: "DPS"),
            range: 0...max(timeline.peakDPS, timeline.sustainedDPS, 1),
            gridlinePositions: [timeline.sustainedDPS]
        ) { value in
            value.damageText
        }
        let rolling = AXDataSeriesDescriptor(
            name: String(localized: TimelineSeries.rollingDPS),
            isContinuous: true,
            dataPoints: timeline.points.map { AXDataPoint(x: Double($0.second), y: $0.rollingDPS) }
        )
        let perSecond = AXDataSeriesDescriptor(
            name: String(localized: TimelineSeries.perSecond),
            isContinuous: true,
            dataPoints: timeline.points.map { AXDataPoint(x: Double($0.second), y: $0.damage) }
        )
        return AXChartDescriptor(
            title: String(localized: "DPS over time"),
            summary: String(localized: timeline.summary),
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [rolling, perSecond]
        )
    }
}

extension DamageTimeline {
    static let summaryFraction = 0.95

    var summary: LocalizedStringResource {
        if rampingModifiers.isEmpty {
            return "No stacks to build up: full damage from the first shot."
        }
        if let second = firstSecondHolding(Self.summaryFraction) {
            return "Reaches 95\u{00A0}% of sustained DPS after \(second)\u{00A0}s."
        }
        return "Stays below 95\u{00A0}% of sustained DPS for all \(seconds)\u{00A0}s."
    }

    var stacksFullText: String {
        guard let stacksFullSeconds else {
            return String(localized: "Not within \(seconds)\u{00A0}s")
        }
        return stacksFullSeconds.secondsText
    }
}

extension TimelineError {
    var message: LocalizedStringResource {
        switch self {
        case .invalidInput: "Fix the inputs above to see DPS over time."
        case let .tooManySteps(limit): "Too many shots to chart: more than \(limit) shots and reloads."
        }
    }
}

private extension Double {
    var compactDamageText: String {
        formatted(.number.notation(.compactName).precision(.significantDigits(1...3)))
    }
}
