import Charts
import SwiftUI

/// There is no complete public record of Nepali gold rates for 30 years, so the line is the
/// international monthly gold price converted to rupees (no Nepali duty or premium).
/// Recorded Nepali rates are drawn separately, for the years they could be found.
struct GoldPoint: Identifiable, Equatable {
    let date: Date
    let perTola: Double
    var id: Date { date }
}

enum GoldHistory {
    private static let goldURL = URL(string: "https://raw.githubusercontent.com/datasets/gold-prices/main/data/monthly.csv")!
    private static let fxURL = URL(string: "https://api.worldbank.org/v2/country/NPL/indicator/PA.NUS.FCRF?format=json&per_page=100")!

    private static func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        Calendar(identifier: .gregorian).date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    /// FENEGOSIDA day rate on 1 Shrawan (mid July), fine gold per tola, as listed by
    /// merokalam.com/blog/gold-price-history-nepal-10-years. May 2026 is 28 Baisakh 2083.
    static let recorded: [GoldPoint] = [
        (2017, 7, 16, 53_500), (2018, 7, 17, 57_000), (2019, 7, 17, 64_500),
        (2020, 7, 16, 92_700), (2021, 7, 16, 93_200), (2022, 7, 17, 93_600),
        (2023, 7, 17, 112_200), (2024, 7, 16, 147_800), (2025, 7, 17, 192_300),
        (2026, 5, 11, 298_500),
    ].map { GoldPoint(date: day($0.0, $0.1, $0.2), perTola: Double($0.3)) }

    static func estimate(years: Int = 30) async -> [GoldPoint]? {
        async let csv = get(goldURL)
        async let fx = get(fxURL)
        async let live = get(GoldService.forexURL)
        guard let csvData = await csv, let fxData = await fx,
              let json = try? JSONSerialization.jsonObject(with: fxData) as? [Any], json.count > 1,
              let rows = json[1] as? [[String: Any]] else { return nil }

        var yearly: [Int: Double] = [:]      // NPR per USD, annual average
        for row in rows {
            if let year = (row["date"] as? String).flatMap(Int.init),
               let value = row["value"] as? Double { yearly[year] = value }
        }
        struct Forex: Decodable { let rates: [String: Double] }
        let today = await live.flatMap { try? JSONDecoder().decode(Forex.self, from: $0) }?.rates["NPR"]

        let first = Calendar.current.component(.year, from: Date()) - years
        let month = Calendar.current.component(.month, from: Date())
        let points = String(decoding: csvData, as: UTF8.self).split(whereSeparator: \.isNewline)
            .compactMap { line -> GoldPoint? in
                let cells = line.split(separator: ",")
                guard cells.count > 1, let usd = Double(cells[1]) else { return nil }
                let ym = cells[0].split(separator: "-").compactMap { Int($0) }
                guard ym.count == 2, ym[0] > first || (ym[0] == first && ym[1] >= month),
                      let rate = yearly[ym[0]] ?? today else { return nil }
                let tola = usd * rate * GoldUnit.gramsPerTola / GoldUnit.gramsPerTroyOunce
                return GoldPoint(date: day(ym[0], ym[1], 15), perTola: tola)
            }
        return points.isEmpty ? nil : points
    }

    private static func get(_ url: URL) async -> Data? {
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }
}

enum GoldChartUnit: String, CaseIterable, Identifiable {
    case tola = "Per tola", tenGrams = "Per 10 g", gram = "Per gram"
    var id: String { rawValue }
    var factor: Double {
        switch self {
        case .tola: return 1
        case .tenGrams: return 10 / GoldUnit.gramsPerTola
        case .gram: return 1 / GoldUnit.gramsPerTola
        }
    }
}

/// A row of equal-width choices that fills the whole width.
private struct FilterRow<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    let title: (Value) -> String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                let isOn = option == selection
                Button { selection = option } label: {
                    Text(title(option))
                        .font(.callout.weight(isOn ? .semibold : .regular))
                        .foregroundStyle(isOn ? Color.black : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(isOn ? Color(red: 0.94, green: 0.72, blue: 0.04) : .clear,
                                    in: RoundedRectangle(cornerRadius: 8))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 11))
    }
}

struct GoldHistoryView: View {
    /// Today's rate, shown as the newest recorded Nepali point.
    let current: GoldRates?

    @State private var estimate: [GoldPoint] = []
    @State private var failed = false
    @State private var attempt = 0
    @State private var unit = GoldChartUnit.tola
    @State private var years = 30
    @State private var selected: Date?

    private static let gold = Color(red: 0.94, green: 0.72, blue: 0.04)

    private var start: Date { Calendar.current.date(byAdding: .year, value: -years, to: Date())! }
    private var line: [GoldPoint] { estimate.filter { $0.date >= start } }
    private var nepali: [GoldPoint] {
        var all = GoldHistory.recorded
        if let current, !current.isEstimate {
            all.append(GoldPoint(date: current.fetchedAt, perTola: current.fineGoldPerTola))
        }
        return all.filter { $0.date >= start }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Fine gold history (NPR)").font(.headline)
                .frame(maxWidth: .infinity)
            FilterRow(options: GoldChartUnit.allCases, selection: $unit) { $0.rawValue }
            FilterRow(options: [5, 10, 30], selection: $years) { "\($0) years" }

            if line.isEmpty {
                VStack(spacing: 8) {
                    if failed {
                        Text("Could not load the history.")
                        Button("Try again") { attempt += 1 }
                    } else {
                        ProgressView()
                    }
                }
                .frame(maxWidth: .infinity).frame(height: 260)
            } else {
                readout
                chart.frame(height: 260)
            }
            Text("Gold line: estimate from the international monthly price and yearly NPR/USD rate, without Nepali duty or premium, so it is usually below the shop rate. Dots: Nepali rates (mid-July each year from 2017, May 2026 and today). No Nepali record was found for earlier years.")
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .task(id: attempt) {
            failed = false
            if let result = await GoldHistory.estimate() { estimate = result } else { failed = true }
        }
    }

    private func nearest(_ points: [GoldPoint], to date: Date) -> GoldPoint? {
        points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
    }

    private var readout: some View {
        let date = selected ?? line.last?.date ?? Date()
        let point = nearest(line, to: date)
        // Only quote a Nepali rate that is within about six weeks of the cursor.
        let real = nearest(nepali, to: date).flatMap { abs($0.date.timeIntervalSince(date)) < 45 * 86400 ? $0 : nil }
        return VStack(alignment: .leading, spacing: 2) {
            if let point {
                Text("\(point.date.formatted(.dateTime.month(.abbreviated).year())) estimate: \(GoldFormat.rupees(point.perTola * unit.factor))")
                    .font(.title3.weight(.semibold).monospacedDigit())
            }
            Text(real.map { "Nepali rate \($0.date.formatted(.dateTime.day().month(.abbreviated).year())): \(GoldFormat.rupees($0.perTola * unit.factor))" } ?? " ")
                .font(.callout.monospacedDigit())
        }
    }

    private var chart: some View {
        Chart {
            ForEach(line) { p in
                AreaMark(x: .value("Date", p.date), y: .value("NPR", p.perTola * unit.factor))
                    .foregroundStyle(LinearGradient(colors: [Self.gold.opacity(0.4), Self.gold.opacity(0.02)],
                                                    startPoint: .top, endPoint: .bottom))
            }
            ForEach(line) { p in
                LineMark(x: .value("Date", p.date), y: .value("NPR", p.perTola * unit.factor))
                    .foregroundStyle(Self.gold)
            }
            ForEach(nepali) { p in
                PointMark(x: .value("Date", p.date), y: .value("NPR", p.perTola * unit.factor))
                    .foregroundStyle(.primary)
                    .symbolSize(30)
            }
            if let selected {
                RuleMark(x: .value("Date", selected))
                    .foregroundStyle(.secondary)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let v = value.as(Double.self) { Text(GoldFormat.number(v)) }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                let plot = proxy.plotFrame.map { geo[$0] } ?? .zero
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        if case .active(let at) = phase { selected = proxy.value(atX: at.x - plot.minX) }
                        else { selected = nil }
                    }
                    .gesture(DragGesture(minimumDistance: 8)
                        .onChanged { selected = proxy.value(atX: $0.location.x - plot.minX) })
                    .onTapGesture { selected = proxy.value(atX: $0.x - plot.minX) }
            }
        }
    }
}
