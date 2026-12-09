import Foundation
import SwiftData
import SwiftUI

/// Soort document; bepaalt icoon, standaardfilter en extra acties (bv. visitekaartje → contact).
enum DocKind: String, Codable, CaseIterable, Identifiable {
    case document, receipt, idCard, businessCard, whiteboard, form, book

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .document: "Document"
        case .receipt: "Receipt"
        case .idCard: "ID card"
        case .businessCard: "Business card"
        case .whiteboard: "Whiteboard"
        case .form: "Form"
        case .book: "Book"
        }
    }

    var titleString: String {
        switch self {
        case .document: String(localized: "Document")
        case .receipt: String(localized: "Receipt")
        case .idCard: String(localized: "ID card")
        case .businessCard: String(localized: "Business card")
        case .whiteboard: String(localized: "Whiteboard")
        case .form: String(localized: "Form")
        case .book: String(localized: "Book")
        }
    }

    var symbol: String {
        switch self {
        case .document: "doc.text"
        case .receipt: "receipt"
        case .idCard: "person.text.rectangle"
        case .businessCard: "person.crop.rectangle"
        case .whiteboard: "rectangle.and.pencil.and.ellipsis"
        case .form: "list.bullet.clipboard"
        case .book: "book"
        }
    }

    var defaultFilter: ScanFilter {
        switch self {
        case .whiteboard: .whiteboard
        case .idCard, .businessCard: .photo
        case .receipt: .grayscale
        default: .enhanced
        }
    }
}

@Model
final class DocFolder {
    var id: UUID = UUID()
    var name: String = ""
    var colorHex: String = "2747E8"
    var symbol: String = "folder"
    var createdAt: Date = Date.now
    @Relationship(deleteRule: .nullify, inverse: \ScanDocument.folder)
    var documents: [ScanDocument]? = []

    init(name: String, colorHex: String = "2747E8", symbol: String = "folder") {
        self.id = UUID()
        self.name = name
        self.colorHex = colorHex
        self.symbol = symbol
        self.createdAt = .now
    }

    var color: Color { Color(hex: colorHex) ?? Theme.accent }
    var documentCount: Int { documents?.count ?? 0 }
}

@Model
final class ScanDocument {
    var id: UUID = UUID()
    var title: String = ""
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    var kindRaw: String = DocKind.document.rawValue
    @Attribute(.externalStorage) var pdfData: Data? = nil
    @Attribute(.externalStorage) var thumbnailData: Data? = nil
    var ocrText: String = ""
    /// Tags als komma-gescheiden tekst (eenvoudig voor CloudKit en zoeken).
    var tagsRaw: String = ""
    var isFavorite: Bool = false
    var pageCount: Int = 0
    var reminderDate: Date? = nil
    var reminderNote: String = ""
    var isPasswordProtected: Bool = false
    var folder: DocFolder? = nil

    init(title: String, kind: DocKind = .document, pdfData: Data?, thumbnailData: Data?, ocrText: String, pageCount: Int) {
        self.id = UUID()
        self.title = title
        self.kindRaw = kind.rawValue
        self.pdfData = pdfData
        self.thumbnailData = thumbnailData
        self.ocrText = ocrText
        self.pageCount = pageCount
        self.createdAt = .now
        self.updatedAt = .now
    }

    var kind: DocKind {
        get { DocKind(rawValue: kindRaw) ?? .document }
        set { kindRaw = newValue.rawValue }
    }

    var tags: [String] {
        get {
            tagsRaw.split(separator: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }
        set {
            var seen = Set<String>()
            tagsRaw = newValue
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }
                .joined(separator: ",")
        }
    }

    var fileSize: Int { pdfData?.count ?? 0 }

    var thumbnail: UIImage? {
        guard let thumbnailData else { return nil }
        return UIImage(data: thumbnailData)
    }

    func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return true }
        return title.localizedCaseInsensitiveContains(q)
            || ocrText.localizedCaseInsensitiveContains(q)
            || tagsRaw.localizedCaseInsensitiveContains(q)
            || (folder?.name.localizedCaseInsensitiveContains(q) ?? false)
    }

    /// Vervangt de PDF en werkt afgeleide velden bij.
    func replacePDF(_ data: Data, ocrText newText: String? = nil) {
        pdfData = data
        if let newText { ocrText = newText }
        if let info = PDFTools.info(for: data) {
            pageCount = info.pageCount
            if let thumb = info.thumbnail { thumbnailData = thumb }
        }
        updatedAt = .now
    }
}

enum WorkflowAction: String, Codable, CaseIterable, Identifiable {
    case email, moveToFolder, share, saveToFiles

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .email: "Send by email"
        case .moveToFolder: "Move to folder"
        case .share: "Share"
        case .saveToFiles: "Save to Files"
        }
    }

    var symbol: String {
        switch self {
        case .email: "envelope"
        case .moveToFolder: "folder"
        case .share: "square.and.arrow.up"
        case .saveToFiles: "externaldrive"
        }
    }
}

@Model
final class Workflow {
    var id: UUID = UUID()
    var name: String = ""
    var actionRaw: String = WorkflowAction.share.rawValue
    var recipient: String = ""
    var folderID: UUID? = nil
    var formatRaw: String = ExportFormat.pdf.rawValue
    var createdAt: Date = Date.now

    init(name: String, action: WorkflowAction) {
        self.id = UUID()
        self.name = name
        self.actionRaw = action.rawValue
        self.createdAt = .now
    }

    var action: WorkflowAction {
        get { WorkflowAction(rawValue: actionRaw) ?? .share }
        set { actionRaw = newValue.rawValue }
    }

    var format: ExportFormat {
        get { ExportFormat(rawValue: formatRaw) ?? .pdf }
        set { formatRaw = newValue.rawValue }
    }
}

enum Persistence {
    static let cloudContainer = "iCloud.app.lrvdlinden.docr"

    static func makeContainer() -> ModelContainer {
        let schema = Schema([ScanDocument.self, DocFolder.self, Workflow.self])
        let cloud = ModelConfiguration("Docr", schema: schema, cloudKitDatabase: .private(cloudContainer))
        if let container = try? ModelContainer(for: schema, configurations: [cloud]) {
            return container
        }
        // Valt terug op lokale opslag (bv. zonder iCloud-capability in een testbuild).
        let local = ModelConfiguration("Docr", schema: schema, cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema, configurations: [local])
        } catch {
            fatalError("Kan de database niet openen: \(error)")
        }
    }
}
