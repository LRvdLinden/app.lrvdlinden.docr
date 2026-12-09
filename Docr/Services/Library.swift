import Foundation
import PDFKit
import SwiftData
import UIKit
import UniformTypeIdentifiers

/// Documenten maken en importeren.
@MainActor
enum Library {
    struct ScannedPage {
        var image: UIImage
        var ocr: OCRService.Result
    }

    /// Herkent tekst op alle pagina's en bouwt een doorzoekbare PDF.
    static func buildPDF(from images: [UIImage], level: CompressionLevel, title: String? = nil,
                         progress: ((Double) -> Void)? = nil) async -> (data: Data, text: String) {
        var pages: [PDFBuilder.Page] = []
        var texts: [String] = []
        for (i, image) in images.enumerated() {
            let ocr = await OCRService.recognize(image)
            let size = PDFBuilder.pageSize(for: image)
            pages.append(PDFBuilder.Page(image: image, lines: PDFBuilder.lines(from: ocr, pageSize: size), size: size))
            texts.append(ocr.text)
            progress?(Double(i + 1) / Double(max(images.count, 1)))
        }
        let data = PDFBuilder.makePDF(pages: pages, level: level, title: title)
        return (data, texts.joined(separator: "\n\n"))
    }

    @discardableResult
    static func insertDocument(title: String, kind: DocKind, pdf: Data, text: String,
                               folder: DocFolder?, tags: [String] = [], in context: ModelContext) -> ScanDocument {
        let info = PDFTools.info(for: pdf)
        let doc = ScanDocument(title: title, kind: kind, pdfData: pdf, thumbnailData: info?.thumbnail,
                               ocrText: text, pageCount: info?.pageCount ?? 0)
        doc.folder = folder
        doc.tags = tags
        doc.isPasswordProtected = PDFTools.isLocked(pdf)
        context.insert(doc)
        try? context.save()
        return doc
    }

    /// Importeert PDF's en afbeeldingen (bestanden-app, "Open in", share-extensie).
    /// Afbeeldingen uit één batch worden samen één document.
    @discardableResult
    static func importFiles(_ urls: [URL], into context: ModelContext, folder: DocFolder? = nil) async -> [ScanDocument] {
        let level = CompressionLevel(rawValue: UserDefaults.standard.string(forKey: StorageKey.compression) ?? "") ?? .medium
        let naming = NamingMode(rawValue: UserDefaults.standard.string(forKey: StorageKey.naming) ?? "") ?? .firstLine
        var created: [ScanDocument] = []
        var images: [UIImage] = []

        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { continue }
            let type = UTType(filenameExtension: url.pathExtension.lowercased())
            if type?.conforms(to: .pdf) == true || PDFDocument(data: data) != nil && type?.conforms(to: .image) != true {
                let title = url.deletingPathExtension().lastPathComponent
                var text = PDFTools.info(for: data)?.text ?? ""
                var pdf = data
                // PDF zonder tekst (bv. van een gewone scanner): tekst herkennen.
                if !PDFTools.isLocked(data) && text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   let withText = await PDFTools.addTextLayer(data, level: level) {
                    pdf = withText.data
                    text = withText.text
                }
                created.append(insertDocument(title: title, kind: .document, pdf: pdf, text: text, folder: folder, in: context))
            } else if let image = UIImage(data: data) {
                images.append(image.normalized())
            }
        }

        if !images.isEmpty {
            let processed = images.map { ImageProcessor.apply(.enhanced, to: $0) }
            let result = await buildPDF(from: processed, level: level)
            let title = naming.suggestedName(ocrText: result.text, kind: .document)
            created.append(insertDocument(title: title, kind: .document, pdf: result.data, text: result.text, folder: folder, in: context))
        }
        return created
    }

    /// Haalt bestanden op die de share-extensie in de App Group heeft gezet.
    static func importInbox(into context: ModelContext) async {
        let fm = FileManager.default
        guard let batches = try? fm.contentsOfDirectory(at: AppGroup.inboxURL, includingPropertiesForKeys: nil) else { return }
        for batch in batches {
            let files = (try? fm.contentsOfDirectory(at: batch, includingPropertiesForKeys: nil)) ?? []
            let usable = files.filter { !$0.lastPathComponent.hasPrefix(".") }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            if !usable.isEmpty {
                await importFiles(usable, into: context)
            }
            try? fm.removeItem(at: batch)
        }
    }

    static func duplicate(_ doc: ScanDocument, in context: ModelContext) {
        guard let pdf = doc.pdfData else { return }
        let copy = insertDocument(title: String(localized: "\(doc.title) (copy)"), kind: doc.kind, pdf: pdf,
                                  text: doc.ocrText, folder: doc.folder, tags: doc.tags, in: context)
        copy.isFavorite = doc.isFavorite
    }

    static func merge(_ docs: [ScanDocument], in context: ModelContext) -> ScanDocument? {
        let datas = docs.compactMap(\.pdfData)
        guard let merged = PDFTools.merge(datas), let first = docs.first else { return nil }
        let text = docs.map(\.ocrText).joined(separator: "\n\n")
        return insertDocument(title: String(localized: "\(first.title) (merged)"), kind: first.kind, pdf: merged,
                              text: text, folder: first.folder, tags: first.tags, in: context)
    }

    static func delete(_ docs: [ScanDocument], in context: ModelContext) {
        for doc in docs {
            NotificationService.cancelReminder(for: doc)
            context.delete(doc)
        }
        try? context.save()
    }
}
