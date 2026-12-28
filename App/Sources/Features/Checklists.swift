import SwiftData
import SwiftUI
import TiBaBaCore

extension ChecklistKind {
    var art: String { switch self { case .bag: "tool-valise"; case .shopping: "tool-biberon"; case .room: "tool-lune"; case .birthplan: "tool-parchemin"; case .admin: "tool-dossier"; case .questions: "tool-bulle"; case .people: "tool-enveloppe"; case .partner: "tool-coeurs" } }
    var intro: String { switch self {
        case .bag: "À préparer tranquillement vers le 7e ou 8e mois."
        case .shopping: "L’essentiel suffit. Le reste peut attendre, s’emprunter ou s’acheter d’occasion."
        case .room: "Un espace simple, aéré et sûr."
        case .birthplan: "Vos souhaits, à discuter avec l’équipe. L’accouchement peut demander de les adapter."
        case .admin: "Les démarches utiles, dans l’ordre."
        case .questions: "Notez tout, puis cochez pendant la consultation."
        case .people: "Pour ne prévenir que qui vous voulez, quand vous voulez."
        case .partner: "Des gestes concrets, à votre rythme." } }
    var source: String? { switch self { case .admin: "demarches"; case .birthplan: "parentalite"; case .partner: "parent"; default: nil } }
    var fill: Color { switch self { case .bag, .people: Tint.blush; case .shopping, .admin: Tint.sand; case .room, .questions, .partner: Tint.lilac; case .birthplan: Tint.sageSoft } }
}

struct ChecklistView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var context
    let kind: ChecklistKind
    @Query private var items: [CheckItem]
    @State private var new = ""
    @State private var hideDone = false
    @FocusState private var focus: Bool
    /// Affiché en premier : ce qu’on vient d’ajouter reste visible sous le champ.
    private static let mine = "Mes ajouts"

    init(kind: ChecklistKind) { self.kind = kind; let k = kind.rawValue; _items = Query(filter: #Predicate { $0.list == k }, sort: \.order) }
    private var groups: [(String, [CheckItem])] { var order: [String] = [], d: [String: [CheckItem]] = [:]; for i in items where !(hideDone && i.done) { if d[i.group] == nil { order.append(i.group) }; d[i.group, default: []].append(i) }; if let n = order.firstIndex(of: Self.mine) { order.insert(order.remove(at: n), at: 0) }; return order.map { ($0, d[$0]!) } }

    var body: some View {
        let done = items.filter(\.done).count
        List {
            Section {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(items.isEmpty ? "À vous de jouer" : done == items.count ? "Tout est prêt" : "\(done) sur \(items.count)").font(.display(.largeTitle)).ink().contentTransition(.numericText()).accessibilityIdentifier("checkCount")
                        Text(kind.intro).font(.subheadline).inkSoft()
                    }
                    Spacer(minLength: 0); Image(kind.art).resizable().scaledToFit().frame(width: 116).accessibilityHidden(true)
                }.padding(18).background(kind.fill, in: .rect(cornerRadius: 30, style: .continuous))
                    .overlay(alignment: .bottom) { GeometryReader { g in Capsule().fill(Tint.rose).frame(width: items.isEmpty ? 0 : (g.size.width - 56) * CGFloat(done) / CGFloat(items.count), height: 4).padding(.horizontal, 28).frame(maxHeight: .infinity, alignment: .bottom) } }
            }.listRowBackground(Color.clear).listRowInsets(.init()).listRowSeparator(.hidden)
            Section {
                HStack { TextField("Ajouter à la liste", text: $new).focused($focus).submitLabel(.done).onSubmit(add).accessibilityIdentifier("newItem"); Button(action: add) { Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(new.isEmpty ? Tint.inkSoft : Tint.rose).frame(width: 44, height: 44) }.buttonStyle(.plain).disabled(new.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityLabel("Ajouter").accessibilityIdentifier("addItem") }
            }.listRowBackground(Tint.surface)
            ForEach(groups, id: \.0) { g, list in
                Section {
                    ForEach(list) { i in
                        Button { withAnimation(.snappy) { i.done.toggle() }; context.commit(model) } label: {
                            HStack(spacing: 14) { Image(systemName: i.done ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(i.done ? Tint.sage : Tint.inkSoft).contentTransition(.symbolEffect(.replace)); Text(i.title).ink().strikethrough(i.done, color: Tint.inkSoft).opacity(i.done ? 0.65 : 1).multilineTextAlignment(.leading); Spacer(minLength: 0) }.frame(minHeight: 44).contentShape(.rect)
                        }.buttonStyle(.plain).accessibilityAddTraits(i.done ? .isSelected : []).swipeActions { Button("Supprimer", role: .destructive) { context.delete(i); context.commit(model) } }
                    }
                } header: { Text(g).font(.display(.headline)).ink().textCase(nil) }
            }.listRowBackground(Tint.surface)
            if let s = kind.source { Section { SourceLink(id: s) }.listRowBackground(Color.clear) }
        }
        .scrollContentBackground(.hidden).paper().navigationTitle(kind.title).navigationBarTitleDisplayMode(.inline).sensoryFeedback(.success, trigger: done)
        .toolbar { ToolbarItem(placement: .primaryAction) { Menu { Toggle("Masquer ce qui est fait", isOn: $hideDone.animation()); ShareLink("Partager la liste", item: text) } label: { Image(systemName: "ellipsis.circle") }.accessibilityLabel("Options") } }
    }
    private var text: String { kind.title + "\n\n" + groups.map { $0.0 + "\n" + $0.1.map { ($0.done ? "☑ " : "☐ ") + $0.title }.joined(separator: "\n") }.joined(separator: "\n\n") }
    private func add() {
        let t = new.trimmingCharacters(in: .whitespacesAndNewlines); guard !t.isEmpty else { return }
        withAnimation(.snappy) { context.insert(CheckItem(list: kind.rawValue, group: Self.mine, title: t, order: (items.map(\.order).max() ?? 0) + 1, custom: true)) }
        context.commit(model); new = ""; focus = true
    }
}
