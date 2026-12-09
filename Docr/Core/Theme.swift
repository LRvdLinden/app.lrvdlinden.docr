import SwiftUI
import UIKit

extension Color {
    /// Kleur met een aparte waarde voor donkere modus (huisstijl LRvdLinden).
    init(light: UInt32, dark: UInt32) {
        func rgb(_ hex: UInt32) -> (CGFloat, CGFloat, CGFloat) {
            (CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255, CGFloat(hex & 0xFF) / 255)
        }
        let (lr, lg, lb) = rgb(light), (dr, dg, db) = rgb(dark)
        self.init(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark
                ? UIColor(red: dr, green: dg, blue: db, alpha: 1)
                : UIColor(red: lr, green: lg, blue: lb, alpha: 1)
        })
    }

    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

enum Theme {
    static let accent = Color(light: 0x2747E8, dark: 0x8A9DFF)
    static let accentSoft = Color(light: 0xE6EBFF, dark: 0x1D2547)
    static let ink = Color(light: 0x121726, dark: 0xE9ECF4)
    static let paper = Color(light: 0xF1F2F6, dark: 0x121726)
    static let card = Color(light: 0xFFFFFF, dark: 0x1A2030)
    static let line = Color(light: 0xDDE2EC, dark: 0x262D3D)

    /// Kleuren die je aan een map kunt geven.
    static let folderColors: [String] = ["2747E8", "4C6BFF", "0EA5E9", "10B981", "7ED321", "F5B731", "F2683A", "EF4444", "D83CF2", "64748B"]
    static let folderSymbols: [String] = ["folder", "house", "briefcase", "creditcard", "cart", "heart", "car", "graduationcap", "doc.text", "star", "building.columns", "cross.case"]
}

enum AppearanceSetting: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: LocalizedStringKey {
        switch self { case .system: "Automatic"; case .light: "Light"; case .dark: "Dark" }
    }
    var colorScheme: ColorScheme? {
        switch self { case .system: nil; case .light: .light; case .dark: .dark }
    }
}

/// Alle `@AppStorage`-sleutels op één plek (prefix per onderwerp).
enum StorageKey {
    static let appearance = "ui.appearance"
    static let onboardingDone = "onboarding.done"
    static let faceID = "security.faceID"
    static let defaultFilter = "scan.defaultFilter"
    static let dewrinkle = "scan.dewrinkle"
    static let naming = "scan.naming"
    static let compression = "scan.compression"
    static let defaultWorkflow = "scan.defaultWorkflow"
    static let sort = "documents.sort"
    static let lastSeenVersion = "ui.lastSeenVersion"
}

extension ByteCountFormatter {
    static func fileSize(_ bytes: Int) -> String {
        let f = ByteCountFormatter()
        f.allowedUnits = [.useKB, .useMB]
        f.countStyle = .file
        return f.string(fromByteCount: Int64(bytes))
    }
}

extension UIImage {
    /// Tekent het beeld opnieuw met oriëntatie `.up` (nodig voor Core Image en Vision).
    func normalized() -> UIImage {
        if imageOrientation == .up { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// Verkleint zodat de langste zijde hooguit `maxSide` pixels is.
    func resized(maxSide: CGFloat) -> UIImage {
        let pixelW = size.width * scale, pixelH = size.height * scale
        let longest = max(pixelW, pixelH)
        guard longest > maxSide else { return self }
        let factor = maxSide / longest
        let newSize = CGSize(width: (pixelW * factor).rounded(), height: (pixelH * factor).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    func rotated(clockwise: Bool = true) -> UIImage {
        let img = normalized()
        let newSize = CGSize(width: img.size.height, height: img.size.width)
        let format = UIGraphicsImageRendererFormat()
        format.scale = img.scale
        return UIGraphicsImageRenderer(size: newSize, format: format).image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: newSize.width / 2, y: newSize.height / 2)
            cg.rotate(by: clockwise ? .pi / 2 : -.pi / 2)
            img.draw(in: CGRect(x: -img.size.width / 2, y: -img.size.height / 2, width: img.size.width, height: img.size.height))
        }
    }
}
