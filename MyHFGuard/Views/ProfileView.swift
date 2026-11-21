import SwiftUI

struct ProfileView: View {
    @Environment(SessionStore.self) private var sessionStore

    var body: some View {
        NavigationStack {
            List {
                Section("Account") {
                    LabeledContent("User ID", value: sessionStore.session?.assignedUserId.uppercased() ?? "-")
                }
                Section {
                    Button("Sign Out", role: .destructive) {
                        sessionStore.signOut()
                    }
                }
            }
            .navigationTitle("Profile")
        }
    }
}

#Preview {
    ProfileView()
        .environment(SessionStore())
}
