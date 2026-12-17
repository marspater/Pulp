"""Turns Xcode's coverage into the XML that SonarQube reads, because the two have never been introduced.

Usage: xcrun xccov view --archive --json tests.xcresult | python3 Tools/coverage.py > coverage.xml
"""
import json
import os
import sys
from xml.sax.saxutils import quoteattr

print('<coverage version="1">')
for path, lines in sorted(json.load(sys.stdin).items()):
    path = os.path.relpath(path)
    # Leaves out generated files, and the tests. Who covers the tests?
    if path.startswith(("..", "build", "PulpTests")):
        continue
    print(f"  <file path={quoteattr(path)}>")
    for line in lines:
        if line["isExecutable"]:
            covered = "true" if line.get("executionCount", 0) > 0 else "false"
            print(f'    <lineToCover lineNumber="{line["line"]}" covered="{covered}"/>')
    print("  </file>")
print("</coverage>")
