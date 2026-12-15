import SwiftUI
import UIKit

// The iPad. The phone's layout is untouched; when there's room (a regular horizontal size
// class) the To-do, Projects and Notes tabs become a list with the chosen thing beside it,
// the cards on Work, Money and Company fill the window in columns (`Pad.swift`), and a page of words keeps
// a readable width.

extension EnvironmentValues {
    /// Set when a page is shown beside a list rather than pushed on a stack: deleting the thing
    /// on show calls this to clear the choice, since there is nothing to go "back" to.
    @Entry var leave: Leave? = nil
}

/// How a page shown beside a list, or in a window of its own, is left.
struct Leave: Equatable {
    let go: @MainActor () -> Void
    init(_ go: @escaping @MainActor () -> Void) { self.go = go }
    func callAsFunction() { go() }
    /// What it does never changes while its page is up, so a new copy is no reason to redraw.
    nonisolated static func == (a: Leave, b: Leave) -> Bool { true }
}

/// What this device is called in a sentence: "Kept in the Keychain on this iPad."
enum Device {
    static var name: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "phone" }
}

enum Wide {
    /// The widest a column of cards gets before it would read as stretched.
    nonisolated static let column: CGFloat = 720
    /// A page of cards in columns: the whole window, up to the size of an external display.
    static let full: CGFloat = 1800
    /// The longest a line of a note may be and still read well.
    static let words: CGFloat = 820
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
