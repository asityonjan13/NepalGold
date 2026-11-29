import Foundation

/// Scrapers for the Nepali rate pages. They match on visible text rather than
/// CSS classes so that restyling a page does not break them.
enum GoldParser {
    struct HamroQuote {
        var goldPerTola: Double
        var change: Double?
        var changePercent: Double?
        var silverPerTola: Double?
    }

    struct RamroQuote {
        var goldPerTola: Double
        var goldPer10g: Double?
        var tejabiPerTola: Double?
        var silverPerTola: Double?
    }

    static func plainText(_ html: String) -> String {
        html.replacingOccurrences(of: "<!-- -->", with: "")
            .replacingOccurrences(of: "<[^<>]*>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }

    static func hamroPatro(_ html: String) -> HamroQuote? {
        let text = plainText(html)
        let card = #"Per Tola (?:([+\-−]?) ?([\d.]+) ?% )?Rs ?([\d,]+)(?: (Increase|Decrease) Rs ?([\d,]+))?"#
        guard let gold = groups(#"Gold \(Hallmark\) "# + card, in: text),
              let price = number(gold[3]), plausibleGold(price) else { return nil }

        var change: Double?
        var percent: Double?
        let isDown = gold[4] == "Decrease" || gold[1] == "-" || gold[1] == "−"
        if let amount = number(gold[5]) { change = isDown ? -amount : amount }
        if let p = number(gold[2]) { percent = isDown ? -p : p }

        let silver = groups("Silver " + card, in: text).flatMap { number($0[3]) }
        return HamroQuote(goldPerTola: price, change: change, changePercent: percent,
                          silverPerTola: silver.flatMap { plausibleSilver($0) ? $0 : nil })
    }

    static func ramroPatro(_ html: String) -> RamroQuote? {
        let text = plainText(html)
        func rate(_ metal: String, _ unit: String) -> Double? {
            groups(metal + #" ?per "# + unit + #" ?NRS ?([\d.,]+)"#, in: text).flatMap { number($0[1]) }
        }
        let fine = #"FINE GOLD \(9999\)"#
        guard let tola = rate(fine, "1 tola"), plausibleGold(tola) else { return nil }
        return RamroQuote(
            goldPerTola: tola,
            goldPer10g: rate(fine, "10 grm").flatMap { plausibleGold($0) ? $0 : nil },
            tejabiPerTola: rate("TEJABI GOLD", "1 tola").flatMap { plausibleGold($0) ? $0 : nil },
            silverPerTola: rate("SILVER", "1 tola").flatMap { plausibleSilver($0) ? $0 : nil })
    }

    // Guards against picking up a stray number after a page redesign.
    static func plausibleGold(_ v: Double) -> Bool { (50_000...1_000_000).contains(v) }
    static func plausibleSilver(_ v: Double) -> Bool { (500...50_000).contains(v) }

    private static func number(_ s: String) -> Double? {
        Double(s.replacingOccurrences(of: ",", with: ""))
    }

    /// Capture groups of the first match; unmatched optional groups are "".
    private static func groups(_ pattern: String, in text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
        else { return nil }
        return (0..<match.numberOfRanges).map { i in
            Range(match.range(at: i), in: text).map { String(text[$0]) } ?? ""
        }
    }
}
