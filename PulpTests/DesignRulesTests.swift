import Foundation
import Testing

/// Screens are built from `DesignSystem`. Raw values belong in its tokens, see DESIGN_SYSTEM.md.
struct DesignRulesTests {
    nonisolated struct Rule: CustomTestStringConvertible {
        var testDescription: String
        var pattern: String
        /// Proves that the pattern still finds what it is for.
        var violation: String
        var folders = ["Pulp"]
    }

    nonisolated static let rules = [
        Rule(testDescription: "Colours come from ColorToken or Flavor",
             pattern: #"Color\((?:hex|red|white|hue|\.)|(?:Style|fill|tint|background)\(\.(?:red|orange|yellow|green|blue|pink|purple|gray|black|white|secondary|tertiary)\b"#,
             violation: ".foregroundStyle(.red)"),
        Rule(testDescription: "Opacity belongs in a ColorToken", pattern: #"\.opacity\(0?\.\d"#, violation: ".primary.opacity(0.75)"),
        Rule(testDescription: "Spacing comes from BrandTheme.Space",
             pattern: #"\.padding\((?:\.\w+, )?-?[1-9]|spacing: [1-9]"#, violation: ".padding(.trailing, 12)"),
        Rule(testDescription: "Sizes come from BrandTheme.Size",
             pattern: #"(?:[wW]idth|[hH]eight|diameter): [1-9]"#, violation: ".frame(width: 350, height: 84)"),
        Rule(testDescription: "Corners come from BrandTheme.Radius", pattern: #"cornerRadius: \d"#, violation: ".rect(cornerRadius: 12)"),
        Rule(testDescription: "Type comes from BrandTheme.Typeface or Number",
             pattern: #"\.font\(\.|Font\.(?:system|custom)\(|CTFont"#, violation: ".font(.custom(\"Monaspace Neon\", size: 16))"),
        Rule(testDescription: "No thin type",
             pattern: #"(?:weight: |[wW]eight\()\.(?:ultraLight|thin|light)\b"#, violation: ".fontWeight(.light)"),
        Rule(testDescription: "Animations come from MotionTokens",
             pattern: #"[aA]nimation\(\.(?:spring|ease|linear|snappy|bouncy|smooth|interactive)"#, violation: "withAnimation(.easeOut) {"),
        Rule(testDescription: "Glass comes from glassShell or glassSurface", pattern: #"\.glassEffect\("#, violation: ".glassEffect(.regular)"),
        Rule(testDescription: "Clickable things are buttons", pattern: #"\.onTapGesture"#, violation: ".onTapGesture { open() }"),
        Rule(testDescription: "Labels use a real ellipsis", pattern: #""[^"]*\.\.\.""#, violation: #"Button("Settings...")"#,
             // Most of the words live in Core.
             folders: ["Pulp", "Core"]),
        Rule(testDescription: "Percentages come from Int.percent", pattern: #"^[^/]*(?:\)%|"[^"]*\d%)"#, violation: #"Text("Battery: 50%")"#,
             folders: ["Pulp", "Core", "DesignSystem"]),
    ]

    nonisolated static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    @Test(arguments: rules)
    func screensFollow(rule: Rule) throws {
        let pattern = try Regex(rule.pattern)
        #expect(rule.violation.contains(pattern))

        let files = rule.folders.flatMap {
            FileManager.default.enumerator(at: Self.root.appending(path: $0), includingPropertiesForKeys: nil)?
                .compactMap { $0 as? URL } ?? []
        }.filter { $0.pathExtension == "swift" && $0.lastPathComponent != "Demo.swift" }
        #expect(files.count > 5)
        for file in files {
            for (index, line) in try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n").enumerated() {
                #expect(!line.contains(pattern), "\(file.lastPathComponent):\(index + 1) \(rule.testDescription)")
            }
        }
    }

    /// People choose it in System Settings. Pulp once brought its own orange, and nobody had ordered that.
    @Test func accentColourIsTheSystems() throws {
        let project = try String(contentsOf: Self.root.appending(path: "Pulp.xcodeproj/project.xcproj"), encoding: .utf8)
        #expect(project.contains("ASSETCATALOG_COMPILER_APPICON_NAME"))
        #expect(!project.contains("ACCENT_COLOR"))
    }
}
