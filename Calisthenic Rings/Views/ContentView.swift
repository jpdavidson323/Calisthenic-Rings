import SwiftUI

// MARK: - Content View

struct ContentView: View {
    @State private var selectedTab: Int = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            TemplateGridView()
                .tabItem {
                    Label("Workout", systemImage: "dumbbell")
                }
                .tag(0)

            HistoryView()
                .tabItem {
                    Label("History", systemImage: "calendar")
                }
                .tag(1)
        }
        .tint(AppPalette.accent)
    }
}

#Preview {
    ContentView()
        .environmentObject(AppStore())
}
