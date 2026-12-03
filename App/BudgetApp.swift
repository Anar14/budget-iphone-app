import SwiftUI
import SwiftData

@main
struct BudgetApp: App {
    @State private var settings = AppSettings.shared
    @State private var undo = UndoCenter()
    @State private var lock = AppLock()

    init() {
        // Lock at launch when Face ID is on.
        if AppSettings.shared.faceIDEnabled { _lock = State(initialValue: { let l = AppLock(); l.isLocked = true; return l }()) }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(undo)
                .environment(lock)
                .environment(\.locale, settings.language.locale)
                .preferredColorScheme(settings.appearance.colorScheme)
                .keyboardDismissesNaturally()
                // Rebuild every screen when the language changes.
                .id(settings.language)
        }
        .modelContainer(AppDatabase.shared.container)
    }
}
