import SwiftUI

/// Dev check: fetches live data, prints it, and renders both widget sizes to PNG.
/// Run with ./check.sh
@main
struct Check {
    @MainActor
    static func main() async {
        let local = await GoldService.fetchNepali(now: Date())
        let intl = await GoldService.fetchInternational()
        print("Nepali sources:", local.map { "\($0)" } ?? "FAILED")
        print("International (NPR/tola):", intl.map { "gold \($0.goldPerTola), silver \($0.silverPerTola ?? -1)" } ?? "FAILED")

        // Parser cases the live page may not show today.
        let down = #"<b>Gold (Hallmark)</b><span>Per Tola</span><i>-<!-- -->0.5<!-- -->%</i><p>Rs 2,40,000</p><p>Decrease Rs 1,200</p>"#
        let q = GoldParser.hamroPatro(down)
        precondition(q?.change == -1200 && q?.changePercent == -0.5, "decrease parsing: \(String(describing: q))")
        precondition(GoldParser.ramroPatro("<p>redesigned page</p>") == nil)
        precondition(GoldFormat.rupees(246_100) == "Rs 2,46,100")
        print("Parser and format checks passed")

        guard let rates = local else { exit(1) }
        let out = URL(fileURLWithPath: CommandLine.arguments[1])
        var dropped = rates
        dropped.change = -1200; dropped.changePercent = -0.5
        dropped.tejabiPerTola = nil; dropped.isEstimate = true
        render(GoldSummaryView(rates: rates), 170, 170, out.appendingPathComponent("small.png"))
        render(GoldMediumView(rates: rates), 364, 170, out.appendingPathComponent("medium.png"))
        render(GoldMediumView(rates: dropped), 364, 170, out.appendingPathComponent("medium-estimate.png"))
    }

    @MainActor
    static func render(_ view: some View, _ w: CGFloat, _ h: CGFloat, _ url: URL) {
        let renderer = ImageRenderer(content: view.padding(16).frame(width: w, height: h)
            .background(GoldBackground())
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)))
        renderer.scale = 2
        guard let image = renderer.cgImage,
              let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        else { return print("render failed", url.lastPathComponent) }
        try? png.write(to: url)
    }
}
