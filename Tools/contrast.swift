// Measures the contrast of all text in screenshots. It finds the text itself, so it doesn't care about the layout.
// Usage: swift Tools/contrast.swift <screenshot>...
// Fails below 4.5:1, or if a look has much more or less text than the others, because then the capture is broken.
// One text more or less is normal: "10 W" is sometimes read as two.
import AppKit
import Vision

func luminance(_ pixel: UnsafePointer<UInt8>) -> Double {
    func linear(_ value: UInt8) -> Double {
        let value = Double(value) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(pixel[0]) + 0.7152 * linear(pixel[1]) + 0.0722 * linear(pixel[2])
}

var failed = false
var screens: [String: [(name: String, texts: Int)]] = [:]
var worst: [String: (contrast: Double, name: String, text: String)] = [:]

for path in CommandLine.arguments.dropFirst() {
    let name = URL(filePath: path).deletingPathExtension().lastPathComponent
    guard let image = NSImage(contentsOfFile: path)?.cgImage(forProposedRect: nil, context: nil, hints: nil),
          let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
    else { fatalError("Can't read \(path)") }
    let size = CGSize(width: image.width, height: image.height)
    context.draw(image, in: CGRect(origin: .zero, size: size))
    let pixels = context.data!.assumingMemoryBound(to: UInt8.self)

    var request = RecognizeTextRequest()
    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = false
    let texts = try await request.perform(on: image).filter { $0.confidence >= 0.5 }
    for text in texts {
        let box = text.boundingBox.toImageCoordinates(size, origin: .upperLeft).intersection(CGRect(origin: .zero, size: size))
        var values: [Double] = []
        for y in Int(box.minY)..<Int(box.maxY) {
            for x in Int(box.minX)..<Int(box.maxX) { values.append(luminance(pixels + (y * image.width + x) * 4)) }
        }
        guard !values.isEmpty else { continue }
        values.sort()
        // Most of the box is background. The strokes are at one of the two ends.
        let background = values[values.count / 2], dark = values[values.count / 100], light = values[values.count * 99 / 100]
        let contrast = max((background + 0.05) / (dark + 0.05), (light + 0.05) / (background + 0.05))
        let string = text.topCandidates(1).first?.string ?? ""
        if contrast < 4.5 { failed = true; print("FAIL \(name): \"\(string)\" \(String(format: "%.1f", contrast)):1") }
        let screen = String(name.prefix { $0 != "-" })
        if contrast < worst[screen]?.contrast ?? .infinity { worst[screen] = (contrast, name, string) }
    }
    // "panel-dark-contrast-busy" and "panel-light-busy" show the same battery.
    let parts = name.split(separator: "-")
    screens["\(parts[0])-\(parts.last!)", default: []].append((name, texts.count))
}
for (_, looks) in screens {
    let usual = looks.map(\.texts).sorted()[looks.count / 2]
    for look in looks where look.texts == 0 || abs(look.texts - usual) * 4 > usual {
        failed = true
        print("FAIL \(look.name): \(look.texts) texts instead of \(usual). Was something in front of it?")
    }
}
for (screen, value) in worst.sorted(by: { $0.key < $1.key }) {
    print("\(screen): at least \(String(format: "%.1f", value.contrast)):1, \"\(value.text)\" in \(value.name)")
}
exit(failed ? 1 : 0)
