import SwiftUI

struct RootView: View {
    @Environment(SessionStore.self) private var sessionStore

    var body: some View {
        // A ZStack keeps its identity, so changing page does not cancel the loading task.
        ZStack {
            switch sessionStore.stage {
            case .starting:
                ProgressView()
            case .signedOut:
                LoginView()
            case .checkingProfile:
                VStack(spacing: 16) {
                    ProgressView()
                    Text(tr("Checking your profile…", "Menyemak profil anda…", "正在检查您的个人资料…", "உங்கள் சுயவிவரம் சரிபார்க்கப்படுகிறது…"))
                }
            case .profileCheckFailed(let message):
                ProfileCheckFailedView(message: message)
            case .completingProfile:
                if let session = sessionStore.session {
                    NavigationStack { ProfileView(client: sessionStore.client, session: session, isFirstTime: true) }
                }
            case .ready:
                ContentView()
            }
        }
        .task { await sessionStore.start() }
    }
}

private struct ProfileCheckFailedView: View {
    @Environment(SessionStore.self) private var sessionStore
    let message: LocalText

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundStyle(AppColors.primary)
            Text(message.text).multilineTextAlignment(.center)
            Button(tr("Retry", "Cuba Lagi", "重试", "மீண்டும் முயற்சிக்கவும்")) { Task { await sessionStore.checkProfile() } }
                .buttonStyle(PrimaryButtonStyle())
            Button(tr("Sign out", "Log keluar", "退出登录", "வெளியேறு")) { Task { await sessionStore.signOut() } }
        }
        .padding(24)
    }
}
