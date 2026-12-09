import Foundation
import PDFKit
import SwiftUI
import UIKit

enum ExportFormat: String, CaseIterable, Identifiable, Codable {
    case pdf, jpg, txt, docx, pptx

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .pdf: "PDF"
        case .jpg: "JPG images"
        case .txt: "Text (TXT)"
        case .docx: "Word (DOCX)"
        case .pptx: "PowerPoint (PPTX)"
        }
    }

    var symbol: String {
        switch self {
        case .pdf: "doc.richtext"
        case .jpg: "photo.on.rectangle"
        case .txt: "text.alignleft"
        case .docx: "doc.text"
        case .pptx: "rectangle.on.rectangle"
        }
    }
}

enum ExportError: LocalizedError {
    case locked, empty

    var errorDescription: String? {
        switch self {
        case .locked: String(localized: "This PDF is protected with a password. Unlock it first.")
        case .empty: String(localized: "There is nothing to export.")
        }
    }
}

enum ExportService {
    /// Map met exportbestanden, wordt bij elke export opnieuw gebruikt.
    private static var exportDirectory: URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Export", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func cleanup() {
        try? FileManager.default.removeItem(at: exportDirectory)
    }

    static func safeFileName(_ title: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let cleaned = title.components(separatedBy: invalid).joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Docr" : String(cleaned.prefix(80))
    }

    /// Maakt de exportbestanden en geeft hun URL's terug.
    static func export(_ document: ScanDocument, as format: ExportFormat, level: CompressionLevel? = nil) throws -> [URL] {
        guard let original = document.pdfData else { throw ExportError.empty }
        let name = safeFileName(document.title)
        let folder = exportDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        if format == .pdf {
            var data = original
            if let level, !PDFTools.isLocked(original), let smaller = PDFTools.compress(original, level: level) {
                data = smaller
            }
            let url = folder.appendingPathComponent("\(name).pdf")
            try data.write(to: url, options: .completeFileProtection)
            return [url]
        }

        if PDFTools.isLocked(original) { throw ExportError.locked }

        switch format {
        case .pdf:
            return []
        case .jpg:
            let images = PDFTools.pageImages(original, scale: 2)
            guard !images.isEmpty else { throw ExportError.empty }
            return try images.enumerated().map { i, image -> URL in
                let url = folder.appendingPathComponent(images.count == 1 ? "\(name).jpg" : "\(name) \(i + 1).jpg")
                try (image.jpegData(compressionQuality: 0.85) ?? Data()).write(to: url)
                return url
            }
        case .txt:
            let url = folder.appendingPathComponent("\(name).txt")
            try Data(text(of: document).utf8).write(to: url)
            return [url]
        case .docx:
            let url = folder.appendingPathComponent("\(name).docx")
            try DocxWriter.make(pages: pageTexts(of: original, fallback: document.ocrText), title: document.title).write(to: url)
            return [url]
        case .pptx:
            let images = PDFTools.pageImages(original, scale: 1.5)
            guard !images.isEmpty else { throw ExportError.empty }
            let url = folder.appendingPathComponent("\(name).pptx")
            try PptxWriter.make(images: images).write(to: url)
            return [url]
        }
    }

    static func text(of document: ScanDocument) -> String {
        if !document.ocrText.isEmpty { return document.ocrText }
        guard let data = document.pdfData, let doc = PDFDocument(data: data), !doc.isLocked else { return "" }
        return doc.string ?? ""
    }

    static func pageTexts(of data: Data, fallback: String) -> [String] {
        guard let doc = PDFDocument(data: data), !doc.isLocked else { return [fallback] }
        let texts = (0..<doc.pageCount).map { doc.page(at: $0)?.string ?? "" }
        return texts.allSatisfy({ $0.isEmpty }) ? [fallback] : texts
    }

    /// Geschatte PDF-grootte per compressieniveau (Adobe Scan toont dit vóór het delen).
    static func estimatedSizes(for data: Data) -> [CompressionLevel: Int] {
        var result: [CompressionLevel: Int] = [:]
        for level in CompressionLevel.allCases {
            if let compressed = PDFTools.compress(data, level: level) {
                result[level] = compressed.count
            }
        }
        return result
    }
}
