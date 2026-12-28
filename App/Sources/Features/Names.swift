import SwiftData
import SwiftUI
import TiBaBaCore

extension BabyName {
    var subtitle: String { [origin.capitalizedFirst, meaning].filter { !$0.isEmpty }.joined(separator: " · ").nonEmpty ?? "Origine incertaine" }
}

struct NamesView: View {
    enum Scope: String, CaseIterable { case all = "Tous", girls = "Filles", boys = "Garçons", mixed = "Mixtes", hearts = "Mes choix" }
    @Environment(\.modelContext) private var context
    @Environment(AppModel.self) private var model
    @Query(sort: \FavoriteName.addedAt) private var favorites: [FavoriteName]
    @State private var search = ""
    @State private var scope: Scope = .all
    @State private var origin: String?
    @State private var adding = false
    @State private var comparing = false
    @State private var own = ""
    @State private var card: BabyName?

    private var origins: [String] { Array(Set(Library.names.map(\.origin))).sorted { $0.localizedStandardCompare($1) == .orderedAscending } }
    private var results: [BabyName] {
        (search.isEmpty ? Library.names : Library.searchNames(search)).filter { n in
            let match: Bool = switch scope { case .all, .hearts: true; case .girls: n.sex == .f; case .boys: n.sex == .m; case .mixed: n.sex == .x }
            return match && (origin == nil || n.origin == origin)
        }
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(Scope.allCases, id: \.self) { s in Button { withAnimation(.snappy) { scope = s } } label: { Text(s == .hearts && !favorites.isEmpty ? "\(s.rawValue) · \(favorites.count)" : s.rawValue).font(.subheadline.weight(.semibold)).foregroundStyle(scope == s ? .white : Tint.ink).padding(.horizontal, 15).frame(minHeight: 44).background(scope == s ? Tint.roseFill : Tint.surface, in: .capsule) }.buttonStyle(PressStyle()).accessibilityAddTraits(scope == s ? .isSelected : []) } }.padding(.horizontal, 20) }.scrollIndicators(.hidden).padding(.horizontal, -20).padding(.bottom, 14)
                if scope == .hearts { hearts } else {
                    HStack { Text(Format.plural(results.count, "prénom")).font(.subheadline).inkSoft(); Spacer(); Picker("Origine", selection: $origin) { Text("Toutes origines").tag(String?.none); ForEach(origins, id: \.self) { Text($0).tag(String?.some($0)) } }.fixedSize() }
                    if results.isEmpty { EmptyState(art: "tool-cubes", title: "Pas encore dans le catalogue", text: "Vous pouvez l’ajouter à vos choix.", button: search.isEmpty ? nil : ("Ajouter « \(search) »", { own = search; add() })) }
                    LazyVStack(alignment: .leading, spacing: 0) { ForEach(results) { n in row(n) } }
                }
            }.padding(.horizontal, 20).padding(.bottom, 30)
        }.paper().navigationTitle("Prénoms").navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Prénom, sens ou origine")
        .toolbar { ToolbarItem(placement: .primaryAction) { Button { own = ""; adding = true } label: { Image(systemName: "plus") }.accessibilityLabel("Ajouter un prénom") } }
        .alert("Ajouter un prénom", isPresented: $adding) { TextField("Prénom", text: $own); Button("Ajouter", action: add); Button("Annuler", role: .cancel) {} }
        .sheet(item: $card) { NameCard(name: $0, favorite: fav($0.name)) { toggle($0) } }
        .sheet(isPresented: $comparing) { CompareNames(favorites: favorites) }
    }
    private func fav(_ n: String) -> FavoriteName? { favorites.first { $0.name == n } }
    private func color(_ s: BabyName.Sex) -> Color { switch s { case .f: Tint.rose; case .m: Tint.mauve; case .x: Tint.sage } }
    private func row(_ n: BabyName) -> some View {
        HStack(spacing: 0) {
            Button { card = n } label: { HStack { VStack(alignment: .leading, spacing: 3) { Text(n.name).font(.display(.title2)).foregroundStyle(color(n.sex)); Text(n.subtitle).font(.subheadline).inkSoft().multilineTextAlignment(.leading) }; Spacer(minLength: 8) }.frame(minHeight: 64) }.buttonStyle(PressStyle())
            Button { toggle(n.name) } label: { Image(systemName: fav(n.name) == nil ? "heart" : "heart.fill").font(.title3).foregroundStyle(Tint.rose).frame(width: 48, height: 48).contentShape(.rect).contentTransition(.symbolEffect(.replace)) }.buttonStyle(.plain).accessibilityLabel(fav(n.name) == nil ? "Ajouter \(n.name) à mes choix" : "Retirer \(n.name) de mes choix").accessibilityIdentifier("fav-\(n.name)")
        }.overlay(alignment: .bottom) { Rectangle().fill(Tint.line).frame(height: 1) }.sensoryFeedback(.selection, trigger: favorites.count)
    }
    @ViewBuilder private var hearts: some View {
        if favorites.isEmpty { EmptyState(art: "tool-coeurs", title: "Vos coups de cœur", text: "Touchez le cœur d’un prénom pour le retrouver ici.") }
        else {
            VStack(spacing: 14) {
                ForEach(favorites.sorted { ($0.rating, $1.name) > ($1.rating, $0.name) }) { f in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) { Text(f.name).font(.display(.title)).ink(); Text(Library.names.first { $0.name == f.name }.map(\.subtitle) ?? "Ajouté par vous").font(.subheadline).inkSoft() }
                        Spacer(minLength: 6)
                        HStack(spacing: 0) { ForEach(1..<4) { i in Button { withAnimation(.bouncy) { f.rating = i }; context.commit(model) } label: { Image(systemName: i <= f.rating ? "heart.fill" : "heart").foregroundStyle(Tint.rose).frame(width: 34, height: 44) }.buttonStyle(.plain).accessibilityLabel("Note \(i) sur 3").accessibilityAddTraits(i == f.rating ? .isSelected : []) } }
                        Button { withAnimation { context.delete(f) }; context.commit(model) } label: { Image(systemName: "xmark").imageScale(.small).inkSoft().frame(width: 40, height: 44) }.accessibilityLabel("Retirer \(f.name)")
                    }.padding(.leading, 18).padding(.vertical, 14).padding(.trailing, 4).surface()
                }
                if favorites.count > 1 { Button("Comparer mes prénoms") { comparing = true }.buttonStyle(MainButtonStyle()) }
                ShareLink(item: "Nos prénoms préférés :\n" + favorites.map { "• \($0.name) " + String(repeating: "♥︎", count: $0.rating) }.joined(separator: "\n")) { Label("Partager la liste", systemImage: "square.and.arrow.up") }.frame(minHeight: 44)
            }
        }
    }
    private func toggle(_ n: String) { withAnimation(.snappy) { if let f = fav(n) { context.delete(f) } else { context.insert(FavoriteName(name: n)) } }; context.commit(model) }
    private func add() {
        let n = own.trimmingCharacters(in: .whitespacesAndNewlines).capitalizedFirst; guard !n.isEmpty else { return }
        if favorites.contains(where: { Format.searchKey($0.name) == Format.searchKey(n) }) { model.say("\(n) est déjà dans vos choix"); return }
        context.insert(FavoriteName(name: n, custom: !Library.names.contains { $0.name == n })); guard context.commit(model, "\(n) ajouté") else { return }; search = ""; scope = .hearts
    }
}
private struct NameCard: View {
    let name: BabyName, favorite: FavoriteName?, toggle: (String) -> Void
    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            Text(name.name).font(.system(size: 64, weight: .medium, design: .serif)).minimumScaleFactor(0.5).lineLimit(1).ink()
            Text(name.meaning.isEmpty ? "Sens incertain" : name.meaning.capitalizedFirst).font(.display(.title3)).foregroundStyle(Tint.rose).multilineTextAlignment(.center)
            HStack { Tag(text: name.origin.isEmpty ? "Origine incertaine" : name.origin, fill: Tint.sand, color: Tint.clay); Tag(text: name.sex == .f ? "Fille" : name.sex == .m ? "Garçon" : "Mixte", fill: Tint.lilac, color: Tint.mauve); Tag(text: Format.plural(name.name.count, "lettre")) }
            Spacer()
            Button(favorite == nil ? "Ajouter à mes choix" : "Retirer de mes choix") { toggle(name.name) }.buttonStyle(MainButtonStyle())
        }.padding(28).paper().presentationDetents([.medium]).presentationDragIndicator(.visible)
    }
}
private struct CompareNames: View {
    let favorites: [FavoriteName]
    @Environment(\.dismiss) private var dismiss
    @State private var family = ""; @State private var a = 0; @State private var b = 1
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    TextField("Nom de famille, pour l’entendre en entier", text: $family).textInputAutocapitalization(.words).autocorrectionDisabled().padding(16).surface(18)
                    HStack(alignment: .top, spacing: 12) { side($a, Tint.blush, Tint.rose); side($b, Tint.lilac, Tint.mauve) }
                    Text("Dites-le à voix haute, appelez-le doucement, puis fort. Le nom de famille n’est pas enregistré.").font(.footnote).inkSoft().multilineTextAlignment(.center)
                }.padding(20)
            }.paper().navigationTitle("Face à face").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("OK") { dismiss() } } }
        }
    }
    private func side(_ i: Binding<Int>, _ fill: Color, _ color: Color) -> some View {
        let f = favorites[min(i.wrappedValue, favorites.count - 1)], n = Library.names.first { $0.name == f.name }
        return VStack(alignment: .leading, spacing: 14) {
            Picker("Prénom", selection: i) { ForEach(favorites.indices, id: \.self) { Text(favorites[$0].name).tag($0) } }.labelsHidden()
            Text(f.name).font(.display(.largeTitle)).foregroundStyle(color).minimumScaleFactor(0.5).lineLimit(1)
            if !family.isEmpty { Text("\(f.name) \(family)").font(.display(.headline)).ink(); fact("Initiales", "\(f.name.prefix(1)). \(family.prefix(1).uppercased()).") }
            fact("Origine", n?.origin ?? "Votre idée"); fact("Sens", n?.meaning ?? "À vous de l’écrire"); fact("Longueur", Format.plural(f.name.count, "lettre")); fact("Votre note", String(repeating: "♥︎", count: f.rating))
        }.padding(16).frame(maxWidth: .infinity, alignment: .leading).background(fill, in: .rect(cornerRadius: 26, style: .continuous))
    }
    private func fact(_ t: String, _ v: String) -> some View { VStack(alignment: .leading, spacing: 1) { Text(t).font(.caption).inkSoft(); Text(v).font(.subheadline.weight(.medium)).ink() }.accessibilityElement(children: .combine) }
}
