import Charts
import SwiftData
import SwiftUI
import TiBaBaCore

struct JournalView: View {
    enum Page: String, CaseIterable { case story = "Récit", trends = "Tendances", album = "Album" }
    enum Filter: String, CaseIterable { case all = "Tout", notes = "Notes", memories = "Souvenirs", photos = "Photos", body = "Corps", symptoms = "Symptômes" }
    @Environment(AppModel.self) private var model
    let profile: Profile, pregnancy: Pregnancy
    @Query(sort: \JournalEntry.date, order: .reverse) private var entries: [JournalEntry]
    @Query(sort: \Photo.date) private var photos: [Photo]
    @State private var page: Page = .story
    @State private var filter: Filter = .all
    @State private var search = ""
    @State private var editor: JournalTarget?

    private var shown: [JournalEntry] {
        entries.filter { e in
            let ok = switch filter { case .all: true; case .notes: !e.note.isEmpty; case .memories: e.isMemory; case .photos: !e.photos.isEmpty; case .body: e.weightKg != nil || e.systolic != nil || e.sleepHours != nil; case .symptoms: !e.symptoms.isEmpty || (e.nausea ?? 0) > 0 || (e.pain ?? 0) > 0 }
            guard ok, !search.isEmpty else { return ok }
            return Format.searchKey(e.note + " " + e.symptoms.joined(separator: " ")).contains(Format.searchKey(search))
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    Picker("Affichage", selection: $page.animation(.snappy)) { ForEach(Page.allCases, id: \.self) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented).accessibilityIdentifier("journalMode")
                    switch page {
                    case .story: story
                    case .trends: TrendsView(entries: entries, pregnancy: pregnancy)
                    case .album: AlbumView(profile: profile, pregnancy: pregnancy, entries: entries, photos: photos)
                    }
                }.padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 30)
            }
            .paper().navigationTitle("Journal")
            .searchable(text: $search, prompt: "Chercher dans le journal")
            .toolbar { ToolbarItem(placement: .primaryAction) { Button { editor = .new } label: { Image(systemName: "square.and.pencil") }.accessibilityLabel("Écrire").accessibilityIdentifier("addEntry") } }
            .sheet(item: $editor) { JournalEditor(target: $0) }
        }
    }

    @ViewBuilder private var story: some View {
        MoodBar { editor = .mood($0) }
        ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Filter.allCases, id: \.self) { f in
            Button { withAnimation(.snappy) { filter = f } } label: { Text(f.rawValue).font(.subheadline.weight(.semibold)).foregroundStyle(filter == f ? .white : Tint.ink).padding(.horizontal, 15).frame(minHeight: 44).background(filter == f ? Tint.roseFill : Tint.surface, in: .capsule) }.buttonStyle(PressStyle()).accessibilityAddTraits(filter == f ? .isSelected : [])
        } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20)
        if shown.isEmpty {
            EmptyState(art: "tool-carnet", title: entries.isEmpty ? "Votre histoire commence ici" : "Aucune page ne correspond", text: entries.isEmpty ? "Une émotion, un chiffre, une photo : quelques secondes suffisent." : "Essayez un autre filtre ou un autre mot.", button: entries.isEmpty ? ("Écrire ma première page", { editor = .new }) : nil)
        }
        ForEach(shown) { e in Button { editor = .edit(e) } label: { EntryPage(entry: e, pregnancy: pregnancy) }.buttonStyle(PressStyle()) }
    }
}

private struct MoodBar: View {
    let pick: (Int) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Comment vous sentez-vous ?").font(.display(.title2)).ink()
            HStack(alignment: .top, spacing: 6) { ForEach(1..<6) { i in Button { pick(i) } label: { VStack(spacing: 7) { MoodFace(value: i).frame(maxWidth: 50); Text(MoodFace.names[i - 1]).font(.caption2.weight(.medium)).inkSoft().lineLimit(1).minimumScaleFactor(0.7).dynamicTypeSize(...DynamicTypeSize.xLarge) }.frame(maxWidth: .infinity) }.buttonStyle(PressStyle()).accessibilityLabel(MoodFace.names[i - 1]).accessibilityIdentifier("mood\(i)") } }
        }.padding(.vertical, 6)
    }
}

private struct EntryPage: View {
    @Environment(\.lifeLine) private var life
    let entry: JournalEntry, pregnancy: Pregnancy
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                if let m = entry.mood { MoodFace(value: m).frame(width: 40) }
                VStack(alignment: .leading, spacing: 2) { Text(entry.date.day.formatted(.full).capitalizedFirst).font(.display(.headline)).ink(); Text(life.label(entry.date.day)).font(.caption).inkSoft() }
                Spacer(); if entry.isMemory { Image(systemName: "bookmark.fill").foregroundStyle(Tint.rose).accessibilityLabel("Souvenir") }
            }
            if let p = entry.photos.first, let i = UIImage(data: p.data) { Image(uiImage: i).resizable().scaledToFill().frame(height: 210).frame(maxWidth: .infinity).clipShape(.rect(cornerRadius: 18, style: .continuous)).accessibilityLabel(p.caption.isEmpty ? "Photo" : p.caption) }
            if !entry.note.isEmpty { Text(entry.note).font(.system(.body, design: .serif)).ink().lineSpacing(5).multilineTextAlignment(.leading) }
            Flow(spacing: 14) { ForEach(facts, id: \.1) { icon, t in Label(t, systemImage: icon).font(.footnote).inkSoft().labelStyle(.titleAndIcon) } }
            if !entry.symptoms.isEmpty { Flow(spacing: 6) { ForEach(entry.symptoms, id: \.self) { Tag(text: $0, fill: Tint.sand, color: Tint.clay) } } }
        }.padding(18).frame(maxWidth: .infinity, alignment: .leading).surface().accessibilityElement(children: .combine)
    }
    private var facts: [(String, String)] {
        var f: [(String, String)] = []
        if let w = entry.weightKg { f.append(("scalemass", "\(Format.decimal(w, 1)) kg")) }
        if let s = entry.systolic, let d = entry.diastolic { f.append(("heart", "\(s)/\(d) mmHg")) }
        if let s = entry.sleepHours { f.append(("moon", "\(Format.decimal(s, 1)) h de sommeil")) }
        return f
    }
}

/// Courbes tactiles : on fait glisser le doigt pour lire une valeur.
struct TrendsView: View {
    @Environment(\.lifeLine) private var life
    enum Metric: String, CaseIterable, Identifiable {
        case weight = "Poids", pressure = "Tension", sleep = "Sommeil", mood = "Humeur", energy = "Énergie", fatigue = "Fatigue", nausea = "Nausées", pain = "Douleurs"
        var id: String { rawValue }
        var unit: String { switch self { case .weight: "kg"; case .pressure: "mmHg"; case .sleep: "h"; default: "sur 5" } }
        var color: Color { switch self { case .weight, .pain: Tint.rose; case .pressure, .mood: Tint.mauve; case .sleep, .energy: Tint.sage; case .fatigue, .nausea: Tint.clay } }
    }
    let entries: [JournalEntry], pregnancy: Pregnancy
    @State private var metric: Metric = .weight
    @State private var compare: Metric?
    @State private var span = 90
    @State private var touched: Date?

    private func value(_ e: JournalEntry, _ m: Metric) -> Double? {
        switch m { case .weight: e.weightKg; case .pressure: e.systolic.map(Double.init); case .sleep: e.sleepHours; case .mood: e.mood.map(Double.init); case .energy: e.energy.map(Double.init); case .fatigue: e.fatigue.map(Double.init); case .nausea: e.nausea.map(Double.init); case .pain: e.pain.map(Double.init) }
    }
    private func series(_ m: Metric) -> [(date: Date, value: Double, low: Double?)] {
        let end = entries.first?.date ?? .now, from = end.addingTimeInterval(-Double(span) * 86400)
        return entries.filter { span == 0 || $0.date >= from }.compactMap { e in value(e, m).map { (e.date, $0, m == .pressure ? e.diastolic.map(Double.init) : nil) } }.reversed()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ScrollView(.horizontal) { HStack(spacing: 20) { ForEach(Metric.allCases) { m in
                Button { withAnimation(.snappy) { metric = m; if compare == m { compare = nil }; touched = nil } } label: { VStack(spacing: 6) { Text(m.rawValue).font(.display(.title3, metric == m ? .semibold : .regular)).foregroundStyle(metric == m ? Tint.ink : Tint.inkSoft); Capsule().fill(metric == m ? m.color : .clear).frame(height: 3) }.frame(minHeight: 44) }.buttonStyle(.plain).accessibilityAddTraits(metric == m ? .isSelected : [])
            } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20).sensoryFeedback(.selection, trigger: metric)
            let s = series(metric)
            if s.count < 2 {
                EmptyState(art: "tool-carnet", title: "La courbe se dessinera ici", text: "Notez au moins deux valeurs dans votre journal pour voir l’évolution.")
            } else {
                headline(s)
                chart(metric, s, height: 250)
                Picker("Période", selection: $span.animation(.snappy)) { Text("1 mois").tag(30); Text("3 mois").tag(90); Text("Tout").tag(0) }.pickerStyle(.segmented)
                HStack { Text("Comparer avec").font(.headline).ink(); Spacer(); Picker("Comparer avec", selection: $compare.animation(.snappy)) { Text("Aucune").tag(Metric?.none); ForEach(Metric.allCases.filter { $0 != metric }) { Text($0.rawValue).tag(Metric?.some($0)) } } }
                if let c = compare { let t = series(c); if t.count > 1 { chart(c, t, height: 150) } else { Text("Pas assez de valeurs pour \(c.rawValue.lowercased()).").font(.subheadline).inkSoft() } }
                Notice(text: "Ces courbes vous aident à parler avec votre soignant. TiBaBa ne les interprète pas.")
            }
        }
    }
    private func headline(_ s: [(date: Date, value: Double, low: Double?)]) -> some View {
        let p = touched.flatMap { t in s.min { abs($0.date.timeIntervalSince(t)) < abs($1.date.timeIntervalSince(t)) } } ?? s.last!
        let diff = p.value - s.first!.value, digits = metric == .weight || metric == .sleep ? 1 : 0
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) { Text(p.low.map { "\(Int(p.value))/\(Int($0))" } ?? Format.decimal(p.value, digits)).font(.system(size: 46, weight: .medium, design: .serif)).foregroundStyle(metric.color).contentTransition(.numericText()); Text(metric.unit).font(.headline).inkSoft() }
            Text("\(p.date.day.formatted(.dayMonth)) · \(life.label(p.date.day))" + (metric == .weight && abs(diff) >= 0.05 ? " · \(diff > 0 ? "+" : "−")\(Format.decimal(abs(diff), 1)) kg sur la période" : "")).font(.subheadline).inkSoft()
        }.accessibilityElement(children: .combine)
    }
    private func chart(_ m: Metric, _ s: [(date: Date, value: Double, low: Double?)], height: CGFloat) -> some View {
        let lo = s.map { $0.low ?? $0.value }.min()!, hi = s.map(\.value).max()!, level = m.unit == "sur 5", pad = max(1, (hi - lo) * 0.25)
        let range = level ? 0...5.2 : (lo - pad)...(hi + pad)
        return VStack(alignment: .leading, spacing: 8) {
            Text("\(m.rawValue) (\(m.unit))").font(.caption.weight(.semibold)).foregroundStyle(m.color)
            Chart {
                ForEach(s, id: \.date) { p in
                    if level { BarMark(x: .value("Date", p.date), y: .value(m.rawValue, p.value), width: 9).foregroundStyle(m.color.gradient).cornerRadius(5) }
                    else {
                        if p.low == nil { AreaMark(x: .value("Date", p.date), yStart: .value("Base", range.lowerBound), yEnd: .value(m.rawValue, p.value)).interpolationMethod(.monotone).foregroundStyle(LinearGradient(colors: [m.color.opacity(0.28), m.color.opacity(0)], startPoint: .top, endPoint: .bottom)) }
                        LineMark(x: .value("Date", p.date), y: .value(m.rawValue, p.value), series: .value("Série", "a")).interpolationMethod(.monotone).foregroundStyle(m.color).lineStyle(.init(lineWidth: 3, lineCap: .round))
                        PointMark(x: .value("Date", p.date), y: .value(m.rawValue, p.value)).foregroundStyle(m.color).symbolSize(26)
                        if let l = p.low { LineMark(x: .value("Date", p.date), y: .value("Minimale", l), series: .value("Série", "b")).interpolationMethod(.monotone).foregroundStyle(m.color.opacity(0.55)).lineStyle(.init(lineWidth: 3, lineCap: .round, dash: [2, 6])) }
                    }
                }
                if let touched, let p = s.min(by: { abs($0.date.timeIntervalSince(touched)) < abs($1.date.timeIntervalSince(touched)) }) { RuleMark(x: .value("Date", p.date)).foregroundStyle(Tint.inkSoft.opacity(0.5)).lineStyle(.init(lineWidth: 1)); PointMark(x: .value("Date", p.date), y: .value(m.rawValue, p.value)).foregroundStyle(m.color).symbolSize(130) }
            }
            .chartYScale(domain: range).chartXSelection(value: $touched)
            .chartPlotStyle { $0.padding(.leading, 14) }
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated).locale(Locale(identifier: "fr_FR"))).foregroundStyle(Tint.inkSoft) } }
            .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in AxisGridLine().foregroundStyle(Tint.line); AxisValueLabel().foregroundStyle(Tint.inkSoft) } }.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .frame(height: height).sensoryFeedback(.selection, trigger: touched.map { Day($0) })
        }
    }
}

private struct AlbumView: View {
    @Environment(\.lifeLine) private var life
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    let profile: Profile, pregnancy: Pregnancy, entries: [JournalEntry], photos: [Photo]
    @State private var share: URL?
    @State private var working = false
    @State private var big: Photo?
    private var belly: [Photo] { photos.filter { $0.kind == "belly" } }
    private var weeks: [(String, [Photo])] { Dictionary(grouping: photos) { life.chapter($0.date.day) }.sorted { ($0.value.last?.date ?? .distantPast) > ($1.value.last?.date ?? .distantPast) }.map { ($0.key, $0.value) } }

    var body: some View {
        if photos.isEmpty && !entries.contains(where: \.isMemory) {
            EmptyState(art: "tool-appareil", title: "Un album qui grandit avec vous", text: "Ajoutez une photo de ventre ou d’échographie depuis une page du journal. TiBaBa les range par semaine.")
        } else {
            VStack(alignment: .leading, spacing: 28) {
                if belly.count > 1 { Comparison(photos: belly, pregnancy: pregnancy) }
                ForEach(weeks, id: \.0) { w, list in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(w).font(.display(.title2)).ink().accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: list.count == 1 ? [GridItem()] : [GridItem(spacing: 8), GridItem()], spacing: 8) { ForEach(list) { p in
                            Button { big = p } label: { PhotoTile(photo: p, height: list.count == 1 ? 260 : 190) }.buttonStyle(PressStyle())
                        } }
                    }
                }
                VStack(spacing: 14) {
                    Image("tool-carnet").resizable().scaledToFit().frame(height: 110).accessibilityHidden(true)
                    Text("Votre album souvenir").font(.display(.title2)).ink()
                    Text("Photos et souvenirs réunis dans un PDF, prêt à imprimer ou à garder.").font(.subheadline).inkSoft().multilineTextAlignment(.center)
                    if let share { ShareLink(item: share) { Label("Partager ou enregistrer", systemImage: "square.and.arrow.up") }.buttonStyle(MainButtonStyle()) }
                    else { Button { make() } label: { if working { ProgressView().tint(.white) } else { Text("Créer l’album") } }.buttonStyle(MainButtonStyle()).disabled(working).accessibilityIdentifier("makeAlbum") }
                }.padding(24).background(Tint.lilac, in: .rect(cornerRadius: 30, style: .continuous))
            }.sheet(item: $big) { PhotoSheet(photo: $0, pregnancy: pregnancy) }.onChange(of: photos.count) { share = nil }.onChange(of: entries.count) { share = nil }
        }
    }
    private func make() {
        working = true
        Task { @MainActor in
            await Task.yield()
            let p = photos.map { AlbumPDF.Page(day: $0.date.day, caption: $0.caption, note: $0.entry?.note ?? "", image: UIImage(data: $0.data)) } + entries.filter { $0.isMemory && $0.photos.isEmpty }.map { AlbumPDF.Page(day: $0.date.day, caption: "", note: $0.note, image: nil) }
            do { share = try AlbumPDF.make(profile: profile, pages: p.sorted { $0.day < $1.day }); model.say("Album prêt") } catch { model.say("L’album n’a pas pu être créé") }
            working = false
        }
    }
}
private struct PhotoTile: View {
    let photo: Photo, height: CGFloat
    var body: some View { ZStack { Tint.sunken; if let i = UIImage(data: photo.data) { Image(uiImage: i).resizable().scaledToFill() } }.frame(height: height).frame(maxWidth: .infinity).clipShape(.rect(cornerRadius: 20, style: .continuous)).accessibilityLabel(photo.caption.isEmpty ? "Photo du \(photo.date.day.formatted())" : photo.caption) }
}
/// Avant / après, à faire glisser.
private struct Comparison: View {
    @Environment(\.lifeLine) private var life
    let photos: [Photo], pregnancy: Pregnancy
    @State private var cut = 0.5
    @State private var left = 0
    private var a: Photo { photos[min(left, photos.count - 2)] }; private var b: Photo { photos.last! }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("Le ventre qui pousse").font(.display(.title2)).ink(); Spacer(); if photos.count > 2 { Menu { ForEach(0..<photos.count - 1, id: \.self) { i in Button(life.label(photos[i].date.day)) { left = i } } } label: { Label("Avant", systemImage: "chevron.up.chevron.down").font(.subheadline.weight(.semibold)).frame(minHeight: 44) } } }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    pic(b, g.size); pic(a, g.size).mask(alignment: .leading) { Rectangle().frame(width: g.size.width * cut) }
                    Rectangle().fill(.white).frame(width: 3).offset(x: g.size.width * cut - 1.5)
                    Image(systemName: "arrow.left.and.right").font(.footnote.weight(.bold)).foregroundStyle(Color(hex: 0x8E3A5C)).frame(width: 42, height: 42).background(.white, in: .circle).shadow(radius: 6).offset(x: g.size.width * cut - 21)
                }.contentShape(.rect).gesture(DragGesture(minimumDistance: 24).onChanged { cut = min(0.97, max(0.03, $0.location.x / g.size.width)) })
            }.frame(height: 340).clipShape(.rect(cornerRadius: 28, style: .continuous)).overlay(alignment: .bottom) { HStack { label(a); Spacer(); label(b) }.padding(14) }
                .accessibilityElement().accessibilityLabel("Comparaison de deux photos de ventre").accessibilityValue("\(Int(cut * 100)) %").accessibilityAdjustableAction { cut = min(0.97, max(0.03, cut + ($0 == .increment ? 0.1 : -0.1))) }
        }
    }
    private func pic(_ p: Photo, _ s: CGSize) -> some View { Group { if let i = UIImage(data: p.data) { Image(uiImage: i).resizable().scaledToFill() } else { Tint.sunken } }.frame(width: s.width, height: s.height).clipped() }
    private func label(_ p: Photo) -> some View { Text(life.label(p.date.day)).font(.caption.weight(.semibold)).foregroundStyle(Color(hex: 0x3E2338)).padding(.horizontal, 11).padding(.vertical, 6).background(.white.opacity(0.9), in: .capsule) }
}
private struct PhotoSheet: View {
    @Environment(\.lifeLine) private var life
    @Bindable var photo: Photo; let pregnancy: Pregnancy
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model
    @State private var confirm = false
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                if let i = UIImage(data: photo.data) { Image(uiImage: i).resizable().scaledToFit().clipShape(.rect(cornerRadius: 22, style: .continuous)).accessibilityLabel("Photo") }
                TextField("Légende", text: $photo.caption, axis: .vertical).font(.display(.title3)).multilineTextAlignment(.center)
                Spacer(minLength: 0)
            }.padding(20).paper().navigationTitle(life.label(photo.date.day)).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Supprimer", role: .destructive) { confirm = true } }; ToolbarItem(placement: .confirmationAction) { Button("OK") { if context.commit(model) { dismiss() } } } }
                .confirmationDialog("Supprimer cette photo ?", isPresented: $confirm, titleVisibility: .visible) { Button("Supprimer", role: .destructive) { dismiss(); context.delete(photo); context.commit(model) } }
        }
    }
}
