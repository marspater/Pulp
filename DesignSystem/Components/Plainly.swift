import SwiftUI

extension View {
    /// What a joke means, for the pointer and for VoiceOver. Nobody should have to guess which button quits.
    func plainly(_ text: String) -> some View {
        help(text).accessibilityLabel(text)
    }
}
