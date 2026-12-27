import SwiftUI

enum AppTab: CaseIterable {
    case learning, appointment, home, chat, profile

    @MainActor var title: String {
        switch self {
        case .learning: tr("Learning", "Belajar", "学习", "கற்றல்")
        case .appointment: tr("Appointment", "Temu Janji", "预约", "சந்திப்பு")
        case .home: tr("Home", "Utama", "首页", "முகப்பு")
        case .chat: tr("Chat", "Chat", "聊天", "அரட்டை")
        case .profile: tr("Profile", "Profil", "资料", "சுயவிவரம்")
        }
    }

    var icon: String {
        switch self {
        case .learning: "book.fill"
        case .appointment: "calendar"
        case .home: "house.fill"
        case .chat: "message.fill"
        case .profile: "person.fill"
        }
    }
}

struct ContentView: View {
    @Environment(SessionStore.self) private var sessionStore
    @State private var selected: AppTab = .home
    @State private var isKeyboardShown = false

    var body: some View {
        Group {
            switch selected {
            case .learning:
                if let session = sessionStore.session {
                    LearningView(client: sessionStore.client, session: session)
                }
            case .appointment: AppointmentView()
            case .home: HomeView()
            case .chat: ChatView()
            case .profile:
                if let session = sessionStore.session {
                    NavigationStack { ProfileView(client: sessionStore.client, session: session, isFirstTime: false) }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Hidden while typing, like Android, so it does not cover the fields.
            if !isKeyboardShown { AppBottomMenu(selected: $selected) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in isKeyboardShown = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in isKeyboardShown = false }
    }
}

/// Bottom menu matching the Android app: Home sits in the middle as a large green circle.
struct AppBottomMenu: View {
    @Binding var selected: AppTab

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                menuItem(tab)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
        .background(
            Color(.systemBackground)
                .shadow(color: .black.opacity(0.08), radius: 6, y: -2)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func menuItem(_ tab: AppTab) -> some View {
        let isSelected = selected == tab
        let isHome = tab == .home
        let foreground = isSelected ? AppColors.primary : Color.secondary

        return Button {
            selected = tab
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .fill(isHome ? AppColors.primary : (isSelected ? AppColors.primaryContainer : .clear))
                        .frame(width: isHome ? 56 : 44, height: isHome ? 56 : 44)
                    Image(systemName: tab.icon)
                        .font(.system(size: isHome ? 26 : 20, weight: .semibold))
                        .foregroundStyle(isHome ? .white : foreground)
                }
                .frame(height: 56)

                Text(tab.title)
                    .font(.system(size: 13, weight: isHome ? .bold : .semibold))
                    .foregroundStyle(foreground)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    ContentView()
        .environment(SessionStore())
}
