import Foundation

/// Order of preference:
/// 1. Ramro Patro (all rates) merged with Hamro Patro (daily change)
/// 2. A cached Nepali quote younger than `freshWindow`
/// 3. Estimate from international XAU/XAG spot and USD/NPR
/// 4. Whatever is cached
enum GoldService {
    static let hamroURL = URL(string: "https://www.hamropatro.com/en/gold")!
    static let ramroURL = URL(string: "https://ramropatro.com/gold")!
    static let goldSpotURL = URL(string: "https://api.gold-api.com/price/XAU")!
    static let silverSpotURL = URL(string: "https://api.gold-api.com/price/XAG")!
    static let forexURL = URL(string: "https://open.er-api.com/v6/latest/USD")!

    /// Nepali rates are set once a day, so a recent real quote beats an estimate.
    static let freshWindow: TimeInterval = 12 * 3600

    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        // Widget extensions get little run time, so fail fast.
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = ["User-Agent": "Mozilla/5.0 (Macintosh) NepalGold/1.0"]
        return URLSession(configuration: config)
    }()

    /// Fetches, updates the cache and returns the best rates available.
    /// Returns nil only when everything failed and nothing was ever cached.
    @discardableResult
    static func refresh(now: Date = Date()) async -> GoldRates? {
        var cache = GoldStore.load()

        async let nepali = fetchNepali(now: now)
        async let spot = fetchInternational()
        let (local, intl) = await (nepali, spot)

        if var rates = local {
            if rates.change == nil { applyHistoryChange(&rates, history: cache.history, now: now) }
            cache.history[GoldStore.dayKey(now)] = rates.fineGoldPerTola
            for old in cache.history.keys.sorted().dropLast(30) { cache.history[old] = nil }
            if let intl {
                cache.goldPremium = premium(rates.fineGoldPerTola, over: intl.goldPerTola) ?? cache.goldPremium
                if let silver = rates.silverPerTola, let base = intl.silverPerTola {
                    cache.silverPremium = premium(silver, over: base) ?? cache.silverPremium
                }
            }
            cache.rates = rates
        } else if let cached = cache.rates, !cached.isEstimate,
                  now.timeIntervalSince(cached.fetchedAt) < freshWindow {
            return cached
        } else if let intl {
            let tola = intl.goldPerTola * (cache.goldPremium ?? 1)
            cache.rates = GoldRates(
                fineGoldPerTola: tola,
                fineGoldPer10g: GoldUnit.per10g(fromTola: tola),
                tejabiPerTola: nil,
                silverPerTola: intl.silverPerTola.map { $0 * (cache.silverPremium ?? 1) },
                change: nil, changePercent: nil,
                source: cache.goldPremium == nil ? "International spot" : "Spot + local premium",
                isEstimate: true, fetchedAt: now)
        } else {
            return cache.rates
        }

        GoldStore.save(cache)
        return cache.rates
    }

    static func fetchNepali(now: Date) async -> GoldRates? {
        async let ramroPage = text(ramroURL)
        async let hamroPage = text(hamroURL)
        let ramro = await ramroPage.flatMap(GoldParser.ramroPatro)
        let hamro = await hamroPage.flatMap(GoldParser.hamroPatro)

        guard let tola = ramro?.goldPerTola ?? hamro?.goldPerTola else { return nil }
        // Only borrow the change figure when both sites agree on today's price.
        let agrees = hamro?.goldPerTola == tola
        let names = [ramro != nil ? "Ramro Patro" : nil,
                     hamro != nil && (ramro == nil || agrees) ? "Hamro Patro" : nil]
        return GoldRates(
            fineGoldPerTola: tola,
            fineGoldPer10g: ramro?.goldPer10g ?? GoldUnit.per10g(fromTola: tola),
            tejabiPerTola: ramro?.tejabiPerTola,
            silverPerTola: ramro?.silverPerTola ?? hamro?.silverPerTola,
            change: agrees ? hamro?.change : nil,
            changePercent: agrees ? hamro?.changePercent : nil,
            source: names.compactMap { $0 }.joined(separator: " + "),
            isEstimate: false, fetchedAt: now)
    }

    /// International spot converted to NPR per tola, with no local duty or premium.
    static func fetchInternational() async -> (goldPerTola: Double, silverPerTola: Double?)? {
        struct Spot: Decodable { let price: Double }
        struct Forex: Decodable { let rates: [String: Double] }

        async let goldData = data(goldSpotURL)
        async let silverData = data(silverSpotURL)
        async let forexData = data(forexURL)

        let decoder = JSONDecoder()
        guard let gold = await goldData.flatMap({ try? decoder.decode(Spot.self, from: $0) }),
              let forex = await forexData.flatMap({ try? decoder.decode(Forex.self, from: $0) }),
              let npr = forex.rates["NPR"], npr > 0, gold.price > 0
        else { return nil }

        let factor = GoldUnit.gramsPerTola / GoldUnit.gramsPerTroyOunce * npr
        let silver = await silverData.flatMap { try? decoder.decode(Spot.self, from: $0) }
        return (gold.price * factor, silver.map { $0.price * factor })
    }

    private static func premium(_ local: Double, over spot: Double) -> Double? {
        guard spot > 0 else { return nil }
        let ratio = local / spot
        return (0.8...1.7).contains(ratio) ? ratio : nil
    }

    private static func applyHistoryChange(_ rates: inout GoldRates, history: [String: Double], now: Date) {
        let today = GoldStore.dayKey(now)
        guard let day = history.keys.filter({ $0 < today }).max(),
              let previous = history[day], previous > 0 else { return }
        rates.change = rates.fineGoldPerTola - previous
        rates.changePercent = (rates.fineGoldPerTola - previous) / previous * 100
    }

    private static func data(_ url: URL) async -> Data? {
        guard let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }

    private static func text(_ url: URL) async -> String? {
        await data(url).map { String(decoding: $0, as: UTF8.self) }
    }
}
