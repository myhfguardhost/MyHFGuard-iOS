import SwiftUI

enum AppTab: CaseIterable {
    case learning, appointment, home, chat, profile

    var title: String {
        switch self {
        case .learning: "Learning"
        case .appointment: "Appointment"
        case .home: "Home"
        case .chat: "Chat"
        case .profile: "Profile"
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
    @State private var selected: AppTab = .home

    var body: some View {
        Group {
            switch selected {
            case .learning: LearningView()
            case .appointment: AppointmentView()
            case .home: HomeView()
            case .chat: ChatView()
            case .profile: ProfileView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            AppBottomMenu(selected: $selected)
        }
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
}
