import SwiftUI

struct GoldBackground: View {
    var body: some View {
        LinearGradient(
            colors: [Color(red: 0.20, green: 0.12, blue: 0.03),
                     Color(red: 0.45, green: 0.27, blue: 0.04),
                     Color(red: 0.74, green: 0.50, blue: 0.10)],
            startPoint: .top, endPoint: .bottom)
    }
}

/// Left-hand column: the whole small widget, and half of the medium one.
struct GoldSummaryView: View {
    let rates: GoldRates?
    /// The widget's sync button; the app has its own refresh button.
    var accessory: AnyView? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("KATHMANDU • GOLD")
                .font(.system(size: 11, weight: .semibold))
                .opacity(0.85)

            Text(rates.map { GoldFormat.rupees($0.fineGoldPerTola) } ?? "Rs —")
                .font(.system(size: 30, weight: .medium, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .padding(.top, 2)
                .invalidatableContent()

            Text("per tola")
                .font(.system(size: 11))
                .opacity(0.7)

            changeLine
                .padding(.top, 5)

            Spacer(minLength: 4)

            HStack(alignment: .bottom, spacing: 4) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Fine Gold (24K)")
                        .font(.system(size: 12, weight: .semibold))
                    Text(footer)
                        .font(.system(size: 10))
                        .opacity(0.75)
                        .minimumScaleFactor(0.7)
                        .invalidatableContent()
                }
                Spacer(minLength: 0)
                accessory
            }
        }
        .lineLimit(1)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    @ViewBuilder private var changeLine: some View {
        if let rates, let text = GoldFormat.change(rates), let change = rates.change {
            HStack(spacing: 3) {
                Image(systemName: change > 0 ? "arrow.up" : change < 0 ? "arrow.down" : "minus")
                    .font(.system(size: 10, weight: .bold))
                Text(text)
                    .font(.system(size: 12, weight: .semibold))
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(change > 0 ? Color(red: 0.62, green: 1.0, blue: 0.66)
                             : change < 0 ? Color(red: 1.0, green: 0.68, blue: 0.63) : .white)
        } else {
            Text(rates?.isEstimate == true ? "Estimated rate" : "Change unavailable")
                .font(.system(size: 12))
                .opacity(0.8)
        }
    }

    private var footer: String {
        guard let rates else { return "Waiting for data" }
        return (rates.isEstimate ? "Est. · " : "Updated ") + GoldFormat.updated(rates.fetchedAt)
    }
}

struct GoldBreakdownView: View {
    let rates: GoldRates?

    var body: some View {
        VStack(spacing: 0) {
            row("Fine Gold", "per 10 g", rates?.fineGoldPer10g)
            divider
            row("Tejabi Gold", "per tola", rates?.tejabiPerTola)
            divider
            row("Silver", "per tola", rates?.silverPerTola)
        }
        .foregroundStyle(.white)
        .frame(maxHeight: .infinity)
    }

    private var divider: some View {
        Rectangle().fill(.white.opacity(0.22)).frame(height: 0.5)
    }

    private func row(_ title: String, _ unit: String, _ value: Double?) -> some View {
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 12, weight: .semibold))
                Text(unit).font(.system(size: 10)).opacity(0.7)
            }
            Spacer(minLength: 4)
            Text(GoldFormat.rupees(value))
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.7)
        }
        .lineLimit(1)
        .frame(maxHeight: .infinity)
    }
}

struct GoldMediumView: View {
    let rates: GoldRates?
    var accessory: AnyView? = nil

    var body: some View {
        HStack(spacing: 14) {
            GoldSummaryView(rates: rates, accessory: accessory)
            GoldBreakdownView(rates: rates)
        }
    }
}
