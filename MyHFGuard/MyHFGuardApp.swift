import SwiftUI

@main
struct MyHFGuardApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var sessionStore = SessionStore()

    var body: some Scene {
        WindowGroup {
            if !AppConfig.isTesting {
                RootView()
                    .environment(sessionStore)
                    .environment(\.locale, LanguageStore.shared.current.locale)
                    .tint(AppColors.primary)
            }
        }
    }
}
