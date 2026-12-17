import Foundation

public enum Layer: String, Codable, Sendable, CaseIterable {
    case armor
    case health
}

public enum Target: String, Codable, Sendable, CaseIterable, Identifiable {
    case armorInCover
    case armorOutOfCover
    case healthInCover
    case healthOutOfCover
    case mixed

    public var id: String { rawValue }

    public init(layer: Layer, outOfCover: Bool) {
        switch (layer, outOfCover) {
        case (.armor, false): self = .armorInCover
        case (.armor, true): self = .armorOutOfCover
        case (.health, false): self = .healthInCover
        case (.health, true): self = .healthOutOfCover
        }
    }

    public var layer: Layer? {
        switch self {
        case .armorInCover, .armorOutOfCover: .armor
        case .healthInCover, .healthOutOfCover: .health
        case .mixed: nil
        }
    }

    public var isOutOfCover: Bool? {
        switch self {
        case .armorOutOfCover, .healthOutOfCover: true
        case .armorInCover, .healthInCover: false
        case .mixed: nil
        }
    }
}

public struct TargetResult: Sendable, Hashable {
    public let body: Double
    public let critBody: Double
    public let head: Double
    public let critHead: Double
    public let averageHit: Double
    public let burstDPS: Double
    public let sustainedDPS: Double
    /// Damage of one full (effective) magazine, misses included.
    public let magazineDamage: Double

    static let zero = TargetResult(body: 0, critBody: 0, head: 0, critHead: 0, averageHit: 0, burstDPS: 0,
                                   sustainedDPS: 0, magazineDamage: 0)

    static func + (lhs: TargetResult, rhs: TargetResult) -> TargetResult {
        TargetResult(body: lhs.body + rhs.body, critBody: lhs.critBody + rhs.critBody, head: lhs.head + rhs.head,
                     critHead: lhs.critHead + rhs.critHead, averageHit: lhs.averageHit + rhs.averageHit,
                     burstDPS: lhs.burstDPS + rhs.burstDPS, sustainedDPS: lhs.sustainedDPS + rhs.sustainedDPS,
                     magazineDamage: lhs.magazineDamage + rhs.magazineDamage)
    }

    static func * (lhs: TargetResult, weight: Double) -> TargetResult {
        TargetResult(body: lhs.body * weight, critBody: lhs.critBody * weight, head: lhs.head * weight,
                     critHead: lhs.critHead * weight, averageHit: lhs.averageHit * weight,
                     burstDPS: lhs.burstDPS * weight, sustainedDPS: lhs.sustainedDPS * weight,
                     magazineDamage: lhs.magazineDamage * weight)
    }
}

/// One factor of the average hit. The factors multiply to `TargetResult.averageHit`;
/// `critsHeadshotsAndConditional` holds whatever the always-on factors don't explain.
public struct BreakdownStep: Sendable, Hashable, Identifiable {
    public enum Kind: String, Sendable, CaseIterable {
        case weaponDamage
        case conditionalWeaponDamage
        case totalWeaponDamage
        case amplified
        case armorOrHealth
        case outOfCover
        case critsHeadshotsAndConditional
    }

    public let kind: Kind
    public let value: Double

    public var id: Kind { kind }
}

public struct DamageReport: Sendable {
    public let results: [Target: TargetResult]
    public let breakdowns: [Target: [BreakdownStep]]
    public let effectiveCritChance: Double
    public let uncappedCritChance: Double
    public let critChanceCap: Double
    public let effectiveRPM: Double
    /// Average shots per magazine, after magazine size and refill modifiers.
    public let effectiveMagazineSize: Double
    public let effectiveReloadSeconds: Double
    /// Firing time of one full effective magazine at the effective rate of fire.
    public let timeToEmptySeconds: Double

    public var critChanceIsCapped: Bool { uncappedCritChance > critChanceCap }

    public subscript(target: Target) -> TargetResult {
        guard let result = results[target] else {
            preconditionFailure("DamageEngine computes every Target; missing \(target)")
        }
        return result
    }

    public func breakdown(for target: Target) -> [BreakdownStep] {
        guard let steps = breakdowns[target] else {
            preconditionFailure("DamageEngine computes a breakdown for every Target; missing \(target)")
        }
        return steps
    }
}
