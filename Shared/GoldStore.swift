import Foundation
#if os(macOS)
import Security
#endif

struct GoldCache: Codable {
    var rates: GoldRates?
    /// Kathmandu day ("yyyy-MM-dd") to fine gold per tola, from Nepali sources only.
    var history: [String: Double] = [:]
    /// Local market price divided by international spot, learned while Nepali sources work.
    var goldPremium: Double?
    var silverPremium: Double?
}

/// Uses the App Group when the build is signed with one, and always keeps a copy in the
/// process's own defaults so offline data survives without it (ad-hoc builds).
enum GoldStore {
    private static let key = "goldCache.v1"

    /// Read from the signature, because macOS requires a team-prefixed name. Opening a
    /// group the signature does not grant makes macOS raise a privacy prompt.
    static let appGroup: String? = {
        #if os(macOS)
        guard let task = SecTaskCreateFromSelf(nil),
              let value = SecTaskCopyValueForEntitlement(
                task, "com.apple.security.application-groups" as CFString, nil)
        else { return nil }
        return (value as? [String])?.first
        #else
        // The iPhone build has no App Group: the app and widget each keep their own cache.
        return nil
        #endif
    }()

    private static var stores: [UserDefaults] {
        [appGroup.flatMap { UserDefaults(suiteName: $0) }, UserDefaults.standard].compactMap { $0 }
    }

    static func load() -> GoldCache {
        stores
            .compactMap { $0.data(forKey: key) }
            .compactMap { try? JSONDecoder().decode(GoldCache.self, from: $0) }
            .max { ($0.rates?.fetchedAt ?? .distantPast) < ($1.rates?.fetchedAt ?? .distantPast) }
            ?? GoldCache()
    }

    static func save(_ cache: GoldCache) {
        guard let data = try? JSONEncoder().encode(cache) else { return }
        stores.forEach { $0.set(data, forKey: key) }
    }

    static func dayKey(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Kathmandu")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}
