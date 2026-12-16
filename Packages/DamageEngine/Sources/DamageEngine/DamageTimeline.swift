import Foundation

/// Expected damage over time while firing continuously at one target: magazines at the effective
/// rate of fire, a reload after each one, and stacking modifiers building up from zero where the
/// catalog gives them a `StackRamp`.
///
/// Every value is an expected value, like the rest of the engine: a shot deals
/// `accuracy × averageHit`, and a ramp counts expected hits, crits and headshots, so stacks can be
/// fractional. A shot's damage is spread evenly over its firing interval, which makes a second
/// of firing deal burst DPS and the long-run average equal sustained DPS.
public struct DamageTimeline: Sendable, Hashable {
    public static let defaultSeconds = 30
    /// The most shots and reloads one timeline simulates. Real guns stay far below it; an absurd
    /// rate of fire would otherwise stall the caller.
    public static let stepLimit = 20_000

    public struct Point: Sendable, Hashable, Identifiable {
        /// The end of the second this point covers: second 1 covers 0–1 s.
        public let second: Int
        /// Damage dealt during this second.
        public let damage: Double
        /// Damage per second over the last `rollingWindowSeconds`, or since the first shot while
        /// the fight is shorter than that.
        public let rollingDPS: Double
        /// Damage dealt since the first shot.
        public let cumulativeDamage: Double

        public var id: Int { second }
    }

    public struct Reload: Sendable, Hashable {
        public let start: Double
        /// Cut off at the end of the timeline.
        public let end: Double
    }

    public let target: Target
    public let seconds: Int
    public let points: [Point]
    public let reloads: [Reload]
    /// Sustained DPS with every modifier at its selected stacks, as in `DamageReport`.
    public let sustainedDPS: Double
    /// One magazine cycle (time to empty + reload) at the selected stacks. Once the stacks are
    /// full, the rolling DPS over this window equals `sustainedDPS`.
    public let rollingWindowSeconds: Double
    /// Modifiers that start at zero stacks and build up.
    public let rampingModifiers: [ModifierDefinition]
    /// Start of the first shot with every ramping modifier at its selected stacks; 0 without
    /// ramps, `nil` when the stacks are not full within `seconds`.
    public let stacksFullSeconds: Double?

    /// Damage dealt over all `seconds`.
    public var totalDamage: Double { points[points.count - 1].cumulativeDamage }

    /// The highest per-second damage or rolling DPS, for scaling a chart.
    public var peakDPS: Double { points.map { max($0.damage, $0.rollingDPS) }.reduce(0, max) }

    /// The second from which the rolling DPS stays at or above `fraction` of `sustainedDPS` until
    /// the end; `nil` when it is still below at the end.
    public func firstSecondHolding(_ fraction: Double) -> Int? {
        let threshold = fraction * sustainedDPS
        guard let last = points.last, last.rollingDPS >= threshold else { return nil }
        let lastBelow = points.last { $0.rollingDPS < threshold }
        return (lastBelow?.second ?? 0) + 1
    }
}

public enum TimelineError: Error, Hashable, Sendable {
    case invalidInput([InputIssue])
    /// The fight needs more than `DamageTimeline.stepLimit` shots and reloads.
    case tooManySteps(limit: Int)
}

extension DamageEngine {
    public static func timeline(
        _ input: DamageInput,
        modifiers: [ActiveModifier] = [],
        options: ModelOptions = ModelOptions(),
        target: Target,
        seconds: Int = DamageTimeline.defaultSeconds
    ) throws(TimelineError) -> DamageTimeline {
        precondition(seconds > 0, "A timeline needs at least one second")
        let issues = input.issues
        guard issues.isEmpty else { throw .invalidInput(issues) }
        var simulation = TimelineSimulation(input: input, modifiers: modifiers, options: options, target: target,
                                            end: Double(seconds))
        try simulation.run()
        return simulation.timeline(seconds: seconds)
    }
}

private struct Shot {
    let start: Double
    let end: Double
    let damage: Double
}

/// The evaluation at one set of stacks, kept while the stacks do not change.
private struct StackState {
    let stacks: [Double]
    let evaluation: Evaluation
    let averageHit: Double
}

/// Expected number of each `StackRamp.Trigger` so far.
private struct TriggerCounts {
    var shots = 0.0
    var hits = 0.0
    var crits = 0.0
    var headshots = 0.0
    var reloads = 0.0
    var reloadedHits = 0.0
    var time = 0.0
    var firingTime = 0.0

    subscript(trigger: StackRamp.Trigger) -> Double {
        switch trigger {
        case .shot: shots
        case .hit: hits
        case .crit: crits
        case .headshot: headshots
        case .reload: reloads
        case .reloadedHit: reloadedHits
        case .second: time
        case .firingSecond: firingTime
        }
    }
}

private struct TimelineSimulation {
    let input: DamageInput
    let modifiers: [ActiveModifier]
    let options: ModelOptions
    let target: Target
    let end: Double
    /// Parallel to `modifiers`; `nil` where the selected stacks apply from the first shot.
    let ramps: [StackRamp?]

    private var counts = TriggerCounts()
    private var steps = 0
    private var shots: [Shot] = []
    private var reloads: [DamageTimeline.Reload] = []
    private var stacksFullTime: Double?
    private var cache: StackState?

    init(input: DamageInput, modifiers: [ActiveModifier], options: ModelOptions, target: Target, end: Double) {
        self.input = input
        self.modifiers = modifiers
        self.options = options
        self.target = target
        self.end = end
        ramps = modifiers.map { $0.variant.isStacking && $0.stacks > 0 ? $0.definition.ramp : nil }
    }

    private var currentStacks: [Double] {
        zip(modifiers, ramps).map { modifier, ramp in
            let selected = Double(modifier.stacks)
            guard let ramp else { return selected }
            return min(selected, ramp.amount * counts[ramp.per])
        }
    }

    private mutating func state() -> StackState {
        let stacks = currentStacks
        if let cache, cache.stacks == stacks {
            return cache
        }
        let evaluation = Evaluation(input: input, modifiers: modifiers, options: options, stacks: stacks)
        let state = StackState(stacks: stacks, evaluation: evaluation, averageHit: evaluation.averageHit(on: target))
        cache = state
        return state
    }

    mutating func run() throws(TimelineError) {
        while counts.time < end {
            // The magazine size is fixed when the magazine is loaded.
            var remaining = state().evaluation.magazineSize
            while remaining > 0, counts.time < end {
                let weight = min(1, remaining)
                try fire(weight: weight)
                remaining -= weight
            }
            guard counts.time < end else { return }
            try reload()
        }
    }

    /// Fires one shot, or the fraction `weight` of one for the rest of a fractional magazine.
    private mutating func fire(weight: Double) throws(TimelineError) {
        try countStep()
        if stacksFullTime == nil, zip(currentStacks, modifiers).allSatisfy({ $0 >= Double($1.stacks) }) {
            stacksFullTime = counts.time
        }
        let state = state()
        let evaluation = state.evaluation
        let duration = weight * 60 / evaluation.rpm
        let hits = weight * evaluation.accuracy
        shots.append(Shot(start: counts.time, end: counts.time + duration, damage: hits * state.averageHit))
        counts.shots += weight
        counts.hits += hits
        counts.crits += hits * evaluation.critChance
        counts.headshots += hits * evaluation.headshotRate
        counts.time += duration
        counts.firingTime += duration
    }

    private mutating func reload() throws(TimelineError) {
        try countStep()
        let duration = state().evaluation.reloadSeconds
        // A gun without a reload (Bullet King) keeps firing and never triggers reload stacks.
        guard duration > 0 else { return }
        reloads.append(DamageTimeline.Reload(start: counts.time, end: min(counts.time + duration, end)))
        counts.time += duration
        counts.reloads += 1
        counts.reloadedHits = counts.hits
    }

    private mutating func countStep() throws(TimelineError) {
        steps += 1
        if steps > DamageTimeline.stepLimit {
            throw .tooManySteps(limit: DamageTimeline.stepLimit)
        }
    }

    /// Damage dealt before `time`, with each shot spread over its firing interval.
    private func cumulativeDamage(at time: Double) -> Double {
        var total = 0.0
        for shot in shots {
            guard shot.start < time else { break }
            total += shot.end <= time ? shot.damage : shot.damage * (time - shot.start) / (shot.end - shot.start)
        }
        return total
    }

    func timeline(seconds: Int) -> DamageTimeline {
        let full = Evaluation(input: input, modifiers: modifiers, options: options)
        let window = full.timeToEmptySeconds + full.reloadSeconds
        var points: [DamageTimeline.Point] = []
        var previous = 0.0
        for second in 1...seconds {
            let time = Double(second)
            let cumulative = cumulativeDamage(at: time)
            let rolling = time < window
                ? cumulative / time
                : (cumulative - cumulativeDamage(at: time - window)) / window
            points.append(DamageTimeline.Point(second: second, damage: cumulative - previous, rollingDPS: rolling,
                                               cumulativeDamage: cumulative))
            previous = cumulative
        }
        return DamageTimeline(
            target: target,
            seconds: seconds,
            points: points,
            reloads: reloads,
            sustainedDPS: full.report()[target].sustainedDPS,
            rollingWindowSeconds: window,
            rampingModifiers: zip(modifiers, ramps).compactMap { $1 == nil ? nil : $0.definition },
            stacksFullSeconds: stacksFullTime
        )
    }
}
