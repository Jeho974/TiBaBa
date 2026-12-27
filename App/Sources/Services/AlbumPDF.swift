import SwiftUI
import TiBaBaCore

/// Album souvenir A4 : couverture, puis une page par souvenir ou photo.
@MainActor enum AlbumPDF {
    struct Page { let day: Day, caption: String, note: String, image: UIImage? }
    static func make(profile: Profile, pages: [Page]) throws -> URL {
        let size = CGSize(width: 595, height: 842), box = CGRect(origin: .zero, size: size)
        let url = URL.temporaryDirectory.appending(path: "Album-TiBaBa.pdf"), preg = profile.pregnancy
        let data = UIGraphicsPDFRenderer(bounds: box).pdfData { ctx in MainActor.assumeIsolated {
            @MainActor func draw<V: View>(_ v: V) {
                ctx.beginPage()
                let r = ImageRenderer(content: v.frame(width: size.width, height: size.height).environment(\.colorScheme, .light)); r.proposedSize = .init(size)
                r.render { _, render in ctx.cgContext.saveGState(); ctx.cgContext.translateBy(x: 0, y: size.height); ctx.cgContext.scaleBy(x: 1, y: -1); render(ctx.cgContext); ctx.cgContext.restoreGState() }
            }
            draw(Cover(profile: profile, pregnancy: preg))
            for (i, p) in pages.enumerated() { draw(Leaf(page: p, term: preg?.status(on: p.day).amenorrhea, number: i + 1)) }
        } }
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }
    private struct Cover: View {
        let profile: Profile, pregnancy: Pregnancy?
        var body: some View {
            ZStack {
                LinearGradient(colors: [Color(hex: 0xFBEDE7), Color(hex: 0xE7D3E6)], startPoint: .top, endPoint: .bottom)
                VStack(spacing: 18) {
                    Spacer(); Image("Logo").resizable().scaledToFit().frame(height: 150)
                    Text(profile.babyName.isEmpty ? "Neuf mois avec toi" : "En t’attendant, \(profile.babyName)").font(.system(size: 38, weight: .medium, design: .serif)).multilineTextAlignment(.center)
                    if let pregnancy { Text("\(pregnancy.conception.formatted(.monthYear).capitalizedFirst) · \(pregnancy.dueDate.formatted(.monthYear))").font(.system(size: 16, design: .serif)) }
                    Spacer(); Text([profile.parentName, profile.partnerName].filter { !$0.isEmpty }.joined(separator: " & ")).font(.system(size: 18, design: .serif)).padding(.bottom, 60)
                }.foregroundStyle(Color(hex: 0x3E2338)).padding(40)
            }
        }
    }
    private struct Leaf: View {
        let page: Page, term: String?, number: Int
        var body: some View {
            ZStack {
                Color(hex: 0xFFFAF7)
                VStack(alignment: .leading, spacing: 14) {
                    Text(term ?? "").font(.system(size: 30, weight: .medium, design: .serif)); Text(page.day.formatted()).font(.system(size: 14)).foregroundStyle(Color(hex: 0x755A6C))
                    if let i = page.image { Image(uiImage: i).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: 500).clipShape(.rect(cornerRadius: 10)) }
                    if !page.caption.isEmpty { Text(page.caption).font(.system(size: 18, weight: .medium, design: .serif)) }
                    if !page.note.isEmpty { Text(page.note).font(.system(size: 15, design: .serif)).lineSpacing(5) }
                    Spacer(minLength: 0); Text("\(number)").font(.system(size: 11)).frame(maxWidth: .infinity)
                }.foregroundStyle(Color(hex: 0x3E2338)).padding(52)
            }
        }
    }
}
