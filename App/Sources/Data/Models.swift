import Foundation
import SwiftData
import TiBaBaCore

/// Schéma initial. Toute évolution ajoute un `SchemaV2` et une étape dans `TiBaBaMigrations`.
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Profile.self, Appointment.self, Attachment.self, JournalEntry.self, Photo.self, KickSession.self, Contraction.self, CheckItem.self, FavoriteName.self] }

    @Model final class Profile {
        var parentName = ""
        var partnerName = ""
        var babyName = ""
        /// "", "f" ou "m".
        var babySex = ""
        var pregnancyData = Data()
        var previousDatings: [Data] = []
        var childrenAlready = 0
        var inReunion = true
        var maternityPhone = ""
        var createdAt = Date.now
        init() {}
    }
    @Model final class Appointment {
        var title = ""
        var date = Date.now
        var category = CareCategory.consultation.rawValue
        var place = ""
        var notes = ""
        var done = false
        var stepID: String?
        /// Minutes avant le rendez-vous ; `nil` sans rappel.
        var reminder: Int?
        var eventID: String?
        var uid = UUID().uuidString
        @Relationship(deleteRule: .cascade, inverse: \Attachment.appointment) var attachments: [Attachment] = []
        init(title: String, date: Date, category: CareCategory, place: String = "", notes: String = "", stepID: String? = nil, reminder: Int? = 1440) {
            self.title = title; self.date = date; self.category = category.rawValue; self.place = place; self.notes = notes; self.stepID = stepID; self.reminder = reminder
        }
        var kind: CareCategory { CareCategory(rawValue: category) ?? .personal }
    }
    @Model final class Attachment {
        var name = ""
        @Attribute(.externalStorage) var data = Data()
        var isImage = false
        var appointment: Appointment?
        init(name: String, data: Data, isImage: Bool) { self.name = name; self.data = data; self.isImage = isImage }
    }
    @Model final class JournalEntry {
        var date = Date.now
        var weightKg: Double?
        var systolic: Int?
        var diastolic: Int?
        var sleepHours: Double?
        var mood: Int?
        var energy: Int?
        var fatigue: Int?
        var nausea: Int?
        var pain: Int?
        var symptoms: [String] = []
        var note = ""
        var isMemory = false
        @Relationship(deleteRule: .cascade, inverse: \Photo.entry) var photos: [Photo] = []
        init(date: Date) { self.date = date }
    }
    @Model final class Photo {
        /// "belly", "scan" ou "memory".
        var kind = "belly"
        var date = Date.now
        var caption = ""
        @Attribute(.externalStorage) var data = Data()
        var entry: JournalEntry?
        init(kind: String, date: Date, data: Data, caption: String = "") { self.kind = kind; self.date = date; self.data = data; self.caption = caption }
    }
    @Model final class KickSession {
        var start = Date.now
        var end = Date.now
        var times: [Date] = []
        init(start: Date, end: Date, times: [Date]) { self.start = start; self.end = end; self.times = times }
    }
    @Model final class Contraction {
        var start = Date.now
        var end = Date.now
        init(start: Date, end: Date) { self.start = start; self.end = end }
        var sample: ContractionSample { .init(start: start, end: end) }
    }
    @Model final class CheckItem {
        var list = ""
        var group = ""
        var title = ""
        var done = false
        var order = 0
        var custom = false
        init(list: String, group: String, title: String, order: Int, custom: Bool = false) { self.list = list; self.group = group; self.title = title; self.order = order; self.custom = custom }
    }
    @Model final class FavoriteName {
        var name = ""
        /// 1 à 3 cœurs.
        var rating = 1
        var custom = false
        var addedAt = Date.now
        init(name: String, custom: Bool = false) { self.name = name; self.custom = custom }
    }
}

/// Version 1.0.2 : ajoute les mesures d’échographie et les favoris. Les modèles de la version 1 ne changent pas.
enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { SchemaV1.models + [ScanMeasure.self, SavedItem.self] }

    /// Mesures recopiées depuis un compte rendu d’échographie. Jamais mélangées aux moyennes.
    @Model final class ScanMeasure {
        var date = Date.now
        var grams: Int?
        var headMm: Int?
        var abdomenMm: Int?
        var femurMm: Int?
        var note = ""
        init(date: Date) { self.date = date }
    }
    /// Aliment ou article gardé en favori.
    @Model final class SavedItem {
        /// "food" ou "article".
        var kind = ""
        var key = ""
        var addedAt = Date.now
        init(kind: String, key: String) { self.kind = kind; self.key = key }
    }
}

/// Version 2.0.0 : ajoute l’après-naissance. Aucun modèle précédent ne change.
/// Les soins portent l’identifiant de l’enfant plutôt qu’une relation : supprimer un enfant ne déclenche ainsi aucune suppression en cascade (voir ARCHITECTURE.md).
enum SchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)
    static var models: [any PersistentModel.Type] { SchemaV2.models + [Journey.self, Child.self, PregnancyArchive.self, FeedEntry.self, DiaperEntry.self, SleepEntry.self, GrowthEntry.self, VaccineDose.self, RecoveryEntry.self, ViewedStory.self] }

    /// Étape de vie et enfant affiché. Au plus un enregistrement.
    @Model final class Journey {
        var phase = Phase.pregnancy.rawValue
        var activeChild = ""
        var birthMode = ""
        init() {}
    }
    @Model final class Child {
        var uid = UUID().uuidString
        var name = ""
        /// "", "f" ou "m".
        var sex = ""
        /// Jour civil de naissance (voir `Day`), indépendant du fuseau.
        var birthOrdinal = 0
        /// Heure de naissance, en minutes depuis minuit.
        var birthMinutes: Int?
        /// Terme prévu, pour l’âge corrigé.
        var dueOrdinal: Int?
        var grams: Int?
        var millimeters: Int?
        var headMm: Int?
        var info = ""
        var archive = ""
        var order = 0
        @Attribute(.externalStorage) var photo: Data?
        init(name: String, birth: Day) { self.name = name; birthOrdinal = birth.ordinal }
    }
    /// Datation et listes d’une grossesse terminée. Journal, photos et rendez-vous restent dans leurs tables.
    @Model final class PregnancyArchive {
        var uid = UUID().uuidString
        var pregnancyData = Data()
        var endedOrdinal = 0
        var babyName = ""
        var checks = Data()
        init(pregnancy: Pregnancy, endedOn: Day, babyName: String) { pregnancyData = (try? JSONEncoder().encode(pregnancy)) ?? Data(); endedOrdinal = endedOn.ordinal; self.babyName = babyName }
    }
    @Model final class FeedEntry {
        var child = ""
        var kind = FeedKind.breast.rawValue
        var start = Date.now
        var end = Date.now
        var left = 0.0
        var right = 0.0
        var ml: Int?
        /// Type de lait, écrit par le parent.
        var milk = ""
        var note = ""
        init(child: String, sample: FeedSample, milk: String = "", note: String = "") { self.child = child; self.milk = milk; self.note = note; kind = sample.kind.rawValue; start = sample.start; end = sample.end; left = sample.left; right = sample.right; ml = sample.ml }
    }
    @Model final class DiaperEntry {
        var child = ""
        var date = Date.now
        var kind = DiaperKind.wet.rawValue
        var note = ""
        init(child: String, sample: DiaperSample, note: String = "") { self.child = child; self.note = note; date = sample.date; kind = sample.kind.rawValue }
    }
    @Model final class SleepEntry {
        var child = ""
        var start = Date.now
        var end = Date.now
        var kind = SleepKind.nap.rawValue
        var wakes = 0
        var note = ""
        init(child: String, sample: SleepSample, note: String = "") { self.child = child; self.note = note; start = sample.start; end = sample.end; kind = sample.kind.rawValue; wakes = sample.wakes }
    }
    @Model final class GrowthEntry {
        var child = ""
        var date = Date.now
        var grams: Int?
        var millimeters: Int?
        var headMm: Int?
        var note = ""
        init(child: String, date: Date) { self.child = child; self.date = date }
    }
    /// Dose de vaccin ou examen noté comme fait.
    @Model final class VaccineDose {
        var child = ""
        var key = ""
        var date = Date.now
        var note = ""
        init(child: String, key: String, date: Date, note: String = "") { self.child = child; self.key = key; self.date = date; self.note = note }
    }
    @Model final class RecoveryEntry {
        var date = Date.now
        var mood: Int?
        var fatigue: Int?
        var pain: Int?
        var sleepHours: Double?
        var bleeding: String?
        var discomforts: [String] = []
        var note = ""
        init(date: Date) { self.date = date }
    }
    @Model final class ViewedStory {
        var key = ""
        var date = Date.now
        init(key: String, date: Date) { self.key = key; self.date = date }
    }
}

enum TiBaBaMigrations: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self, SchemaV3.self] }
    static var stages: [MigrationStage] { [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self), .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self)] }
}

typealias Profile = SchemaV1.Profile
typealias Appointment = SchemaV1.Appointment
typealias Attachment = SchemaV1.Attachment
typealias JournalEntry = SchemaV1.JournalEntry
typealias Photo = SchemaV1.Photo
typealias KickSession = SchemaV1.KickSession
typealias Contraction = SchemaV1.Contraction
typealias CheckItem = SchemaV1.CheckItem
typealias FavoriteName = SchemaV1.FavoriteName
typealias ScanMeasure = SchemaV2.ScanMeasure
typealias SavedItem = SchemaV2.SavedItem
typealias Journey = SchemaV3.Journey
typealias Child = SchemaV3.Child
typealias PregnancyArchive = SchemaV3.PregnancyArchive
typealias FeedEntry = SchemaV3.FeedEntry
typealias DiaperEntry = SchemaV3.DiaperEntry
typealias SleepEntry = SchemaV3.SleepEntry
typealias GrowthEntry = SchemaV3.GrowthEntry
typealias VaccineDose = SchemaV3.VaccineDose
typealias RecoveryEntry = SchemaV3.RecoveryEntry
typealias ViewedStory = SchemaV3.ViewedStory

extension Journey { var stage: Phase { get { Phase(rawValue: phase) ?? .pregnancy } set { phase = newValue.rawValue } } }
extension Child {
    var birth: Day { get { Day(ordinal: birthOrdinal) } set { birthOrdinal = newValue.ordinal } }
    var due: Day? { get { dueOrdinal.map(Day.init(ordinal:)) } set { dueOrdinal = newValue?.ordinal } }
    var title: String { name.isEmpty ? (order == 0 ? "Bébé" : "Bébé \(order + 1)") : name }
    func age(on day: Day) -> InfantAge? { InfantAge(birth: birth, on: day) }
    func corrected(on day: Day) -> InfantAge? { due.flatMap { InfantAge.corrected(birth: birth, due: $0, on: day) } }
    var birthTime: String? { birthMinutes.map { String(format: "%02d h %02d", $0 / 60, $0 % 60) } }
}
extension PregnancyArchive {
    var pregnancy: Pregnancy? { try? JSONDecoder().decode(Pregnancy.self, from: pregnancyData) }
    var ended: Day { Day(ordinal: endedOrdinal) }
    var list: [Backup.Check] { get { (try? JSONDecoder().decode([Backup.Check].self, from: checks)) ?? [] } set { checks = (try? JSONEncoder().encode(newValue)) ?? Data() } }
}
extension FeedEntry {
    var type: FeedKind { FeedKind(rawValue: kind) ?? .breast }
    var sample: FeedSample { get { .init(kind: type, start: start, end: end, left: left, right: right, ml: ml) } set { kind = newValue.kind.rawValue; start = newValue.start; end = newValue.end; left = newValue.left; right = newValue.right; ml = newValue.ml } }
    /// Côté utilisé en dernier, pour proposer l’autre.
    var lastSide: BreastSide? { type == .breast ? (right > 0 && left == 0 ? .right : left > 0 && right == 0 ? .left : nil) : nil }
}
extension DiaperEntry { var type: DiaperKind { DiaperKind(rawValue: kind) ?? .wet }; var sample: DiaperSample { .init(date: date, kind: type) } }
extension SleepEntry {
    var type: SleepKind { SleepKind(rawValue: kind) ?? .nap }
    var sample: SleepSample { get { .init(start: start, end: end, kind: type, wakes: wakes) } set { start = newValue.start; end = newValue.end; kind = newValue.kind.rawValue; wakes = newValue.wakes } }
}
extension RecoveryEntry { var flow: Bleeding? { get { bleeding.flatMap(Bleeding.init) } set { bleeding = newValue?.rawValue } } }

extension Profile {
    var pregnancy: Pregnancy? {
        get { try? JSONDecoder().decode(Pregnancy.self, from: pregnancyData) }
        set { pregnancyData = newValue.flatMap { try? JSONEncoder().encode($0) } ?? Data() }
    }
    /// Change la datation en gardant la trace de la précédente.
    func redate(to new: Pregnancy) {
        if let old = pregnancy, old != new { previousDatings.append(pregnancyData) }
        pregnancy = new
    }
    var history: [Pregnancy] { previousDatings.compactMap { try? JSONDecoder().decode(Pregnancy.self, from: $0) } }
    var babyLabel: String { babyName.isEmpty ? "votre bébé" : babyName }
    var babyTitle: String { babyName.isEmpty ? "Votre bébé" : babyName }
}
