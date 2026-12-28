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
