import Foundation
import PackagePlugin

/// Generates Tuist's resource accessors (`TuistStrings+<Target>.swift`, ...) for a SwiftPM target,
/// so code shared with a Tuist-generated Xcode project builds unchanged with SwiftPM, including on Linux.
///
/// The synthesizers default to Tuist's defaults that compile on the build platform. A
/// `.tuist-resource-synthesizers.json` file in the target directory overrides them.
@main
struct TuistResourceSynthesizersPlugin: BuildToolPlugin {
    func createBuildCommands(context: PluginContext, target: Target) async throws -> [Command] {
        guard let target = target as? SourceModuleTarget else { return [] }
        let resources = target.sourceFiles(withSuffix: "")
            .filter { $0.type == .resource }
            .map { $0.url }
        let resourcePaths = Self.resourceRoots(resources)
        guard !resourcePaths.isEmpty else { return [] }

        let configURL = target.directoryURL.appendingPathComponent(".tuist-resource-synthesizers.json")
        let hasConfig = FileManager.default.fileExists(atPath: configURL.path)
        let outputDirectory = context.pluginWorkDirectoryURL.appendingPathComponent("TuistDerived")
        let expectedOutputs = try Self.expectedOutputNames(target: target.name, configURL: hasConfig ? configURL : nil, resources: resourcePaths)
        guard !expectedOutputs.isEmpty else { return [] }

        var arguments = [
            "--target", target.name, "--product", target.moduleName, "--output", outputDirectory.path,
            "--root", context.package.directoryURL.path,
            // SwiftPM packages localize from `en` unless they say otherwise; the plugin cannot read
            // `defaultLocalization`, so set `developmentRegion` in the configuration for other regions.
            "--development-region", "en",
        ]
        if hasConfig { arguments += ["--config", configURL.path] }
        for name in expectedOutputs { arguments += ["--expected-output", name] }
        arguments.append("--")
        arguments += resourcePaths.map(\.path)

        return [
            .buildCommand(
                displayName: "Synthesizing Tuist resource accessors for \(target.name)",
                executable: try context.tool(named: "tuist-resource-synthesizer").url,
                arguments: arguments,
                inputFiles: resources + (hasConfig ? [configURL] : []),
                outputFiles: expectedOutputs.map { outputDirectory.appendingPathComponent($0) }
            ),
        ]
    }

    /// SwiftPM lists every file inside an asset catalog; the parser wants the `.xcassets` directory.
    static func resourceRoots(_ files: [URL]) -> [URL] {
        var roots: [String: URL] = [:]
        for file in files {
            if let catalog = file.pathComponents.firstIndex(where: { $0.hasSuffix(".xcassets") }) {
                let url = URL(fileURLWithPath: file.pathComponents[...catalog].joined(separator: "/").replacingOccurrences(of: "//", with: "/"))
                roots[url.path] = url
            } else {
                roots[file.path] = file
            }
        }
        return roots.values.sorted { $0.path < $1.path }
    }

    /// Mirrors the synthesizer's naming so outputs can be declared before it runs.
    static func expectedOutputNames(target: String, configURL: URL?, resources: [URL]) throws -> [String] {
        struct Synthesizer: Decodable {
            let parser: String
            let extensions: [String]?
            let resourceName: String?
            let template: String?
        }
        struct Config: Decodable { let synthesizers: [Synthesizer]? }

        let defaults: [String: ([String], String)] = [
            "strings": (["strings", "stringsdict"], "Strings"), "assets": (["xcassets"], "Assets"),
            "plists": (["plist"], "Plists"), "fonts": (["otf", "ttc", "ttf", "woff"], "Fonts"),
            "coreData": (["xcdatamodeld"], "CoreData"), "interfaceBuilder": (["storyboard"], "InterfaceBuilder"),
            "json": (["json"], "JSON"), "yaml": (["yml"], "YAML"), "files": ([], "Files"),
        ]
        #if os(Linux)
            let platformDefaults = ["strings", "plists"]
        #else
            let platformDefaults = ["strings", "assets", "plists", "fonts"]
        #endif

        let configured = try configURL.map { try JSONDecoder().decode(Config.self, from: Data(contentsOf: $0)).synthesizers } ?? nil
        let synthesizers = configured ?? platformDefaults.map { Synthesizer(parser: $0, extensions: nil, resourceName: nil, template: nil) }
        let extensions = Set(resources.map(\.pathExtension))

        return synthesizers.compactMap { synthesizer in
            let (defaultExtensions, defaultName) = defaults[synthesizer.parser] ?? ([], synthesizer.parser)
            guard !extensions.isDisjoint(with: synthesizer.extensions ?? defaultExtensions) else { return nil }
            let name = synthesizer.template.map { URL(fileURLWithPath: $0).deletingPathExtension().lastPathComponent }
                ?? synthesizer.resourceName ?? defaultName
            return "Tuist\(name)+\(Self.swiftIdentifier(target)).swift"
        }
    }

    /// TuistSupport's `toValidSwiftIdentifier`.
    static func swiftIdentifier(_ string: String) -> String {
        let parts = string.components(separatedBy: CharacterSet.alphanumerics.inverted).map { $0.isEmpty ? "_" : $0 }
        let camelized = ([parts[0].prefix(1).lowercased() + parts[0].dropFirst()] + parts.dropFirst().map { $0.prefix(1).uppercased() + $0.dropFirst() }).joined()
        let sanitized = (camelized.prefix(1).uppercased() + camelized.dropFirst())
            .replacingOccurrences(of: "[^A-Za-z0-9_]", with: "", options: .regularExpression)
        return sanitized.first?.isNumber == true ? "_" + sanitized : sanitized
    }
}
