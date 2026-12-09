import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit
import Vision

/// Kleurfilters zoals in Scanner Pro, Genius Scan en Office Lens.
enum ScanFilter: String, CaseIterable, Identifiable, Codable {
    case original, enhanced, grayscale, blackWhite, whiteboard, photo

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .original: "Original"
        case .enhanced: "Auto"
        case .grayscale: "Grayscale"
        case .blackWhite: "Black & white"
        case .whiteboard: "Whiteboard"
        case .photo: "Photo"
        }
    }

    var symbol: String {
        switch self {
        case .original: "photo"
        case .enhanced: "wand.and.stars"
        case .grayscale: "circle.lefthalf.filled"
        case .blackWhite: "doc.plaintext"
        case .whiteboard: "rectangle.and.pencil.and.ellipsis"
        case .photo: "camera.filters"
        }
    }
}

/// Compressieniveau voor PDF's (kwaliteit tegenover bestandsgrootte).
enum CompressionLevel: String, CaseIterable, Identifiable, Codable {
    case low, medium, high

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .low: "Best quality"
        case .medium: "Balanced"
        case .high: "Smallest file"
        }
    }

    /// Langste zijde van een paginabeeld in pixels.
    var maxSide: CGFloat {
        switch self { case .low: 3000; case .medium: 2200; case .high: 1500 }
    }

    var jpegQuality: CGFloat {
        switch self { case .low: 0.85; case .medium: 0.65; case .high: 0.45 }
    }
}

enum ImageProcessor {
    static let context = CIContext(options: [.useSoftwareRenderer: false])

    static func apply(_ filter: ScanFilter, to image: UIImage, dewrinkle: Bool = false) -> UIImage {
        let source = image.normalized()
        guard var ci = CIImage(image: source) else { return source }

        if dewrinkle && filter != .original && filter != .photo {
            ci = reduceWrinkles(ci)
        }

        switch filter {
        case .original:
            break
        case .enhanced:
            ci = liftShadows(ci, amount: 0.7)
            ci = colorControls(ci, saturation: 1.1, brightness: 0.02, contrast: 1.15)
            ci = sharpen(ci)
        case .grayscale:
            ci = liftShadows(ci, amount: 0.8)
            ci = colorControls(ci, saturation: 0, brightness: 0.04, contrast: 1.25)
            ci = sharpen(ci)
        case .blackWhite:
            ci = liftShadows(ci, amount: 1)
            ci = colorControls(ci, saturation: 0, brightness: 0.12, contrast: 2.4)
            ci = sharpen(ci)
        case .whiteboard:
            ci = liftShadows(ci, amount: 1)
            ci = colorControls(ci, saturation: 1.5, brightness: 0.16, contrast: 1.7)
            ci = sharpen(ci)
        case .photo:
            let vibrance = CIFilter.vibrance()
            vibrance.inputImage = ci
            vibrance.amount = 0.3
            ci = vibrance.outputImage ?? ci
        }

        guard let cg = context.createCGImage(ci, from: ci.extent) else { return source }
        return UIImage(cgImage: cg, scale: source.scale, orientation: .up)
    }

    private static func colorControls(_ image: CIImage, saturation: Float, brightness: Float, contrast: Float) -> CIImage {
        let f = CIFilter.colorControls()
        f.inputImage = image
        f.saturation = saturation
        f.brightness = brightness
        f.contrast = contrast
        return f.outputImage ?? image
    }

    private static func liftShadows(_ image: CIImage, amount: Float) -> CIImage {
        let f = CIFilter.highlightShadowAdjust()
        f.inputImage = image
        f.shadowAmount = amount
        f.highlightAmount = 1
        f.radius = 10
        return f.outputImage ?? image
    }

    private static func sharpen(_ image: CIImage) -> CIImage {
        let f = CIFilter.unsharpMask()
        f.inputImage = image
        f.radius = 2
        f.intensity = 0.5
        return f.outputImage ?? image
    }

    /// Vermindert kreukels en schaduwen (zoals Genius Scan): ruis weg en schaduwen ophalen.
    private static func reduceWrinkles(_ image: CIImage) -> CIImage {
        let noise = CIFilter.noiseReduction()
        noise.inputImage = image
        noise.noiseLevel = 0.03
        noise.sharpness = 0.4
        let denoised = noise.outputImage ?? image
        return liftShadows(denoised, amount: 1)
    }

    // MARK: - Randen en perspectief

    /// Vier hoeken in genormaliseerde coördinaten (0...1, oorsprong linksboven).
    struct Quad: Equatable {
        var topLeft: CGPoint
        var topRight: CGPoint
        var bottomRight: CGPoint
        var bottomLeft: CGPoint

        static let full = Quad(topLeft: CGPoint(x: 0, y: 0), topRight: CGPoint(x: 1, y: 0),
                               bottomRight: CGPoint(x: 1, y: 1), bottomLeft: CGPoint(x: 0, y: 1))

        var points: [CGPoint] { [topLeft, topRight, bottomRight, bottomLeft] }

        subscript(index: Int) -> CGPoint {
            get { points[index] }
            set {
                switch index {
                case 0: topLeft = newValue
                case 1: topRight = newValue
                case 2: bottomRight = newValue
                default: bottomLeft = newValue
                }
            }
        }
    }

    /// Zoekt de documentranden in een foto (gebruikt bij geïmporteerde foto's).
    static func detectQuad(in image: UIImage) async -> Quad? {
        guard let cg = image.normalized().cgImage else { return nil }
        return await Task.detached(priority: .userInitiated) { () -> Quad? in
            let request = VNDetectRectanglesRequest()
            request.minimumConfidence = 0.6
            request.minimumAspectRatio = 0.3
            request.maximumObservations = 1
            request.quadratureTolerance = 30
            let handler = VNImageRequestHandler(cgImage: cg, options: [:])
            try? handler.perform([request])
            guard let r = request.results?.first else { return nil }
            func flip(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: 1 - p.y) }
            return Quad(topLeft: flip(r.topLeft), topRight: flip(r.topRight),
                        bottomRight: flip(r.bottomRight), bottomLeft: flip(r.bottomLeft))
        }.value
    }

    /// Snijdt uit en zet recht op basis van vier hoeken.
    static func perspectiveCorrect(_ image: UIImage, quad: Quad) -> UIImage {
        let source = image.normalized()
        guard quad != .full, let ci = CIImage(image: source) else { return source }
        let w = ci.extent.width, h = ci.extent.height
        // Core Image gebruikt een oorsprong linksonder.
        func vec(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * w, y: (1 - p.y) * h) }
        let f = CIFilter.perspectiveCorrection()
        f.inputImage = ci
        f.topLeft = vec(quad.topLeft)
        f.topRight = vec(quad.topRight)
        f.bottomRight = vec(quad.bottomRight)
        f.bottomLeft = vec(quad.bottomLeft)
        guard let out = f.outputImage, let cg = context.createCGImage(out, from: out.extent) else { return source }
        return UIImage(cgImage: cg, scale: source.scale, orientation: .up)
    }

    // MARK: - Samenstellen

    /// Zet voor- en achterkant van een ID-kaart samen op één A4-pagina (zoals Genius Scan en Scanner Pro).
    static func composeIDCard(front: UIImage, back: UIImage?) -> UIImage {
        let page = CGSize(width: 1240, height: 1754) // A4 op 150 dpi
        let cardWidth = page.width * 0.62
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: page, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: page))
            let images = [front, back].compactMap { $0?.normalized() }
            for (i, img) in images.enumerated() {
                let aspect = img.size.height / max(img.size.width, 1)
                let size = CGSize(width: cardWidth, height: cardWidth * aspect)
                let y = i == 0 ? page.height * 0.12 : page.height * 0.55
                img.draw(in: CGRect(x: (page.width - size.width) / 2, y: y, width: size.width, height: size.height))
            }
        }
    }

    /// JPEG-gegevens voor een paginabeeld bij een compressieniveau.
    static func jpegData(_ image: UIImage, level: CompressionLevel) -> Data? {
        image.resized(maxSide: level.maxSide).jpegData(compressionQuality: level.jpegQuality)
    }
}
