import Foundation
import Observation

/// The bar at the bottom that says "Deleted · Undo" for a few seconds after a change.
@Observable
@MainActor
final class UndoCenter {
    struct Toast: Identifiable {
        let id = UUID()
        let message: String
        let undo: (() -> Void)?
    }

    var toast: Toast?
    /// True while a list is in select mode, so the floating Add button gets out of the way.
    var hidesAddButton = false

    func show(_ message: String, undo: (() -> Void)? = nil) {
        let t = Toast(message: message, undo: undo)
        toast = t
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            if self.toast?.id == t.id { self.toast = nil }
        }
    }

    func performUndo() {
        let action = toast?.undo
        toast = nil
        action?()
    }

    func dismiss() { toast = nil }
}
