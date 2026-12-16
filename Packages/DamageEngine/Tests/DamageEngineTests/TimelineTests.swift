import Testing
@testable import DamageEngine

private func isClose(_ lhs: Double, _ rhs: Double, tolerance: Double = 1e-9) -> Bool {
    abs(lhs - rhs) <= tolerance * max(1, abs(rhs))
}

/// 240 RPM fires a shot every 0.25 s, so 8 rounds last 2 s; with a 1 s reload one magazine
/// cycle takes 3 s. All times are exact binary fractions.
private let steady = DamageInput(weaponClass: .assaultRifle, weaponDamage: 1000, rpm: 240, magazineSize: 8,
                                 reloadSeconds: 1)

private func modifier(
    _ effects: [Effect], ramp: StackRamp?, maxStacks: Int, stacks: Int? = nil, id: String = "ramping"
) -> ActiveModifier {
    let variant = ModifierVariant(id: "normal", label: "Normal", effects: effects, maxStacks: maxStacks, occupies: [])
    let definition = ModifierDefinition(
        id: id, name: id, kind: .gearTalent, summary: "", stackLabel: "stacks", defaultStacks: nil,
        variants: [variant], weaponClasses: nil, patch: "test", sourceIDs: [], confidence: .community, note: nil,
        combinesWith: nil, ramp: ramp
    )
    return ActiveModifier(definition: definition, variant: variant, stacks: stacks ?? maxStacks)
}

/// +10 % total weapon damage per stack: a body hit deals 1000 × (1 + 0.1 × stacks).
private func tenPercentPerStack(per trigger: StackRamp.Trigger, amount: Double = 1, maxStacks: Int) -> ActiveModifier {
    modifier([Effect(bucket: .totalWeaponDamage, value: 10)], ramp: StackRamp(per: trigger, amount: amount),
             maxStacks: maxStacks)
}

@Suite("DPS over time")
struct TimelineTests {
    @Test func withoutRampsEachSecondOfFireDealsBurstDPS() throws {
        let timeline = try DamageEngine.timeline(steady, target: .healthInCover)
        #expect(timeline.points.count == 30)
        // Seconds 1–2 fire 4 shots of 1000 each, second 3 is the reload.
        #expect(timeline.points.prefix(6).map(\.damage) == [4000, 4000, 0, 4000, 4000, 0])
        #expect(timeline.reloads.count == 10)
        for (index, reload) in timeline.reloads.enumerated() {
            #expect(reload.start == Double(3 * index + 2))
            #expect(reload.end == Double(3 * index + 3))
        }
        // 10 magazines of 8000 in 30 s
        #expect(timeline.points.last?.cumulativeDamage == 80000)
        #expect(isClose(timeline.sustainedDPS, 8000.0 / 3))
        #expect(timeline.rollingWindowSeconds == 3)
        // Since the first shot until the window is full, then over the last 3 s.
        #expect(timeline.points.prefix(3).map(\.rollingDPS) == [4000, 4000, 8000.0 / 3])
        for point in timeline.points.dropFirst(2) {
            #expect(isClose(point.rollingDPS, 8000.0 / 3))
        }
        #expect(timeline.rampingModifiers.isEmpty)
        #expect(timeline.stacksFullSeconds == 0)
        #expect(timeline.firstSecondHolding(0.95) == 1)
    }

    @Test(arguments: Target.allCases)
    func longRunAverageConvergesToSustainedDPS(_ target: Target) throws {
        // Paradox-like refills make the magazine fractional (30 / 0.88 shots).
        let refill = modifier([Effect(bucket: .magazineRefillChance, value: 0.5)], ramp: nil, maxStacks: 12)
        let stacking = modifier([Effect(bucket: .amplified, value: 2)], ramp: nil, maxStacks: 15, id: "plain")
        let modifiers = [refill, stacking]
        let report = try DamageEngine.evaluate(.example, modifiers: modifiers)
        let timeline = try DamageEngine.timeline(.example, modifiers: modifiers, target: target, seconds: 600)
        #expect(timeline.sustainedDPS == report[target].sustainedDPS)
        let last = try #require(timeline.points.last)
        #expect(isClose(last.cumulativeDamage / 600, report[target].sustainedDPS, tolerance: 0.01))
        #expect(isClose(last.rollingDPS, report[target].sustainedDPS, tolerance: 1e-6))
        #expect(isClose(timeline.points[0].rollingDPS, report[target].burstDPS))
    }

    @Test func reloadsStartWhenTheMagazineIsEmpty() throws {
        let report = try DamageEngine.evaluate(.example)
        let timeline = try DamageEngine.timeline(.example, target: .mixed)
        let cycle = report.timeToEmptySeconds + report.effectiveReloadSeconds
        #expect(timeline.reloads.count == Int(((30 - report.timeToEmptySeconds) / cycle).rounded(.up)))
        for (index, reload) in timeline.reloads.enumerated() {
            let start = Double(index) * cycle + report.timeToEmptySeconds
            #expect(isClose(reload.start, start))
            #expect(isClose(reload.end, min(start + report.effectiveReloadSeconds, 30)))
        }
        // 2.77 s of fire, then a reload until 4.94 s: second 4 lies inside it.
        #expect(timeline.points[3].damage == 0)
        for point in timeline.points where timeline.reloads.contains(where: {
            $0.start <= Double(point.second - 1) && Double(point.second) <= $0.end
        }) {
            #expect(point.damage == 0, "second \(point.second)")
        }
    }

    @Test func hitRampReachesItsCapAfterTheExpectedNumberOfShots() throws {
        let timeline = try DamageEngine.timeline(steady, modifiers: [tenPercentPerStack(per: .hit, maxStacks: 4)],
                                                 target: .healthInCover)
        // Shots 0–3 carry 0–3 stacks: 1000 + 1100 + 1200 + 1300. From shot 4 on: 1400 each.
        #expect(timeline.points.prefix(5).map(\.damage).map { $0.rounded() } == [4600, 5600, 0, 5600, 5600])
        #expect(timeline.stacksFullSeconds == 1)
        #expect(isClose(timeline.sustainedDPS, 8 * 1400 / 3.0))
        let rolling = timeline.points.prefix(4).map(\.rollingDPS)
        #expect(isClose(rolling[0], 4600))
        #expect(isClose(rolling[1], 10200 / 2.0))
        #expect(isClose(rolling[2], 10200 / 3.0))
        #expect(isClose(rolling[3], (15800 - 4600) / 3.0))
        // 3400 at 3 s is below 95 % of 3733; from 4 s on it holds.
        #expect(timeline.firstSecondHolding(0.95) == 4)
        #expect(timeline.rampingModifiers.map(\.id) == ["ramping"])
    }

    @Test func missesSlowHitRampsButNotShotRamps() throws {
        var input = steady
        input.accuracy = 50
        let perHit = try DamageEngine.timeline(input, modifiers: [tenPercentPerStack(per: .hit, maxStacks: 4)],
                                               target: .healthInCover)
        // Expected stacks 0, 0.5, 1, 1.5; half the shots hit: 0.5 × (1000 + 1050 + 1100 + 1150)
        #expect(isClose(perHit.points[0].damage, 2150))
        // 8 shots for 4 expected hits: full with the first shot after the first reload.
        #expect(perHit.stacksFullSeconds == 3)
        let perShot = try DamageEngine.timeline(input, modifiers: [tenPercentPerStack(per: .shot, maxStacks: 4)],
                                                target: .healthInCover)
        #expect(isClose(perShot.points[0].damage, 2300))
        #expect(perShot.stacksFullSeconds == 1)
    }

    @Test func critRampOnReloadSpeedShortensLaterReloads() throws {
        var input = steady
        input.critChance = 50
        let fastHands = modifier([Effect(bucket: .reloadSpeed, value: 12.5)], ramp: StackRamp(per: .crit, amount: 1),
                                 maxStacks: 8)
        let timeline = try DamageEngine.timeline(input, modifiers: [fastHands], target: .healthInCover)
        // First reload after 4 expected crits: 1 s / 1.5. Second after 8: 1 s / 2.
        #expect(isClose(timeline.reloads[0].start, 2))
        #expect(isClose(timeline.reloads[0].end, 2 + 1 / 1.5))
        #expect(isClose(timeline.reloads[1].start, 4 + 1 / 1.5))
        #expect(isClose(timeline.reloads[1].end, 4.5 + 1 / 1.5))
    }

    @Test func timeRampsCountFightTimeOrFiringTime() throws {
        let fightTime = try DamageEngine.timeline(steady, modifiers: [tenPercentPerStack(per: .second, maxStacks: 10)],
                                                  target: .healthInCover)
        let firingTime = try DamageEngine.timeline(
            steady, modifiers: [tenPercentPerStack(per: .firingSecond, maxStacks: 10)], target: .healthInCover
        )
        // Second 4 fires at 3, 3.25, 3.5, 3.75 s; after 2, 2.25, 2.5, 2.75 s of firing.
        #expect(isClose(fightTime.points[3].damage, 1000 * (4 + 0.1 * 13.5)))
        #expect(isClose(firingTime.points[3].damage, 1000 * (4 + 0.1 * 9.5)))
        #expect(fightTime.stacksFullSeconds == 10)
        // 10 s of firing: 5 magazines and 5 reloads.
        #expect(firingTime.stacksFullSeconds == 15)
    }

    @Test func reloadRampGainsAStackPerReload() throws {
        let pumpedUp = modifier([Effect(bucket: .weaponDamage, value: 10)], ramp: StackRamp(per: .reload, amount: 1),
                                maxStacks: 2)
        let timeline = try DamageEngine.timeline(steady, modifiers: [pumpedUp], target: .healthInCover)
        #expect(timeline.points.prefix(9).map(\.damage).map { $0.rounded() }
            == [4000, 4000, 0, 4400, 4400, 0, 4800, 4800, 0])
        #expect(timeline.stacksFullSeconds == 6)
    }

    @Test func reloadedHitRampPaysOutHitsOnTheNextReload() throws {
        var input = steady
        input.accuracy = 50
        let breakingPoint = modifier([Effect(bucket: .weaponDamage, value: 10)],
                                     ramp: StackRamp(per: .reloadedHit, amount: 1), maxStacks: 6)
        let timeline = try DamageEngine.timeline(input, modifiers: [breakingPoint], target: .healthInCover)
        // Each magazine lands 4 expected hits of 0.5 × 1000 × (1 + 0.1 × stacks), 4 shots per second.
        // Stacks: 0 in the first magazine, 4 after the first reload, min(6, 8) after the second.
        #expect(timeline.points.prefix(9).map(\.damage).map { $0.rounded() }
            == [2000, 2000, 0, 2800, 2800, 0, 3200, 3200, 0])
        #expect(timeline.stacksFullSeconds == 6)
    }

    @Test func mixedFightWeighsTheFixedTargets() throws {
        var input = DamageInput.example
        input.headshotRate = 20
        let modifiers = [tenPercentPerStack(per: .headshot, maxStacks: 5)]
        let mixed = try DamageEngine.timeline(input, modifiers: modifiers, target: .mixed)
        let weights: [(Target, Double)] = [
            (.armorInCover, 0.6 * 0.3), (.armorOutOfCover, 0.6 * 0.7),
            (.healthInCover, 0.4 * 0.3), (.healthOutOfCover, 0.4 * 0.7),
        ]
        var expected = [Double](repeating: 0, count: 30)
        for (target, weight) in weights {
            let fixed = try DamageEngine.timeline(input, modifiers: modifiers, target: target)
            #expect(fixed.reloads == mixed.reloads)
            for (index, point) in fixed.points.enumerated() {
                expected[index] += point.damage * weight
            }
        }
        for (point, value) in zip(mixed.points, expected) {
            #expect(isClose(point.damage, value))
        }
    }

    @Test func rampsWithoutSelectedStacksOrOnSingleStackVariantsAreIgnored() throws {
        let unselected = modifier([Effect(bucket: .amplified, value: 5)], ramp: StackRamp(per: .hit, amount: 1),
                                  maxStacks: 5, stacks: 0, id: "unselected")
        let single = modifier([Effect(bucket: .amplified, value: 5)], ramp: StackRamp(per: .hit, amount: 1),
                              maxStacks: 1, id: "single")
        let timeline = try DamageEngine.timeline(steady, modifiers: [unselected, single], target: .healthInCover)
        #expect(timeline.rampingModifiers.isEmpty)
        #expect(timeline.stacksFullSeconds == 0)
        #expect(isClose(timeline.points[0].damage, 4 * 1050))
    }

    @Test func stacksOutOfReachLeaveTheTimelineBelowSustained() throws {
        let timeline = try DamageEngine.timeline(steady, modifiers: [tenPercentPerStack(per: .hit, maxStacks: 1000)],
                                                 target: .healthInCover)
        #expect(timeline.stacksFullSeconds == nil)
        #expect(timeline.firstSecondHolding(0.95) == nil)
    }

    @Test func invalidInputIsRejected() {
        var input = steady
        input.weaponDamage = 0
        #expect(throws: TimelineError.invalidInput([InputIssue(field: .weaponDamage, problem: .mustBePositive)])) {
            try DamageEngine.timeline(input, target: .mixed)
        }
    }

    @Test func absurdRateOfFireIsRejected() {
        var input = steady
        input.rpm = 10_000_000
        input.magazineSize = 1_000_000
        #expect(throws: TimelineError.tooManySteps(limit: DamageTimeline.stepLimit)) {
            try DamageEngine.timeline(input, target: .mixed)
        }
    }
}
