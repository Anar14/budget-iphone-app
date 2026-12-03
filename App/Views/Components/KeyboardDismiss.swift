import SwiftUI
import UIKit

/// Closes the keyboard when you tap anywhere outside a text field, on every screen and sheet.
/// It watches taps on the whole window without taking them, so buttons and chips still work.
struct TapOutsideDismissesKeyboard: UIViewRepresentable {
    func makeUIView(context: Context) -> InstallerView { InstallerView() }
    func updateUIView(_ uiView: InstallerView, context: Context) {}

    final class InstallerView: UIView, UIGestureRecognizerDelegate {
        private weak var installedOn: UIWindow?
        private lazy var tap: UITapGestureRecognizer = {
            let t = UITapGestureRecognizer(target: self, action: #selector(tapped))
            t.cancelsTouchesInView = false
            t.delegate = self
            return t
        }()

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }
        required init?(coder: NSCoder) { fatalError() }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window, installedOn !== window else { return }
            installedOn?.removeGestureRecognizer(tap)
            window.addGestureRecognizer(tap)
            installedOn = window
        }

        @objc private func tapped() {
            installedOn?.endEditing(true)
        }

        // A tap on a text field moves the cursor there instead of closing the keyboard.
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var v = touch.view
            while let view = v {
                if view is UITextField || view is UITextView || view is UISearchBar { return false }
                v = view.superview
            }
            return true
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

extension View {
    /// Tap outside a field or scroll, and the keyboard goes away. Applied once at the app root.
    func keyboardDismissesNaturally() -> some View {
        self
            .scrollDismissesKeyboard(.interactively)
            .background(TapOutsideDismissesKeyboard().frame(width: 0, height: 0))
    }
}
