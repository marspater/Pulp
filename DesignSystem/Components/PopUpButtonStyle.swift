import SwiftUI

/// The whole pop-up is one button: a drop that opens into a capsule.
struct PopUpButtonStyle: ButtonStyle {
    let isExpanded: Bool
    let juice: Color

    func makeBody(configuration: Configuration) -> some View {
        let size = BrandTheme.Size.popUp
        configuration.label
            .padding(BrandTheme.Space.s)
            .padding(.trailing, isExpanded ? BrandTheme.Space.s : 0)
            .frame(width: isExpanded ? size.width : size.height, height: size.height)
            .contentShape([.interaction, .focusEffect], .capsule)
            .glassSurface(in: .capsule, juice: juice, isInteractive: true)
    }
}
