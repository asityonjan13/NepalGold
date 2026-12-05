import Foundation

enum GoldUnit {
    static let gramsPerTola = 11.6638
    static let gramsPerTroyOunce = 31.1034768

    static func per10g(fromTola tola: Double) -> Double { tola / gramsPerTola * 10 }
}

/// One set of rates, all in NPR.
struct GoldRates: Codable, Equatable {
    var fineGoldPerTola: Double
    var fineGoldPer10g: Double
    var tejabiPerTola: Double?
    var silverPerTola: Double?
    /// Change from the previous trading day, per tola.
    var change: Double?
    var changePercent: Double?
    var source: String
    /// True when derived from international spot prices instead of a Nepali source.
    var isEstimate: Bool
    var fetchedAt: Date

    static let sample = GoldRates(
        fineGoldPerTola: 246_100, fineGoldPer10g: 210_990,
        tejabiPerTola: 225_592, silverPerTola: 3_195,
        change: 3_300, changePercent: 1.4,
        source: "Sample", isEstimate: false, fetchedAt: Date())
}

enum GoldFormat {
    /// Nepali/Indian digit grouping: 2,46,100
    static func number(_ value: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_IN")
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: value)) ?? String(Int(value))
    }

    static func rupees(_ value: Double?) -> String {
        guard let value else { return "—" }
        return "Rs " + number(value)
    }

    static func change(_ rates: GoldRates) -> String? {
        guard let change = rates.change else { return nil }
        if change == 0 { return "No change" }
        let sign = change > 0 ? "+" : "−"
        var text = "\(sign)Rs \(number(abs(change)))"
        if let pct = rates.changePercent {
            text += String(format: " (%@%.1f%%)", sign, abs(pct))
        }
        return text
    }

    static func updated(_ date: Date, now: Date = Date()) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = Calendar.current.isDate(date, inSameDayAs: now) ? "h:mm:ss a" : "d MMM, h:mm a"
        return f.string(from: date)
    }
}
