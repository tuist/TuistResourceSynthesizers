import Foundation
import TuistResourceSynthesizers
import XCTest

/// The accessors must match what `tuist generate` writes, on macOS and on Linux alike, so code
/// shared between a Tuist project and a SwiftPM build sees the same API.
final class TuistParityTests: XCTestCase {
    func testMatchesTuistGenerate() throws {
        let fixtures = try XCTUnwrap(Bundle.module.resourceURL).appendingPathComponent("Fixtures")
        let resources = fixtures.appendingPathComponent("Resources")
        let paths = [
            "en.lproj/Localizable.strings", "en.lproj/Localizable.stringsdict", "de.lproj/Localizable.strings",
            "Config.plist", "Media.xcassets", "Docs/readme.txt", "Docs/icon.svg",
        ].map { resources.appendingPathComponent($0).path }

        // Tuist parses resources relative to the directory holding Project.swift.
        let previous = FileManager.default.currentDirectoryPath
        FileManager.default.changeCurrentDirectoryPath(fixtures.path)
        defer { FileManager.default.changeCurrentDirectoryPath(previous) }

        let files = try ResourceInterfaceSynthesizer().synthesize(
            targetName: "Core",
            productName: "Core",
            resources: paths,
            synthesizers: ResourceSynthesizer.tuistDefaults + [
                ResourceSynthesizer(parser: .files, extensions: ["txt", "svg"], resourceName: "Files"),
            ],
            developmentRegion: "en"
        )

        XCTAssertEqual(
            files.map(\.name).sorted(),
            ["TuistAssets+Core.swift", "TuistFiles+Core.swift", "TuistPlists+Core.swift", "TuistStrings+Core.swift"]
        )
        for file in files {
            let expected = try String(contentsOf: fixtures.appendingPathComponent("Expected/\(file.name)"), encoding: .utf8)
            XCTAssertEqual(file.contents, expected, file.name)
        }
    }
}
