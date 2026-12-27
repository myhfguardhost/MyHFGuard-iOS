import SwiftUI

/// The app stays upright. Only the lesson video may turn sideways.
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        ScreenRotation.allowed
    }
}

@MainActor
enum ScreenRotation {
    private(set) static var allowed: UIInterfaceOrientationMask = .portrait

    /// Turns the screen when it does not fit `mask` now.
    static func allow(_ mask: UIInterfaceOrientationMask) {
        allowed = mask
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            var controller = scene.keyWindow?.rootViewController
            while let current = controller {
                current.setNeedsUpdateOfSupportedInterfaceOrientations()
                controller = current.presentedViewController
            }
            scene.requestGeometryUpdate(.iOS(interfaceOrientations: mask)) { _ in }
        }
    }
}
