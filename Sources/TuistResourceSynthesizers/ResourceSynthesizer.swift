import Foundation

/// Namespace for the default templates, copied verbatim from Tuist's `TuistGenerator/Templates`.
enum SynthesizedResourceInterfaceTemplates {}

/// A resource synthesizer, mirroring `ProjectDescription.ResourceSynthesizer`.
public struct ResourceSynthesizer: Codable, Equatable, Sendable {
    public enum Parser: String, Codable, Sendable {
        case strings
        case assets
        case plists
        case fonts
        case coreData
        case interfaceBuilder
        case json
        case yaml
        case files
    }

    public var parser: Parser
    public var extensions: Set<String>
    public var parserOptions: [String: JSONValue]
    /// Names the default template and the generated `Tuist<resourceName>+<Target>.swift` file.
    public var resourceName: String
    /// A Stencil template to use instead of the default one, relative to the configuration file.
    public var template: String?

    public init(
        parser: Parser,
        extensions: Set<String>,
        parserOptions: [String: JSONValue] = [:],
        resourceName: String,
        template: String? = nil
    ) {
        self.parser = parser
        self.extensions = extensions
        self.parserOptions = parserOptions
        self.resourceName = resourceName
        self.template = template
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        parser = try container.decode(Parser.self, forKey: .parser)
        parserOptions = try container.decodeIfPresent([String: JSONValue].self, forKey: .parserOptions) ?? [:]
        template = try container.decodeIfPresent(String.self, forKey: .template)
        let defaults = Self.defaults(for: parser)
        extensions = try container.decodeIfPresent(Set<String>.self, forKey: .extensions) ?? defaults.extensions
        resourceName = try container.decodeIfPresent(String.self, forKey: .resourceName) ?? defaults.resourceName
    }

    /// Default extensions and resource names, as in `ProjectDescription.ResourceSynthesizer`.
    static func defaults(for parser: Parser) -> (extensions: Set<String>, resourceName: String) {
        switch parser {
        case .strings: return (["strings", "stringsdict"], "Strings")
        case .assets: return (["xcassets"], "Assets")
        case .plists: return (["plist"], "Plists")
        case .fonts: return (["otf", "ttc", "ttf", "woff"], "Fonts")
        case .coreData: return (["xcdatamodeld"], "CoreData")
        case .interfaceBuilder: return (["storyboard"], "InterfaceBuilder")
        case .json: return (["json"], "JSON")
        case .yaml: return (["yml"], "YAML")
        case .files: return ([], "Files")
        }
    }

    public static func `default`(_ parser: Parser) -> ResourceSynthesizer {
        let defaults = defaults(for: parser)
        return ResourceSynthesizer(parser: parser, extensions: defaults.extensions, resourceName: defaults.resourceName)
    }

    /// Tuist's default synthesizers (`[ResourceSynthesizer].default`).
    public static let tuistDefaults: [ResourceSynthesizer] = [.default(.strings), .default(.assets), .default(.plists), .default(.fonts)]

    /// The defaults whose generated code compiles on the build platform: asset and font
    /// accessors need UIKit or AppKit, so Linux builds only get strings and plists.
    public static var platformDefaults: [ResourceSynthesizer] {
        #if os(Linux)
            [.default(.strings), .default(.plists)]
        #else
            tuistDefaults
        #endif
    }
}

/// A JSON value for parser options, which SwiftGenKit receives as `[String: Any]`.
public enum JSONValue: Codable, Equatable, Sendable {
    case string(String)
    case integer(Int)
    case double(Double)
    case boolean(Bool)
    case array([JSONValue])
    case dictionary([String: JSONValue])

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Bool.self) {
            self = .boolean(value)
        } else if let value = try? container.decode(Int.self) {
            self = .integer(value)
        } else if let value = try? container.decode(Double.self) {
            self = .double(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .dictionary(try container.decode([String: JSONValue].self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case let .string(value): try container.encode(value)
        case let .integer(value): try container.encode(value)
        case let .double(value): try container.encode(value)
        case let .boolean(value): try container.encode(value)
        case let .array(value): try container.encode(value)
        case let .dictionary(value): try container.encode(value)
        }
    }

    /// The value as `ProjectDescription.ResourceSynthesizer.Parser.Option.value` exposes it.
    var value: Any {
        switch self {
        case let .string(value): return value
        case let .integer(value): return value
        case let .double(value): return value
        case let .boolean(value): return value
        case let .array(value): return value.map(\.value)
        case let .dictionary(value): return value.mapValues(\.value)
        }
    }
}

/// The `.tuist-resource-synthesizers.json` file a target can add next to its sources.
public struct Configuration: Codable, Equatable, Sendable {
    public var synthesizers: [ResourceSynthesizer]?
    public var developmentRegion: String?
    /// `ProjectDescription.Project.Options.disableBundleAccessors`.
    public var disableBundleAccessors: Bool?

    public init(synthesizers: [ResourceSynthesizer]? = nil, developmentRegion: String? = nil, disableBundleAccessors: Bool? = nil) {
        self.synthesizers = synthesizers
        self.developmentRegion = developmentRegion
        self.disableBundleAccessors = disableBundleAccessors
    }

    public static let fileName = ".tuist-resource-synthesizers.json"

    public static func load(from url: URL) throws -> Configuration {
        guard FileManager.default.fileExists(atPath: url.path) else { return Configuration() }
        return try JSONDecoder().decode(Configuration.self, from: Data(contentsOf: url))
    }
}
