import SwiftUI
import WidgetKit

@main
struct NepalGoldApp: App {
    var body: some Scene {
        Window("NepalGold", id: "main") {
            ContentView()
        }
        .windowResizability(.contentSize)
    }
}

struct ContentView: View {
    @State private var rates = GoldStore.load().rates

    var body: some View {
        ScrollView {
            GoldHistoryView(current: rates)
                .padding(20)
        }
        .frame(width: 640)
        .frame(minHeight: 480, idealHeight: 560)
        .task { await refresh() }
    }

    private func refresh() async {
        rates = await GoldService.refresh()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
