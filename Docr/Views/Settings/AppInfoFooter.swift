import StoreKit
import SwiftUI
import UIKit

/// Taal van de app (volgt de iOS-taal), als code van twee letters.
enum AppLanguage {
    static var code: String {
        let lang = String((Bundle.main.preferredLocalizations.first ?? "en").prefix(2))
        // Noors heet in de String Catalog "nb"; de kaart-teksten gebruiken "no".
        return lang == "nb" ? "no" : lang
    }
}

/// Icoon, versie en copyright helemaal onderaan de instellingen.
struct AppInfoFooter: View {
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 64

    private let info = Bundle.main.infoDictionary ?? [:]
    private var appName: String {
        info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? ""
    }
    private var version: String { info["CFBundleShortVersionString"] as? String ?? "–" }
    private var build: String { info["CFBundleVersion"] as? String ?? "–" }
    /// String(...) voorkomt "2.026" door getalopmaak.
    private var year: String { String(Calendar.current.component(.year, from: .now)) }

    var body: some View {
        VStack(spacing: 10) {
            if let icon = Self.appIcon {
                icon
                    .resizable()
                    .scaledToFit()
                    .frame(width: iconSize, height: iconSize)
                    .clipShape(RoundedRectangle(cornerRadius: iconSize * 0.2237, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: iconSize * 0.2237, style: .continuous)
                        .strokeBorder(.primary.opacity(0.08), lineWidth: 0.5))
                    .accessibilityHidden(true)
                    .padding(.bottom, 6)
            }
            Text(verbatim: "\(AppInfoText.current.version): \(version) (\(build))")
            Text(verbatim: "© \(year) \(appName)")
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .accessibilityElement(children: .combine)
    }

    /// Eerst de image set "AppIconDisplay", anders het primaire icoon uit de bundle.
    static var appIcon: Image? {
        if let img = UIImage(named: "AppIconDisplay") { return Image(uiImage: img) }
        guard let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
              let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
              let files = primary["CFBundleIconFiles"] as? [String],
              let name = files.last,
              let img = UIImage(named: name) else { return nil }
        return Image(uiImage: img)
    }
}

struct AppInfoText {
    let version: String
    static var current: AppInfoText { all[AppLanguage.code] ?? all["en"]! }
    static let all: [String: AppInfoText] = [
        "nl": .init(version: "Versie"),   "en": .init(version: "Version"),
        "de": .init(version: "Version"),  "fr": .init(version: "Version"),
        "es": .init(version: "Versión"),  "it": .init(version: "Versione"),
        "sv": .init(version: "Version"),  "no": .init(version: "Versjon"),
        "da": .init(version: "Version"),  "pl": .init(version: "Wersja"),
    ]
}

// MARK: - App Store-beoordeling

enum ReviewPrompter {
    private static let firstUseKey = "review.firstUseDate"
    private static let lastAskKey = "review.lastRequestDate"
    static let firstDelay: TimeInterval = 4 * 60 * 60
    static let interval: TimeInterval = 7 * 24 * 60 * 60

    /// Roep aan bij elke start; zet de eerste-gebruiksdatum één keer.
    static func registerUse(now: Date = .now) {
        let d = UserDefaults.standard
        if d.object(forKey: firstUseKey) == nil { d.set(now, forKey: firstUseKey) }
    }

    static func isEligible(now: Date = .now) -> Bool {
        let d = UserDefaults.standard
        guard let first = d.object(forKey: firstUseKey) as? Date,
              now.timeIntervalSince(first) >= firstDelay else { return false }
        if let last = d.object(forKey: lastAskKey) as? Date,
           now.timeIntervalSince(last) < interval { return false }
        return true
    }

    static func markRequested(now: Date = .now) {
        UserDefaults.standard.set(now, forKey: lastAskKey)
    }
}

/// Hang aan de root-view: .reviewPrompt(isCalm: …)
struct ReviewPromptModifier: ViewModifier {
    let isCalm: Bool
    @Environment(\.requestReview) private var requestReview
    @Environment(\.scenePhase) private var scenePhase
    @State private var task: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onAppear { ReviewPrompter.registerUse() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { schedule() } else { task?.cancel() }
            }
            .onChange(of: isCalm) { _, calm in
                if calm { schedule() } else { task?.cancel() }
            }
            .task { schedule() }
    }

    private func schedule() {
        task?.cancel()
        guard isCalm, ReviewPrompter.isEligible() else { return }
        task = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled, isCalm, scenePhase == .active,
                  ReviewPrompter.isEligible() else { return }
            ReviewPrompter.markRequested()
            requestReview()
        }
    }
}

extension View {
    func reviewPrompt(isCalm: Bool) -> some View {
        modifier(ReviewPromptModifier(isCalm: isCalm))
    }
}
