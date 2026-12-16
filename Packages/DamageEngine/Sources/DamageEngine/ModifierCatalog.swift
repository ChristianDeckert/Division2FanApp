import Foundation

public struct ModifierCatalog: Codable, Sendable {
    public struct Source: Codable, Sendable, Hashable, Identifiable {
        public enum Kind: String, Codable, Sendable {
            case official
            case community
            case data
            case validation
        }

        public let id: String
        public let title: String
        public let url: URL
        public let date: String
        public let kind: Kind
    }

    public struct Resolution: Sendable {
        public let active: [ActiveModifier]
        public let unknown: [ModifierSelection]
    }

    public enum LoadError: Error {
        case missingResource
    }

    public let gameVersion: String
    public let dataDate: String
    public let sources: [Source]
    public let modifiers: [ModifierDefinition]

    public static func bundled() throws -> ModifierCatalog {
        guard let url = Bundle.module.url(forResource: "modifiers", withExtension: "json") else {
            throw LoadError.missingResource
        }
        return try JSONDecoder().decode(ModifierCatalog.self, from: Data(contentsOf: url))
    }

    public func definition(id: String) -> ModifierDefinition? {
        modifiers.first { $0.id == id }
    }

    public func source(id: String) -> Source? {
        sources.first { $0.id == id }
    }

    public func resolve(_ selections: [ModifierSelection]) -> Resolution {
        var active: [ActiveModifier] = []
        var unknown: [ModifierSelection] = []
        for selection in selections {
            guard
                let definition = definition(id: selection.modifierID),
                let variant = definition.variant(id: selection.variantID)
            else {
                unknown.append(selection)
                continue
            }
            active.append(ActiveModifier(definition: definition, variant: variant, stacks: selection.stacks))
        }
        return Resolution(active: active, unknown: unknown)
    }
}
