import AppIntents
import SwiftUI
import WidgetKit

struct GoldEntry: TimelineEntry {
    let date: Date
    let rates: GoldRates?
}

struct GoldProvider: TimelineProvider {
    func placeholder(in context: Context) -> GoldEntry {
        GoldEntry(date: Date(), rates: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (GoldEntry) -> Void) {
        // The widget gallery must render immediately, so no network here.
        let cached = GoldStore.load().rates
        completion(GoldEntry(date: Date(), rates: cached ?? (context.isPreview ? .sample : nil)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GoldEntry>) -> Void) {
        Task {
            let synced = UserDefaults.standard.object(forKey: SyncGoldIntent.lastSyncKey) as? Date
            let justSynced = synced.map { Date().timeIntervalSince($0) < 10 } ?? false
            var rates = justSynced ? GoldStore.load().rates : nil
            if rates == nil { rates = await GoldService.refresh() }
            let next = Date().addingTimeInterval(30 * 60)
            completion(Timeline(entries: [GoldEntry(date: Date(), rates: rates)], policy: .after(next)))
        }
    }
}

struct SyncGoldIntent: AppIntent {
    static let title: LocalizedStringResource = "Sync Gold Rates"
    static let lastSyncKey = "lastButtonSync"

    // Fetch here, while the widget shows its "updating" effect. WidgetKit then
    // reloads the timeline, which draws these rates without fetching again.
    func perform() async throws -> some IntentResult {
        await GoldService.refresh()
        UserDefaults.standard.set(Date(), forKey: Self.lastSyncKey)
        return .result()
    }
}

struct SyncButton: View {
    var body: some View {
        Button(intent: SyncGoldIntent()) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(.white.opacity(0.25), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sync gold rates")
    }
}

struct GoldWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: GoldEntry

    var body: some View {
        Group {
            if family == .systemMedium {
                GoldMediumView(rates: entry.rates, accessory: AnyView(SyncButton()))
            } else {
                GoldSummaryView(rates: entry.rates, accessory: AnyView(SyncButton()))
            }
        }
        .containerBackground(for: .widget) { GoldBackground() }
    }
}

struct NepalGoldWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NepalGoldWidget", provider: GoldProvider()) { entry in
            GoldWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Nepal Gold")
        .description("Today's gold and silver rates in Nepal.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct NepalGoldWidgetBundle: WidgetBundle {
    var body: some Widget {
        NepalGoldWidget()
    }
}
