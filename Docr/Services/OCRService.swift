import Foundation
import NaturalLanguage
import SwiftUI
import UIKit
import Vision

/// Tekstherkenning op het apparaat (Vision), ook voor Nederlands.
enum OCRService {
    struct Line: Hashable {
        let text: String
        /// Genormaliseerd vlak (0...1), oorsprong linksboven.
        let box: CGRect
    }

    struct Result {
        var lines: [Line]
        var text: String { lines.map(\.text).joined(separator: "\n") }
        static let empty = Result(lines: [])
    }

    static func recognize(_ image: UIImage) async -> Result {
        guard let cg = image.normalized().cgImage else { return .empty }
        return await Task.detached(priority: .userInitiated) { () -> Result in
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.automaticallyDetectsLanguage = true
            let supported = (try? request.supportedRecognitionLanguages()) ?? []
            let preferred = ["nl-NL", "en-US", "de-DE", "fr-FR", "es-ES", "it-IT", "sv-SE", "nb-NO", "da-DK", "pl-PL"]
            let langs = preferred.filter { supported.contains($0) }
            if !langs.isEmpty { request.recognitionLanguages = langs }

            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            do { try handler.perform([request]) } catch { return .empty }
            let observations = request.results ?? []
            let lines: [Line] = observations.compactMap { obs in
                guard let candidate = obs.topCandidates(1).first else { return nil }
                let b = obs.boundingBox
                return Line(text: candidate.string,
                            box: CGRect(x: b.minX, y: 1 - b.maxY, width: b.width, height: b.height))
            }
            // Leesvolgorde: van boven naar beneden, dan links naar rechts.
            let sorted = lines.sorted { a, c in
                abs(a.box.midY - c.box.midY) < min(a.box.height, c.box.height) * 0.5
                    ? a.box.minX < c.box.minX
                    : a.box.minY < c.box.minY
            }
            return Result(lines: sorted)
        }.value
    }

    /// Taal van een tekst, voor het voorlezen.
    static func dominantLanguage(of text: String) -> String? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(String(text.prefix(2000)))
        return recognizer.dominantLanguage?.rawValue
    }
}

/// Slimme bestandsnamen (Scannr, SwiftScan): eerste tekstregel of datum en tijd.
enum NamingMode: String, CaseIterable, Identifiable {
    case firstLine, dateTime, kindDate

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .firstLine: "First line of text"
        case .dateTime: "Date and time"
        case .kindDate: "Type and date"
        }
    }

    func suggestedName(ocrText: String, kind: DocKind, date: Date = .now) -> String {
        let stamp = date.formatted(.dateTime.day().month(.abbreviated).year().hour().minute())
        switch self {
        case .dateTime:
            return String(localized: "Scan \(stamp)")
        case .kindDate:
            return "\(kind.titleString) \(date.formatted(.dateTime.day().month(.abbreviated).year()))"
        case .firstLine:
            let candidate = ocrText
                .split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { line in
                    line.count >= 4 && line.count <= 60 && line.filter(\.isLetter).count >= 3
                }
            return candidate ?? String(localized: "Scan \(stamp)")
        }
    }
}
