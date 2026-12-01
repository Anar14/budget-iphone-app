import Foundation
import LocalAuthentication
import Observation

/// Optional Face ID lock. When it is on, the app is covered until the person unlocks it.
@Observable
@MainActor
final class AppLock {
    var isLocked: Bool = false
    var lastError: String?

    static var biometryAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
    }

    func lockIfNeeded(_ settings: AppSettings) {
        if settings.faceIDEnabled { isLocked = true }
    }

    /// Face ID, falling back to the iPhone passcode so nobody is locked out.
    func unlock() async {
        let ctx = LAContext()
        ctx.localizedCancelTitle = L.t("common.cancel")
        do {
            let ok = try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: L.t("lock.reason"))
            if ok { isLocked = false; lastError = nil }
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Used when turning the lock on, to make sure Face ID works first.
    static func confirm() async -> Bool {
        let ctx = LAContext()
        return (try? await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: L.t("lock.reason"))) ?? false
    }
}
