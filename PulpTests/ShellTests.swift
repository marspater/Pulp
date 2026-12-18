import CoreGraphics
import Testing

struct ShellTests {
    let width = BrandTheme.Size.panel.width

    /// The beak points at the icon wherever it is, and leaves rather than bend round a corner. Ask any pigeon.
    @Test func beakStaysOnTheFlatTop() {
        #expect(Shell.beak(at: width / 2, in: width) == width / 2)
        #expect(Shell.beak(at: width - BrandTheme.Space.xl * 3, in: width) == width - BrandTheme.Space.xl * 3)
        #expect(Shell.beak(at: width - BrandTheme.Radius.shell, in: width) == nil)
        #expect(Shell.beak(at: -BrandTheme.Space.xl, in: width) == nil)
        // Too narrow for any beak. Once, that was a crash rather than a nil.
        #expect(Shell.beak(at: BrandTheme.Radius.shell, in: BrandTheme.Radius.shell * 2) == nil)
    }
}
