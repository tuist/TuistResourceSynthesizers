import Foundation
import PathKit
import Stencil
import StencilSwiftKit
import SwiftGenKit

public enum ResourceInterfaceSynthesizerError: Error, CustomStringConvertible, Equatable {
    case defaultTemplateNotAvailable(ResourceSynthesizer.Parser)
    case parserNotAvailableOnPlatform(ResourceSynthesizer.Parser)

    public var description: String {
        switch self {
        case let .defaultTemplateNotAvailable(parser):
            return "There is no default template for the \(parser.rawValue) parser; set a template for it."
        case let .parserNotAvailableOnPlatform(parser):
            return "The \(parser.rawValue) parser is only available on macOS."
        }
    }
}

/// A rendered accessor file, such as `TuistStrings+Core.swift`.
public struct SynthesizedFile: Equatable, Sendable {
    public let name: String
    public let contents: String
}

/// Renders resource accessors the way Tuist's `SynthesizedResourceInterfaceProjectMapper` does
/// during `tuist generate`, from a target's resource paths instead of a loaded project.
public struct ResourceInterfaceSynthesizer {
    public init() {}

    /// - Parameters:
    ///   - targetName: Names the generated files (`Tuist<Resource>+<TargetName>.swift`).
    ///   - productName: Names the generated types (`<ProductName>Strings`).
    ///   - resources: Absolute paths of the target's resources. Asset catalogs are the catalog directory.
    ///   - templateDirectory: Resolves synthesizers' relative `template` paths.
    public func synthesize(
        targetName: String,
        productName: String,
        resources: [String],
        synthesizers: [ResourceSynthesizer],
        developmentRegion: String?,
        disableBundleAccessors: Bool = false,
        templateDirectory: String? = nil
    ) throws -> [SynthesizedFile] {
        var files: [SynthesizedFile] = []
        for synthesizer in synthesizers {
            let paths = paths(for: synthesizer, resources: resources, developmentRegion: developmentRegion)
                .filter { !isResourceEmpty($0) }
            guard !paths.isEmpty else { continue }

            let templateName: String
            let templateString: String
            if let template = synthesizer.template {
                let templatePath = template.hasPrefix("/") ? Path(template) : Path(templateDirectory ?? ".") + template
                templateName = templatePath.lastComponentWithoutExtension
                templateString = try templatePath.read()
            } else {
                templateName = synthesizer.resourceName
                templateString = try defaultTemplate(for: synthesizer.parser)
            }

            files.append(SynthesizedFile(
                name: "Tuist\(templateName)+\(targetName.toValidSwiftIdentifier()).swift",
                contents: try render(
                    parser: synthesizer.parser,
                    parserOptions: synthesizer.parserOptions.mapValues(\.value),
                    templateString: templateString,
                    name: productName.toValidSwiftIdentifier(),
                    bundleName: disableBundleAccessors ? nil : "Bundle.module",
                    paths: paths
                )
            ))
        }
        return files
    }

    // MARK: - SynthesizedResourceInterfacesGenerator

    func render(
        parser: ResourceSynthesizer.Parser,
        parserOptions: [String: Any],
        templateString: String,
        name: String,
        bundleName: String?,
        paths: [String]
    ) throws -> String {
        let template = Template(templateString: templateString, environment: stencilSwiftEnvironment())
        let parser = try self.parser(for: parser, with: parserOptions)
        try paths.forEach { try parser.parse(path: Path($0), relativeTo: Path("")) }
        var context = parser.stencilContext()
        context = try StencilContext.enrich(context: context, parameters: makeParams(name: name, bundleName: bundleName))
        return try template.render(context)
    }

    private func parser(for parser: ResourceSynthesizer.Parser, with options: [String: Any]) throws -> Parser {
        switch parser {
        case .assets: return try AssetsCatalog.Parser(options: options)
        case .strings: return try Strings.Parser(options: options)
        case .plists: return try Plist.Parser(options: options)
        case .json: return try JSON.Parser(options: options)
        case .yaml: return try Yaml.Parser(options: options)
        case .files: return try Files.Parser(options: options)
        #if os(macOS)
            case .fonts: return try Fonts.Parser(options: options)
            case .coreData: return try CoreData.Parser(options: options)
            case .interfaceBuilder: return try InterfaceBuilder.Parser(options: options)
        #else
            case .fonts, .coreData, .interfaceBuilder:
                throw ResourceInterfaceSynthesizerError.parserNotAvailableOnPlatform(parser)
        #endif
        }
    }

    private func makeParams(name: String, bundleName: String?) -> [String: Any] {
        var params: [String: Any] = [:]
        params["publicAccess"] = true
        params["name"] = name
        if let bundleName {
            params["bundle"] = bundleName
        }
        return params
    }

    private func defaultTemplate(for parser: ResourceSynthesizer.Parser) throws -> String {
        switch parser {
        case .assets: return SynthesizedResourceInterfaceTemplates.assetsTemplate
        case .strings: return SynthesizedResourceInterfaceTemplates.stringsTemplate
        case .plists: return SynthesizedResourceInterfaceTemplates.plistsTemplate
        case .fonts: return SynthesizedResourceInterfaceTemplates.fontsTemplate
        case .files: return SynthesizedResourceInterfaceTemplates.filesTemplate
        case .coreData, .interfaceBuilder, .json, .yaml:
            throw ResourceInterfaceSynthesizerError.defaultTemplateNotAvailable(parser)
        }
    }

    // MARK: - SynthesizedResourceInterfaceProjectMapper path selection

    private func paths(for synthesizer: ResourceSynthesizer, resources: [String], developmentRegion: String?) -> [String] {
        var paths = resources
            .filter { synthesizer.extensions.contains(Path($0).extension ?? "") }
            .sorted()

        switch synthesizer.parser {
        case .strings:
            if let developmentRegion {
                paths = paths.sorted { lhs, rhs in
                    let lhsBasename = Path(lhs).parent().lastComponentWithoutExtension
                    let rhsBasename = Path(rhs).parent().lastComponentWithoutExtension
                    if lhsBasename == developmentRegion {
                        return true
                    } else if rhsBasename == developmentRegion {
                        return false
                    } else {
                        return lhsBasename < rhsBasename
                    }
                }
            }
        case .plists:
            // Binary plists are excluded, as in Tuist.
            paths = paths.filter { path in
                guard let handle = FileHandle(forReadingAtPath: path) else { return false }
                defer { try? handle.close() }
                let signature = "bplist00"
                return handle.readData(ofLength: signature.utf8.count) != Data(signature.utf8)
            }
        case .assets, .coreData, .fonts, .interfaceBuilder, .json, .yaml, .files:
            break
        }

        var seen: Set<String> = []
        return paths.filter { seen.insert(Path($0).lastComponent).inserted }
    }

    private func isResourceEmpty(_ path: String) -> Bool {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else { return true }
        if isDirectory.boolValue {
            return ((try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []).isEmpty
        }
        return ((try? Data(contentsOf: URL(fileURLWithPath: path))) ?? Data()).isEmpty
    }
}

// MARK: - TuistSupport String+Extras

extension String {
    var camelized: String {
        guard !isEmpty else { return "" }
        let parts = components(separatedBy: CharacterSet.alphanumerics.inverted).map { $0.isEmpty ? "_" : $0 }
        let first = String(describing: parts.first!).lowercasingFirst
        let rest = parts.dropFirst().map { String($0).uppercasingFirst }
        return ([first] + rest).joined(separator: "")
    }

    var uppercasingFirst: String { prefix(1).uppercased() + dropFirst() }
    var lowercasingFirst: String { prefix(1).lowercased() + dropFirst() }

    func toValidSwiftIdentifier() -> String {
        let capitalized = camelized.uppercasingFirst
        let sanitized = capitalized.replacingOccurrences(of: "[^A-Za-z0-9_]", with: "", options: .regularExpression)
        if sanitized.first?.isNumber == true {
            return "_" + sanitized
        }
        return sanitized
    }
}
