import SwiftUI
import UIKit

// The iPad. The phone's layout is untouched; when there's room (a regular horizontal size
// class) the To-do, Projects and Notes tabs become a list with the chosen thing beside it,
// the Work tab sets its cards in two columns, and every page keeps a readable width.

extension EnvironmentValues {
    /// Set when a page is shown beside a list rather than pushed on a stack: deleting the thing
    /// on show calls this to clear the choice, since there is nothing to go "back" to.
    @Entry var leave: (@MainActor @Sendable () -> Void)? = nil
}

enum Wide {
    /// The widest a column of cards gets before it would read as stretched.
    static let column: CGFloat = 720
    /// The Work tab, two columns of cards side by side.
    static let twoColumns: CGFloat = 1180
    /// The list beside a page (Projects, Notes, the command centre).
    static let listMin: CGFloat = 320
    static let listIdeal: CGFloat = 380
    static let listMax: CGFloat = 460

    /// The cloud build photographs the iPad turned on its side: `-landscape YES`.
    static func landscapeForScreenshots() {
        guard UserDefaults.standard.bool(forKey: "landscape"),
              let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene else { return }
        scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { _ in }
    }
}
