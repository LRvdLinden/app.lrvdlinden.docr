import Foundation
import PDFKit
import UIKit

/// Bouwt doorzoekbare PDF's: een paginabeeld met daaronder een onzichtbare tekstlaag.
enum PDFBuilder {
    struct Page {
        var image: UIImage
        /// Tekstregels met een vlak in paginacoördinaten (oorsprong linksboven, in punten).
        var lines: [TextLine] = []
        /// Paginaformaat in punten; nil = A4-breedte met de verhouding van het beeld.
        var size: CGSize? = nil
    }

    struct TextLine {
        var text: String
        var rect: CGRect
    }

    static let a4Width: CGFloat = 595.2

    /// Paginaformaat voor een beeld: A4-breedte, hoogte volgens het beeld.
    static func pageSize(for image: UIImage) -> CGSize {
        let ratio = image.size.height / max(image.size.width, 1)
        return CGSize(width: a4Width, height: (a4Width * ratio).rounded())
    }

    /// Zet OCR-regels (genormaliseerd) om naar paginacoördinaten.
    static func lines(from ocr: OCRService.Result, pageSize: CGSize) -> [TextLine] {
        ocr.lines.map { line in
            TextLine(text: line.text, rect: CGRect(x: line.box.minX * pageSize.width,
                                                  y: line.box.minY * pageSize.height,
                                                  width: line.box.width * pageSize.width,
                                                  height: line.box.height * pageSize.height))
        }
    }

    static func makePDF(pages: [Page], level: CompressionLevel, title: String? = nil) -> Data {
        var info: [String: Any] = [kCGPDFContextCreator as String: "Docr"]
        if let title { info[kCGPDFContextTitle as String] = title }
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = info
        let first = pages.first.map { $0.size ?? pageSize(for: $0.image) } ?? CGSize(width: a4Width, height: 841.8)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: first), format: format)
        return renderer.pdfData { ctx in
            for page in pages {
                let size = page.size ?? pageSize(for: page.image)
                let bounds = CGRect(origin: .zero, size: size)
                ctx.beginPage(withBounds: bounds, pageInfo: [:])
                let jpeg = ImageProcessor.jpegData(page.image, level: level)
                let drawable = jpeg.flatMap(UIImage.init(data:)) ?? page.image
                drawable.draw(in: bounds)
                drawInvisibleText(page.lines, in: ctx.cgContext)
            }
        }
    }

    private static func drawInvisibleText(_ lines: [TextLine], in cg: CGContext) {
        for line in lines where !line.text.isEmpty && line.rect.width > 1 && line.rect.height > 1 {
            let font = UIFont.systemFont(ofSize: max(line.rect.height * 0.8, 1))
            let attr = NSAttributedString(string: line.text, attributes: [
                .font: font,
                .foregroundColor: UIColor.clear,
            ])
            let natural = attr.size()
            guard natural.width > 0, natural.height > 0 else { continue }
            cg.saveGState()
            cg.translateBy(x: line.rect.minX, y: line.rect.minY)
            cg.scaleBy(x: line.rect.width / natural.width, y: line.rect.height / natural.height)
            attr.draw(at: .zero)
            cg.restoreGState()
        }
    }
}

/// Bewerkingen op bestaande PDF's (PDFKit).
enum PDFTools {
    struct Info {
        var pageCount: Int
        var thumbnail: Data?
        var text: String
    }

    static func info(for data: Data) -> Info? {
        guard let doc = PDFDocument(data: data) else { return nil }
        let thumb = doc.isLocked ? nil : doc.page(at: 0)?.thumbnail(of: CGSize(width: 360, height: 480), for: .mediaBox).jpegData(compressionQuality: 0.7)
        return Info(pageCount: doc.pageCount, thumbnail: thumb, text: doc.isLocked ? "" : (doc.string ?? ""))
    }

    static func hasText(_ data: Data) -> Bool {
        guard let doc = PDFDocument(data: data), !doc.isLocked else { return false }
        return !(doc.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Paginabeeld (inclusief annotaties).
    static func render(_ page: PDFPage, scale: CGFloat = 2) -> UIImage {
        // thumbnail(of:for:) houdt rekening met rotatie en tekent annotaties mee.
        let size = displaySize(of: page)
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let thumb = page.thumbnail(of: target, for: .mediaBox)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: target))
            thumb.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// Paginaformaat in punten, rekening houdend met rotatie.
    static func displaySize(of page: PDFPage) -> CGSize {
        let b = page.bounds(for: .mediaBox)
        return (page.rotation % 180 == 0) ? b.size : CGSize(width: b.height, height: b.width)
    }

    /// Tekstregels van een pagina in coördinaten linksboven (voor het opnieuw opbouwen).
    static func textLines(of page: PDFPage) -> [PDFBuilder.TextLine] {
        let bounds = page.bounds(for: .mediaBox)
        guard page.rotation % 360 == 0,
              let selection = page.selection(for: bounds) else { return [] }
        return selection.selectionsByLine().compactMap { sel in
            guard let text = sel.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
            let r = sel.bounds(for: page)
            return PDFBuilder.TextLine(text: text, rect: CGRect(x: r.minX - bounds.minX,
                                                               y: bounds.maxY - r.maxY,
                                                               width: r.width, height: r.height))
        }
    }

    /// Maakt van een PDF-pagina een opbouwbare pagina (beeld + tekstlaag).
    /// `overlay` tekent extra inhoud (handtekening, tekening, zwarte vlakken) in paginacoördinaten.
    static func rebuildablePage(_ page: PDFPage, removingTextIn redactions: [CGRect] = [],
                                overlay: ((CGContext, CGSize) -> Void)? = nil) -> PDFBuilder.Page {
        var image = render(page, scale: 2)
        let size = displaySize(of: page)
        if let overlay {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            let base = image
            image = UIGraphicsImageRenderer(size: base.size, format: format).image { ctx in
                base.draw(at: .zero)
                ctx.cgContext.scaleBy(x: base.size.width / size.width, y: base.size.height / size.height)
                overlay(ctx.cgContext, size)
            }
        }
        let lines = textLines(of: page).filter { line in
            !redactions.contains { $0.intersects(line.rect) }
        }
        return PDFBuilder.Page(image: image, lines: lines, size: size)
    }

    // MARK: - Pagina's

    static func rotate(_ data: Data, pageIndex: Int, by degrees: Int = 90) -> Data? {
        guard let doc = PDFDocument(data: data), let page = doc.page(at: pageIndex) else { return nil }
        page.rotation = (page.rotation + degrees) % 360
        return doc.dataRepresentation()
    }

    static func delete(_ data: Data, pages indexes: IndexSet) -> Data? {
        guard let doc = PDFDocument(data: data), indexes.count < doc.pageCount else { return nil }
        for i in indexes.sorted(by: >) { doc.removePage(at: i) }
        return doc.dataRepresentation()
    }

    static func reorder(_ data: Data, order: [Int]) -> Data? {
        guard let doc = PDFDocument(data: data) else { return nil }
        let out = PDFDocument()
        for (newIndex, old) in order.enumerated() {
            guard let page = doc.page(at: old)?.copy() as? PDFPage else { continue }
            out.insert(page, at: newIndex)
        }
        return out.dataRepresentation()
    }

    static func extract(_ data: Data, pages indexes: [Int]) -> Data? {
        guard let doc = PDFDocument(data: data) else { return nil }
        let out = PDFDocument()
        for (n, i) in indexes.sorted().enumerated() {
            guard let page = doc.page(at: i)?.copy() as? PDFPage else { continue }
            out.insert(page, at: n)
        }
        return out.pageCount > 0 ? out.dataRepresentation() : nil
    }

    static func merge(_ items: [Data]) -> Data? {
        let out = PDFDocument()
        for data in items {
            guard let doc = PDFDocument(data: data), !doc.isLocked else { continue }
            for i in 0..<doc.pageCount {
                guard let page = doc.page(at: i)?.copy() as? PDFPage else { continue }
                out.insert(page, at: out.pageCount)
            }
        }
        return out.pageCount > 0 ? out.dataRepresentation() : nil
    }

    static func append(_ data: Data, with extra: Data) -> Data? {
        merge([data, extra])
    }

    static func replacePage(_ data: Data, at index: Int, with pageData: Data) -> Data? {
        guard let doc = PDFDocument(data: data), let newDoc = PDFDocument(data: pageData),
              let newPage = newDoc.page(at: 0)?.copy() as? PDFPage else { return nil }
        doc.removePage(at: index)
        doc.insert(newPage, at: index)
        return doc.dataRepresentation()
    }

    /// Bouwt één pagina opnieuw op (handtekening, tekening, zwart maken) en zet hem terug.
    static func rebuildPage(_ data: Data, at index: Int, level: CompressionLevel = .low,
                            removingTextIn redactions: [CGRect] = [],
                            overlay: @escaping (CGContext, CGSize) -> Void) -> Data? {
        guard let doc = PDFDocument(data: data), let page = doc.page(at: index) else { return nil }
        let rebuilt = rebuildablePage(page, removingTextIn: redactions, overlay: overlay)
        let single = PDFBuilder.makePDF(pages: [rebuilt], level: level)
        return replacePage(data, at: index, with: single)
    }

    /// Kleiner maken: elke pagina opnieuw als beeld + tekstlaag.
    static func compress(_ data: Data, level: CompressionLevel) -> Data? {
        guard let doc = PDFDocument(data: data), !doc.isLocked else { return nil }
        let pages = (0..<doc.pageCount).compactMap { doc.page(at: $0) }.map { rebuildablePage($0) }
        guard !pages.isEmpty else { return nil }
        return PDFBuilder.makePDF(pages: pages, level: level)
    }

    // MARK: - Wachtwoord

    static func encrypt(_ data: Data, password: String) -> Data? {
        guard let doc = PDFDocument(data: data) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: url) }
        let ok = doc.write(to: url, withOptions: [
            .userPasswordOption: password,
            .ownerPasswordOption: password,
        ])
        return ok ? try? Data(contentsOf: url) : nil
    }

    /// Ontgrendelt en slaat zonder wachtwoord op.
    static func decrypt(_ data: Data, password: String) -> Data? {
        guard let doc = PDFDocument(data: data) else { return nil }
        if doc.isLocked && !doc.unlock(withPassword: password) { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: url) }
        return doc.write(to: url) ? try? Data(contentsOf: url) : nil
    }

    static func isLocked(_ data: Data) -> Bool {
        PDFDocument(data: data)?.isLocked ?? false
    }

    static func pageImages(_ data: Data, scale: CGFloat = 2, password: String? = nil) -> [UIImage] {
        guard let doc = PDFDocument(data: data) else { return [] }
        if doc.isLocked, let password { _ = doc.unlock(withPassword: password) }
        guard !doc.isLocked else { return [] }
        return (0..<doc.pageCount).compactMap { doc.page(at: $0) }.map { render($0, scale: scale) }
    }

    /// OCR op een PDF zonder tekst: elke pagina herkennen en opnieuw opbouwen.
    static func addTextLayer(_ data: Data, level: CompressionLevel = .low) async -> (data: Data, text: String)? {
        guard let doc = PDFDocument(data: data), !doc.isLocked else { return nil }
        var pages: [PDFBuilder.Page] = []
        var texts: [String] = []
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let image = render(page, scale: 2)
            let size = displaySize(of: page)
            let ocr = await OCRService.recognize(image)
            texts.append(ocr.text)
            pages.append(PDFBuilder.Page(image: image, lines: PDFBuilder.lines(from: ocr, pageSize: size), size: size))
        }
        guard !pages.isEmpty else { return nil }
        return (PDFBuilder.makePDF(pages: pages, level: level), texts.joined(separator: "\n\n"))
    }
}
