import SwiftUI

@main
struct MyHFGuardApp: App {
    @State private var sessionStore = SessionStore()

    var body: some Scene {
        WindowGroup {
            Group {
                if sessionStore.isLoggedIn {
                    ContentView()
                } else {
                    LoginView()
                }
            }
            .environment(sessionStore)
            .tint(AppColors.primary)
        }
    }
}
