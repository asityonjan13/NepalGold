import SwiftUI
import WidgetKit

@main
struct NepalGoldApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @State private var rates = GoldStore.load().rates

    var body: some View {
        ScrollView {
            GoldHistoryView(current: rates)
                .padding(20)
        }
        .refreshable { await refresh() }
        .task { await refresh() }
    }

    private func refresh() async {
        rates = await GoldService.refresh()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
