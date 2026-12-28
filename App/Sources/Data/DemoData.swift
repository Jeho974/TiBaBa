import SwiftData
import TiBaBaCore
import UIKit

/// Données entièrement fictives, pour les tests et les captures d’écran.
enum DemoData {
    @MainActor static func fill(_ c: ModelContext, today: Day, week: Int) throws {
        try Database.eraseAll(c); try Database.seedChecklists(c)
        let p = Profile(); p.parentName = "Camille"; p.partnerName = "Alex"; p.babyName = ""
        let preg = Pregnancy(dating: .lastPeriod(today - (week * 7 + 3), cycle: 28)); p.pregnancy = preg; p.maternityPhone = "0262000000"; c.insert(p)
        func at(_ d: Int, _ h: Int, _ m: Int = 0) -> Date { (today + d).date(hour: h, minute: m) }
        let next = Appointment(title: "Échographie du 2e trimestre", date: at(8, 9, 30), category: .ultrasound, place: "Cabinet des Lilas", notes: "Venir avec la carte Vitale."); next.stepID = "echo2"; c.insert(next)
        c.insert(Appointment(title: "Consultation prénatale", date: at(17, 14, 15), category: .consultation, place: "Maternité"))
        c.insert(Appointment(title: "Séance de préparation", date: at(1, 18), category: .preparation, place: "Maison des sages-femmes"))
        let old = Appointment(title: "Prise de sang", date: at(-9, 8), category: .lab, place: "Laboratoire"); old.done = true; c.insert(old)
        let notes = ["Première vraie balade depuis longtemps. Le soleil faisait du bien.", "Petit coup senti ce soir, juste sous la main.", "Fatiguée, mais apaisée.", "On a commencé la liste des prénoms.", "Nuit agitée, sieste réparatrice.", "Grand calme aujourd’hui."]
        for i in 0..<18 {
            let e = JournalEntry(date: at(-i * 5, 20)); let k = Double(17 - i)
            e.weightKg = 60.2 + k * 0.34 + sin(k) * 0.25; e.sleepHours = 7 + sin(k * 1.7) * 1.1; e.mood = [4, 5, 3, 4, 4, 2, 5][i % 7]; e.energy = [3, 4, 3, 2, 4][i % 5]
            e.fatigue = [2, 1, 3, 2][i % 4]; e.nausea = i > 11 ? 3 : 0; e.pain = [0, 1, 0, 2][i % 4]; e.systolic = 112 + Int(sin(k) * 6); e.diastolic = 70 + Int(cos(k) * 5)
            e.symptoms = i % 3 == 0 ? ["Mal de dos", "Jambes lourdes"] : i % 3 == 1 ? ["Brûlures d’estomac"] : []; e.note = notes[i % notes.count]; e.isMemory = i % 6 == 1
            c.insert(e)
            if i % 4 == 0 { let ph = Photo(kind: "belly", date: e.date, data: art(i), caption: "Mon ventre"); ph.entry = e; c.insert(ph) }
        }
        for i in 0..<5 { let s = at(-1 - i * 2, 21); c.insert(KickSession(start: s, end: s.addingTimeInterval(Double(1500 + i * 240)), times: (0..<10).map { s.addingTimeInterval(Double($0) * 130 + 20) })) }
        for i in 0..<5 { let s = at(0, 8, 40).addingTimeInterval(Double(i) * 1140); c.insert(Contraction(start: s, end: s.addingTimeInterval(Double(34 + i * 3)))) }
        for n in ["Alma", "Noé", "Romy"] { let f = FavoriteName(name: n); f.rating = n == "Alma" ? 3 : 2; c.insert(f) }
        for (i, x) in try c.fetch(FetchDescriptor<CheckItem>(sortBy: [.init(\.list), .init(\.order)])).enumerated() where i % 3 == 0 { x.done = true }
        if week >= 21 { let s = ScanMeasure(date: at(-6, 9)); s.grams = 405; s.headMm = 192; s.abdomenMm = 160; s.femurMm = 36; c.insert(s) }
        c.insert(SavedItem(kind: "food", key: "Boucané")); c.insert(SavedItem(kind: "article", key: "travail"))
        try c.save()
    }
    /// Suite fictive : la naissance de « Alix » il y a `days` jours, avec des soins notés.
    @MainActor static func fillBorn(_ c: ModelContext, today: Day, days: Int, twins: Bool = false) throws {
        try fill(c, today: today, week: 40 + days / 7)
        guard let p = try c.fetch(FetchDescriptor<Profile>()).first else { return }
        for a in try c.fetch(FetchDescriptor<Appointment>()) where a.date.day >= today - days { c.delete(a) }; try c.save()
        var list = [Birth.Newborn(name: "Alix", sex: "f", grams: 3280, millimeters: 500, headMm: 345, minutes: 372, info: "Un matin très calme.", photo: portrait())]; if twins { list.append(.init(name: "Noa", sex: "m", grams: 3010, millimeters: 490, headMm: 340)) }
        let kids = try Birth.declare(list, on: today - days, mode: .vaginal, profile: p, today: today, context: c), uid = "demo-0"
        // Identifiants fixes : un essai relance l’app et doit retrouver le même enfant.
        for (i, k) in kids.enumerated() { k.uid = "demo-\(i)" }; try Birth.journey(c).activeChild = uid
        func at(_ d: Int, _ h: Int, _ m: Int = 0) -> Date { (today - d).date(hour: h, minute: m) }
        for d in 0..<min(12, max(1, days)) {
            for (i, h) in [1, 4, 7, 9, 12, 15, 17, 19, 22].enumerated() where d > 0 || h < 9 {
                let s = at(d, h, (d * 7 + i * 11) % 50)
                if i % 4 == 3 { c.insert(FeedEntry(child: uid, sample: .init(kind: .bottle, start: s, end: s, ml: 60 + (d + i) % 4 * 10), milk: "Lait maternel")) }
                else { let l = Double(300 + (d * 37 + i * 53) % 420), r = i % 2 == 0 ? 0 : Double(200 + (d * 29 + i * 31) % 300); c.insert(FeedEntry(child: uid, sample: .init(kind: .breast, start: s, end: s.addingTimeInterval(l + r), left: i % 3 == 0 ? l : r, right: i % 3 == 0 ? r : l))) }
                if i % 3 != 2 { c.insert(DiaperEntry(child: uid, sample: .init(date: s.addingTimeInterval(1500), kind: [.wet, .mixed, .wet, .dirty][(d + i) % 4]))) }
            }
            for (h, m, len, k) in [(2, 0, 100, SleepKind.night), (5, 10, 95, .night), (10, 20, 75, .nap), (13, 15, 90, .nap), (20, 15, 100, .night), (23, 0, 95, .night)] where d > 0 || h < 9 { let s = at(d, h, m); c.insert(SleepEntry(child: uid, sample: .init(start: s, end: s.addingTimeInterval(Double(len + d % 3 * 9) * 60), kind: k, wakes: h == 2 ? 1 : 0))) }
        }
        for (d, g, l, h) in [(days - 3, 3110, nil, nil), (days - 9, 3290, nil, nil), (days - 16, 3560, 520, 355), (2, 3900, 535, 365)] as [(Int, Int, Int?, Int?)] where d >= 0 && d < days { let e = GrowthEntry(child: uid, date: at(d, 10)); e.grams = g; e.millimeters = l; e.headMm = h; c.insert(e) }
        c.insert(VaccineDose(child: uid, key: "exam:j8", date: at(max(0, days - 3), 10)))
        for d in stride(from: 0, to: min(days, 20), by: 2) { let r = RecoveryEntry(date: at(d, 8)); r.mood = [4, 3, 4, 2, 3][d / 2 % 5]; r.fatigue = [3, 4, 3, 5, 4][d / 2 % 5]; r.pain = min(4, d / 4); r.sleepHours = 5 + Double((d * 3) % 4) * 0.5; r.flow = d < 8 ? .light : .medium; r.discomforts = d % 4 == 0 ? ["Seins tendus"] : []; if d == 2 { r.note = "Première promenade tous les trois." }; if d > 0 { c.insert(r) } }
        c.insert(Appointment(title: "Consultation postnatale", date: (today + 12).date(hour: 10, minute: 30), category: .consultation, place: "Maison des sages-femmes")); c.insert(SavedItem(kind: "story", key: "art:dodosur"))
        try c.save()
    }
    /// Portrait dessiné à partir du modèle de l’app, sans photographie.
    private static func portrait() -> Data? {
        guard let i = UIImage(named: "bebe-40") else { return nil }
        return UIGraphicsImageRenderer(size: CGSize(width: 500, height: 500)).jpegData(withCompressionQuality: 0.85) { ctx in UIColor(hex: 0xF6DCDA).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 500, height: 500)); i.draw(in: CGRect(x: 0, y: 0, width: 500, height: 500)) }
    }
    /// Silhouette dessinée : aucune photographie réelle n’est utilisée.
    private static func art(_ i: Int) -> Data {
        let s = CGSize(width: 600, height: 800)
        return UIGraphicsImageRenderer(size: s).jpegData(withCompressionQuality: 0.8) { ctx in
            let g = CGGradient(colorsSpace: nil, colors: [UIColor(hex: 0xF9DDD6).cgColor, UIColor(hex: 0xCFA9CF).cgColor] as CFArray, locations: nil)!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: s.height), options: [])
            let b = CGFloat(150 - i * 5), path = UIBezierPath()
            path.move(to: CGPoint(x: 230, y: 0)); path.addCurve(to: CGPoint(x: 330, y: 300), controlPoint1: CGPoint(x: 280, y: 70), controlPoint2: CGPoint(x: 330, y: 200))
            path.addCurve(to: CGPoint(x: 330 + b, y: 510), controlPoint1: CGPoint(x: 330, y: 370), controlPoint2: CGPoint(x: 330 + b, y: 420)); path.addCurve(to: CGPoint(x: 330, y: 740), controlPoint1: CGPoint(x: 330 + b, y: 610), controlPoint2: CGPoint(x: 330, y: 650)); path.addLine(to: CGPoint(x: 330, y: 800)); path.addLine(to: CGPoint(x: 120, y: 800))
            path.addCurve(to: CGPoint(x: 170, y: 0), controlPoint1: CGPoint(x: 80, y: 560), controlPoint2: CGPoint(x: 240, y: 300)); path.close()
            UIColor(hex: 0x8A4A63).withAlphaComponent(0.85).setFill(); path.fill()
        }
    }
}
