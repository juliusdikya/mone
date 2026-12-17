import Foundation
import LocalAuthentication

protocol AppLockService {
    /// Returns true if authentication succeeded, or if the device has no
    /// lock capability (nothing to gate on).
    func authenticate(reason: String) async -> Bool
}

struct BiometricAppLockService: AppLockService {
    func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        var evaluationError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &evaluationError) else {
            return true
        }
        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
                continuation.resume(returning: success)
            }
        }
    }
}
