import Foundation

/// Whether the Face ID lock runs. Debug builds skip it so the app can be relaunched quickly
/// during development; pass `-RequireLock` to test it. Release builds follow the setting (SEC-3).
enum LockPolicy {
    static func isActive(requireFaceID: Bool, isDebug: Bool, arguments: [String]) -> Bool {
        guard requireFaceID else { return false }
        return !isDebug || arguments.contains("-RequireLock")
    }

    static var isDebugBuild: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    static func isActive(requireFaceID: Bool) -> Bool {
        isActive(requireFaceID: requireFaceID, isDebug: isDebugBuild, arguments: ProcessInfo.processInfo.arguments)
    }
}
