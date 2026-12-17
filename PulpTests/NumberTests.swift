import CoreText
import Testing

/// Without the font, numbers silently fall back to SF Pro.
struct NumberTests {
    @Test func neonIsInTheBundle() throws {
        let font = try #require(Neon.font(size: 52, weight: 600))
        #expect(CTFontCopyFamilyName(font) as String == "Monaspace Neon Var")

        var glyphs = [CGGlyph](repeating: 0, count: 10)
        var advances = [CGSize](repeating: .zero, count: 10)
        #expect(CTFontGetGlyphsForCharacters(font, Array("0123456789".utf16), &glyphs, 10))
        CTFontGetAdvancesForGlyphs(font, .horizontal, glyphs, &advances, 10)
        #expect(Set(advances.map(\.width)).count == 1)
    }
}
