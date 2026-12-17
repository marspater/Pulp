// Turns Xcode's coverage into the XML that SonarQube reads, because the two have never been introduced.
// Usage: xcrun xccov view --archive --json tests.xcresult | swift Tools/coverage.swift > coverage.xml
import Foundation

struct Line: Decodable {
    let line: Int
    let isExecutable: Bool
    let executionCount: Int?
}

let root = FileManager.default.currentDirectoryPath + "/"
let files = try JSONDecoder().decode([String: [Line]].self, from: FileHandle.standardInput.readToEnd() ?? Data())

print(#"<coverage version="1">"#)
for (path, lines) in files.sorted(by: { $0.key < $1.key }) where path.hasPrefix(root) {
    let file = path.dropFirst(root.count)
    // Leaves out generated files, and the tests. Who covers the tests?
    if file.hasPrefix("build") || file.hasPrefix("PulpTests") { continue }
    print(#"  <file path="\#(file.replacing("&", with: "&amp;"))">"#)
    for line in lines where line.isExecutable {
        print(#"    <lineToCover lineNumber="\#(line.line)" covered="\#((line.executionCount ?? 0) > 0)"/>"#)
    }
    print("  </file>")
}
print("</coverage>")
