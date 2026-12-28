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

enum TiBaBaMigrations: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self] }
    static var stages: [MigrationStage] { [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)] }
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
