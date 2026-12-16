import Foundation

/// Weapon damage model (community consensus, TU8 through Y8S3):
///
///     hit = weaponDamage
///         × (100 + WD_card + WD_conditional) / (100 + WD_card)
///         × (1 + TWD)
///         × Π (1 + amplifier_i)
///         × (1 + CHD·crit + HSD·headshot)
///         × (1 + (armor ? DtA : DtH))
///         × (1 + DtTOC·outOfCover)
///
/// Averages weight the four crit/headshot combinations by the capped crit chance and the
/// headshot rate, so conditional effects (e.g. headshot-only amplifiers) stay exact. Accuracy
/// scales DPS and magazine damage; overdrive event bonuses count like unconditional effects.
public enum DamageEngine {
    public static func evaluate(
        _ input: DamageInput,
        modifiers: [ActiveModifier] = [],
        options: ModelOptions = ModelOptions()
    ) throws(InvalidInputError) -> DamageReport {
        let issues = input.issues
        guard issues.isEmpty else { throw InvalidInputError(issues: issues) }
        return Evaluation(input: input, modifiers: modifiers, options: options).report()
    }
}

private struct Hit {
    let isCrit: Bool
    let isHeadshot: Bool
    let layer: Layer
    let isOutOfCover: Bool

    func satisfies(_ condition: HitCondition) -> Bool {
        switch condition {
        case .always: true
        case .headshotOnly: isHeadshot
        case .vsArmor: layer == .armor
        case .vsHealth: layer == .health
        case .outOfCoverOnly: isOutOfCover
        }
    }
}

struct Evaluation {
    let input: DamageInput
    let modifiers: [ActiveModifier]
    let options: ModelOptions
    /// Stacks of each modifier, in the order of `modifiers`.
    let stacks: [Double]

    /// Evaluates with `stacks` in place of the selected stacks (`nil` keeps the selected ones).
    init(input: DamageInput, modifiers: [ActiveModifier], options: ModelOptions, stacks: [Double]? = nil) {
        self.input = input
        self.modifiers = modifiers
        self.options = options
        self.stacks = stacks ?? modifiers.map { Double($0.stacks) }
        precondition(self.stacks.count == modifiers.count, "One stack count per modifier")
    }

    private func effectValues(_ bucket: Bucket, where include: (HitCondition) -> Bool) -> [Double] {
        let fromModifiers = zip(modifiers, stacks).flatMap { modifier, stacks in
            modifier.variant.effects
                .filter { $0.bucket == bucket && include($0.condition) }
                .map { modifier.value(of: $0, stacks: stacks) }
        }
        let fromEvent = options.overdrive.bonuses.filter { $0.key == bucket && include(.always) }.map(\.value)
        return fromModifiers + fromEvent
    }

    private func sum(_ bucket: Bucket, for hit: Hit) -> Double {
        effectValues(bucket, where: hit.satisfies).reduce(0, +)
    }

    private func alwaysSum(_ bucket: Bucket) -> Double {
        effectValues(bucket, where: { $0 == .always }).reduce(0, +)
    }

    private func weaponFactors(conditionalWD: Double, twd: Double) -> (weapon: Double, total: Double) {
        let card = input.weaponDamageBonusOnCard
        if options.totalWeaponDamageIsSeparateMultiplier {
            return ((100 + card + conditionalWD) / (100 + card), 1 + twd / 100)
        }
        return ((100 + card + conditionalWD + twd) / (100 + card), 1)
    }

    private func amplifiedFactor(_ amplifiers: [Double]) -> Double {
        amplifiers.reduce(1 + input.amplifiedDamage / 100) { $0 * (1 + $1 / 100) }
    }

    private func damage(of hit: Hit) -> Double {
        let factors = weaponFactors(
            conditionalWD: sum(.weaponDamage, for: hit),
            twd: input.totalWeaponDamage + sum(.totalWeaponDamage, for: hit)
        )
        let amplified = amplifiedFactor(effectValues(.amplified, where: hit.satisfies))
        let critDamage = input.critDamage + sum(.critDamage, for: hit)
        let headshotDamage = input.headshotDamage + sum(.headshotDamage, for: hit)
        let precision = 1 + (hit.isCrit ? critDamage : 0) / 100 + (hit.isHeadshot ? headshotDamage : 0) / 100
        let layer = switch hit.layer {
        case .armor: 1 + (input.damageToArmor + sum(.damageToArmor, for: hit)) / 100
        case .health: 1 + (input.damageToHealth + sum(.damageToHealth, for: hit)) / 100
        }
        let cover = hit.isOutOfCover
            ? 1 + (input.damageToTargetOutOfCover + sum(.damageToTargetOutOfCover, for: hit)) / 100
            : 1
        return input.weaponDamage * factors.weapon * factors.total * amplified * precision * layer * cover
    }

    var uncappedCritChance: Double { input.critChance + alwaysSum(.critChance) }
    var critChance: Double { min(uncappedCritChance, options.critChanceCap) / 100 }
    var headshotRate: Double { input.headshotRate / 100 }
    var accuracy: Double { input.accuracy / 100 }
    var rpm: Double { input.rpm * (1 + alwaysSum(.rateOfFire) / 100) }

    /// Average number of shots per magazine. A refill puts two rounds back, so each shot uses
    /// `1 − 2·p` rounds on average.
    var magazineSize: Double {
        let roundsUsedPerShot = 1 - 2 * alwaysSum(.magazineRefillChance) / 100
        // CatalogTests keeps every refill source together below 50 %; at 50 % the magazine never empties.
        precondition(roundsUsedPerShot > 0, "Magazine refill chance must stay below 50 %")
        return input.magazineSize * (1 + alwaysSum(.magazineSize) / 100) / roundsUsedPerShot
    }

    var reloadSeconds: Double {
        input.reloadSeconds / (1 + alwaysSum(.reloadSpeed) / 100)
    }

    var timeToEmptySeconds: Double { magazineSize * 60 / rpm }

    func result(layer: Layer, isOutOfCover: Bool) -> TargetResult {
        func hit(crit: Bool, head: Bool) -> Double {
            damage(of: Hit(isCrit: crit, isHeadshot: head, layer: layer, isOutOfCover: isOutOfCover))
        }
        let body = hit(crit: false, head: false)
        let critBody = hit(crit: true, head: false)
        let head = hit(crit: false, head: true)
        let critHead = hit(crit: true, head: true)
        let c = critChance
        let h = headshotRate
        let average = (1 - c) * (1 - h) * body + c * (1 - h) * critBody + (1 - c) * h * head + c * h * critHead
        let burst = average * accuracy * rpm / 60
        let magazineDamage = magazineSize * average * accuracy
        let sustained = magazineDamage / (timeToEmptySeconds + reloadSeconds)
        return TargetResult(body: body, critBody: critBody, head: head, critHead: critHead, averageHit: average,
                            burstDPS: burst, sustainedDPS: sustained, magazineDamage: magazineDamage)
    }

    /// The average hit on `target`; Mixed fight weights the fixed targets like `report()`.
    func averageHit(on target: Target) -> Double {
        if let layer = target.layer, let isOutOfCover = target.isOutOfCover {
            return result(layer: layer, isOutOfCover: isOutOfCover).averageHit
        }
        return mixedWeights.reduce(0) { $0 + averageHit(on: $1.target) * $1.weight }
    }

    /// Probability of each fixed target inside the "mixed fight" scenario. An array, not a
    /// dictionary: summing in a fixed order keeps equal inputs at bit-identical results.
    var mixedWeights: [(target: Target, weight: Double)] {
        let armor = input.armorShare / 100
        let outOfCover = input.outOfCoverShare / 100
        return [
            (.armorInCover, armor * (1 - outOfCover)),
            (.armorOutOfCover, armor * outOfCover),
            (.healthInCover, (1 - armor) * (1 - outOfCover)),
            (.healthOutOfCover, (1 - armor) * outOfCover),
        ]
    }

    func breakdown(for target: Target, average: Double) -> [BreakdownStep] {
        let factors = weaponFactors(
            conditionalWD: alwaysSum(.weaponDamage),
            twd: input.totalWeaponDamage + alwaysSum(.totalWeaponDamage)
        )
        let amplified = amplifiedFactor(effectValues(.amplified, where: { $0 == .always }))
        let armor = 1 + (input.damageToArmor + alwaysSum(.damageToArmor)) / 100
        let health = 1 + (input.damageToHealth + alwaysSum(.damageToHealth)) / 100
        let outOfCover = 1 + (input.damageToTargetOutOfCover + alwaysSum(.damageToTargetOutOfCover)) / 100
        let armorShare = target.layer.map { $0 == .armor ? 1.0 : 0.0 } ?? input.armorShare / 100
        let coverShare = target.isOutOfCover.map { $0 ? 1.0 : 0.0 } ?? input.outOfCoverShare / 100
        let layerFactor = armorShare * armor + (1 - armorShare) * health
        let coverFactor = coverShare * outOfCover + (1 - coverShare)
        let explained = input.weaponDamage * factors.weapon * factors.total * amplified * layerFactor * coverFactor
        return [
            BreakdownStep(kind: .weaponDamage, value: input.weaponDamage),
            BreakdownStep(kind: .conditionalWeaponDamage, value: factors.weapon),
            BreakdownStep(kind: .totalWeaponDamage, value: factors.total),
            BreakdownStep(kind: .amplified, value: amplified),
            BreakdownStep(kind: .armorOrHealth, value: layerFactor),
            BreakdownStep(kind: .outOfCover, value: coverFactor),
            BreakdownStep(kind: .critsHeadshotsAndConditional, value: average / explained),
        ]
    }

    func report() -> DamageReport {
        var results: [Target: TargetResult] = [:]
        for layer in Layer.allCases {
            for isOutOfCover in [false, true] {
                results[Target(layer: layer, outOfCover: isOutOfCover)] = result(layer: layer, isOutOfCover: isOutOfCover)
            }
        }
        results[.mixed] = mixedWeights.reduce(TargetResult.zero) { partial, entry in
            partial + results[entry.target, default: .zero] * entry.weight
        }
        var breakdowns: [Target: [BreakdownStep]] = [:]
        for (target, result) in results {
            breakdowns[target] = breakdown(for: target, average: result.averageHit)
        }
        return DamageReport(
            results: results,
            breakdowns: breakdowns,
            effectiveCritChance: critChance * 100,
            uncappedCritChance: uncappedCritChance,
            critChanceCap: options.critChanceCap,
            effectiveRPM: rpm,
            effectiveMagazineSize: magazineSize,
            effectiveReloadSeconds: reloadSeconds,
            timeToEmptySeconds: timeToEmptySeconds
        )
    }
}
