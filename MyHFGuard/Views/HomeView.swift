import SwiftUI

struct HomeView: View {
    var body: some View {
        PlaceholderPage(
            title: "Home",
            systemImage: "house.fill",
            note: "Today's summary: steps, heart rate, blood pressure, water and medicine."
        )
    }
}

#Preview {
    HomeView()
}
