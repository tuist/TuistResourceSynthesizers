import Foundation
import TuistResourceSynthesizers

// Usage: tuist-resource-synthesizer --target <name> --product <name> --output <dir>
//          [--root <dir>] [--config <file>] [--expected-output <file name>]... [--] <resource>...
//
// --root is the directory `tuist generate` would run in (the one holding Project.swift). Tuist
// parses resources relative to it, which decides the Files accessor's nesting.
//
// --development-region applies when the configuration sets none. Like Tuist without
// `developmentRegion`, no region means the alphabetically first `.lproj` table wins.
//
// Writes every file listed with --expected-output, so build-tool plugins can declare their
// outputs up front: an accessor Tuist would not generate (for example, only binary plists)
// becomes an empty Swift file.

var arguments = Array(CommandLine.arguments.dropFirst())
var target: String?
var product: String?
var output: String?
var configPath: String?
var root: String?
var developmentRegion: String?
var expectedOutputs: [String] = []
var resources: [String] = []

while !arguments.isEmpty {
    let argument = arguments.removeFirst()
    switch argument {
    case "--target": target = arguments.removeFirst()
    case "--product": product = arguments.removeFirst()
    case "--output": output = arguments.removeFirst()
    case "--config": configPath = arguments.removeFirst()
    case "--root": root = arguments.removeFirst()
    case "--development-region": developmentRegion = arguments.removeFirst()
    case "--expected-output": expectedOutputs.append(arguments.removeFirst())
    case "--": resources.append(contentsOf: arguments); arguments = []
    default: resources.append(argument)
    }
}

guard let target, let output else {
    FileHandle.standardError.write(Data("usage: tuist-resource-synthesizer --target <name> --output <dir> [--config <file>] <resource>...\n".utf8))
    exit(64)
}

do {
    let resources = resources.map { URL(fileURLWithPath: $0).standardizedFileURL.path }
    let output = URL(fileURLWithPath: output).standardizedFileURL.path
    let configPath = configPath.map { URL(fileURLWithPath: $0).standardizedFileURL.path }
    if let root { FileManager.default.changeCurrentDirectoryPath(root) }
    let configuration = try configPath.map { try Configuration.load(from: URL(fileURLWithPath: $0)) } ?? Configuration()
    let files = try ResourceInterfaceSynthesizer().synthesize(
        targetName: target,
        productName: product ?? target,
        resources: resources,
        synthesizers: configuration.synthesizers ?? ResourceSynthesizer.platformDefaults,
        developmentRegion: configuration.developmentRegion ?? developmentRegion,
        disableBundleAccessors: configuration.disableBundleAccessors ?? false,
        templateDirectory: configPath.map { URL(fileURLWithPath: $0).deletingLastPathComponent().path }
    )
    try FileManager.default.createDirectory(atPath: output, withIntermediateDirectories: true)
    for file in files {
        try file.contents.write(toFile: (output as NSString).appendingPathComponent(file.name), atomically: true, encoding: .utf8)
    }
    for name in Set(expectedOutputs).subtracting(files.map(\.name)) {
        try "// No resources to synthesize.\n".write(toFile: (output as NSString).appendingPathComponent(name), atomically: true, encoding: .utf8)
    }
} catch {
    FileHandle.standardError.write(Data("error: \(error)\n".utf8))
    exit(1)
}
