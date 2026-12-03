# TuistResourceSynthesizers

Generates the same resource accessors as `tuist generate` (`TuistStrings+<Target>.swift`,
`TuistPlists+…`, `TuistAssets+…`, `TuistFiles+…`) for a SwiftPM target, so code shared with a
Tuist project builds with plain SwiftPM, including on Linux. It uses Tuist's default templates
unchanged and [tuist/SwiftGenKit](https://github.com/tuist/SwiftGenKit), a fork of SwiftGen's
parsers that builds on Linux; output is byte-for-byte what Tuist writes
(see `Tests/`).

## Use

```swift
dependencies: [
    .package(url: "https://github.com/tuist/TuistResourceSynthesizers.git", from: "0.1.0"),
],
targets: [
    .target(
        name: "Core",
        resources: [.process("Resources")],
        plugins: [.plugin(name: "TuistResourceSynthesizersPlugin", package: "TuistResourceSynthesizers")]
    ),
]
```

Without configuration the target gets Tuist's default synthesizers that compile on the build
platform: strings and plists on Linux; strings, assets, plists and fonts on macOS (asset and font
accessors need UIKit or AppKit). To mirror a `Project.swift`, add
`.tuist-resource-synthesizers.json` to the target directory:

```json
{
  "developmentRegion": "en",
  "synthesizers": [
    { "parser": "strings" },
    { "parser": "files", "extensions": ["json"] },
    { "parser": "strings", "template": "Templates/MyStrings.stencil", "parserOptions": { "separator": "/" } }
  ]
}
```

Each synthesizer takes `parser` and, optionally, `extensions`, `parserOptions`, `resourceName`
and `template` (a Stencil file relative to the configuration), matching
`ProjectDescription.ResourceSynthesizer`. `disableBundleAccessors` matches the project option.
`developmentRegion` defaults to `en` in the plugin.

`tuist-resource-synthesizer` is the same generator as a command for scripts and CI.

## Linux limits

These come from swift-corelibs-foundation (6.1.3 through 6.4.3), not the generated code:
`Bundle.localizedString` crashes for `.stringsdict` plural entries, and `Bundle.module`
always resolves the development region, ignoring `LANG`/`LANGUAGE`.
