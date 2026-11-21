import SwiftUI

/// Temporary page used until each screen is designed.
struct PlaceholderPage: View {
    let title: String
    let systemImage: String
    let note: String

    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label(title, systemImage: systemImage)
            } description: {
                Text(note)
            }
            .navigationTitle(title)
        }
    }
}
