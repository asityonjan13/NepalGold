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
            let rates = await GoldService.refresh()
            let next = Date().addingTimeInterval(30 * 60)
            completion(Timeline(entries: [GoldEntry(date: Date(), rates: rates)], policy: .after(next)))
        }
    }
}

struct GoldWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: GoldEntry

    var body: some View {
        Group {
            if family == .systemMedium {
                GoldMediumView(rates: entry.rates)
            } else {
                GoldSummaryView(rates: entry.rates)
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
