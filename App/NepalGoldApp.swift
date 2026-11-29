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
    @State private var isLoading = false
    @State private var failed = false

    var body: some View {
        VStack(spacing: 14) {
            GoldMediumView(rates: rates)
                .padding(16)
                .frame(width: 344, height: 164)
                .background(GoldBackground())
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

            Text(status)
                .font(.caption)
                .foregroundStyle(.secondary)

            Button(isLoading ? "Refreshing…" : "Refresh now") {
                Task { await refresh() }
            }
            .disabled(isLoading)

            Text("To add the widget: Control-click the desktop → Edit Widgets… → search “Nepal Gold”.")
                .font(.callout)
                .multilineTextAlignment(.center)
        }
        .padding(20)
        .frame(width: 384)
        .task { await refresh() }
    }

    private var status: String {
        if failed { return "Could not fetch any rates. Check your internet connection." }
        guard let rates else { return "Loading…" }
        return "Source: \(rates.source) · fetched \(GoldFormat.updated(rates.fetchedAt))"
    }

    private func refresh() async {
        isLoading = true
        let result = await GoldService.refresh()
        failed = result == nil
        rates = result
        isLoading = false
        WidgetCenter.shared.reloadAllTimelines()
    }
}
