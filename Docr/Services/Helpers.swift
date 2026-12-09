import AVFoundation
import Contacts
import Foundation
import LocalAuthentication
import SwiftUI
import UIKit
import UserNotifications

// MARK: - Herinneringen (lokale meldingen)

enum NotificationService {
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        default:
            return (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        }
    }

    /// Herinnering voor bv. een verlopen ID-kaart, garantie of contract.
    static func scheduleReminder(for doc: ScanDocument, at date: Date, note: String) async -> Bool {
        guard await requestAuthorization() else { return false }
        let content = UNMutableNotificationContent()
        content.title = doc.title
        content.body = note.isEmpty ? String(localized: "Reminder for this document") : note
        content.sound = .default
        content.userInfo = ["documentID": doc.id.uuidString]
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: doc.id.uuidString, content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            return false
        }
    }

    static func cancelReminder(for doc: ScanDocument) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [doc.id.uuidString])
    }
}

// MARK: - Voorlezen (zoals Prizmo)

@MainActor
final class SpeechService: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    static let shared = SpeechService()

    @Published private(set) var isSpeaking = false
    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String) {
        stop()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        let utterance = AVSpeechUtterance(string: trimmed)
        if let lang = OCRService.dominantLanguage(of: trimmed) {
            utterance.voice = AVSpeechSynthesisVoice(language: lang)
        }
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synthesizer.speak(utterance)
        isSpeaking = true
    }

    func stop() {
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        isSpeaking = false
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}

// MARK: - Visitekaartjes (zoals Prizmo)

enum ContactParser {
    static func contact(from text: String) -> CNMutableContact {
        let contact = CNMutableContact()
        let lines = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let types: NSTextCheckingResult.CheckingType = [.phoneNumber, .link, .address]
        let detector = try? NSDataDetector(types: types.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        var usedLines = Set<String>()

        detector?.enumerateMatches(in: text, options: [], range: range) { match, _, _ in
            guard let match else { return }
            if let r = Range(match.range, in: text) { usedLines.insert(String(text[r])) }
            switch match.resultType {
            case .phoneNumber:
                if let number = match.phoneNumber {
                    contact.phoneNumbers.append(CNLabeledValue(label: CNLabelWork, value: CNPhoneNumber(stringValue: number)))
                }
            case .link:
                if let url = match.url {
                    if url.scheme == "mailto" {
                        let mail = url.absoluteString.replacingOccurrences(of: "mailto:", with: "")
                        contact.emailAddresses.append(CNLabeledValue(label: CNLabelWork, value: mail as NSString))
                    } else {
                        contact.urlAddresses.append(CNLabeledValue(label: CNLabelWork, value: url.absoluteString as NSString))
                    }
                }
            case .address:
                if let comps = match.addressComponents {
                    let address = CNMutablePostalAddress()
                    address.street = comps[.street] ?? ""
                    address.city = comps[.city] ?? ""
                    address.postalCode = comps[.zip] ?? ""
                    address.country = comps[.country] ?? ""
                    contact.postalAddresses.append(CNLabeledValue(label: CNLabelWork, value: address))
                }
            default:
                break
            }
        }

        // E-mailadressen die de detector als link mist.
        let emailRegex = try? NSRegularExpression(pattern: "[A-Z0-9._%+-]+@[A-Z0-9.-]+\\.[A-Z]{2,}", options: .caseInsensitive)
        let known = Set(contact.emailAddresses.map { ($0.value as String).lowercased() })
        emailRegex?.enumerateMatches(in: text, options: [], range: range) { match, _, _ in
            guard let match, let r = Range(match.range, in: text) else { return }
            let mail = String(text[r])
            usedLines.insert(mail)
            if !known.contains(mail.lowercased()) {
                contact.emailAddresses.append(CNLabeledValue(label: CNLabelWork, value: mail as NSString))
            }
        }

        // Naam en bedrijf: de eerste regels zonder cijfers of contactgegevens.
        let candidates = lines.filter { line in
            !usedLines.contains(where: { line.contains($0) || $0.contains(line) })
                && line.rangeOfCharacter(from: .decimalDigits) == nil
                && !line.contains("@") && !line.lowercased().contains("www")
        }
        if let name = candidates.first {
            let parts = name.split(separator: " ")
            contact.givenName = parts.first.map(String.init) ?? name
            contact.familyName = parts.dropFirst().joined(separator: " ")
        }
        if candidates.count > 1 { contact.jobTitle = candidates[1] }
        if candidates.count > 2 { contact.organizationName = candidates[2] }
        return contact
    }

    static func vCard(for contact: CNContact) -> Data? {
        try? CNContactVCardSerialization.data(with: [contact])
    }
}

// MARK: - Handtekeningen

enum SignatureStore {
    private static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let url = base.appendingPathComponent("Signatures", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true,
                                                 attributes: [.protectionKey: FileProtectionType.complete])
        return url
    }

    struct Signature: Identifiable, Hashable {
        let id: String
        let url: URL
        var image: UIImage? { UIImage(contentsOfFile: url.path) }
    }

    static func all() -> [Signature] {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.creationDateKey])) ?? []
        return files.filter { $0.pathExtension == "png" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
            .map { Signature(id: $0.lastPathComponent, url: $0) }
    }

    static func save(_ image: UIImage) {
        let name = "\(Int(Date.now.timeIntervalSince1970 * 1000)).png"
        if let data = image.pngData() {
            try? data.write(to: directory.appendingPathComponent(name), options: .completeFileProtection)
        }
    }

    static func delete(_ signature: Signature) {
        try? FileManager.default.removeItem(at: signature.url)
    }
}

// MARK: - App-vergrendeling (Face ID)

@MainActor
final class AppLock: ObservableObject {
    @Published var isLocked: Bool
    @Published private(set) var isAuthenticating = false

    init() {
        isLocked = UserDefaults.standard.bool(forKey: StorageKey.faceID)
    }

    var isEnabled: Bool { UserDefaults.standard.bool(forKey: StorageKey.faceID) }

    static var biometryName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return String(localized: "Passcode")
        }
    }

    func lockIfNeeded() {
        if isEnabled { isLocked = true }
    }

    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        if await Self.authenticate(reason: String(localized: "Unlock Docr to view your documents")) {
            isLocked = false
        }
    }

    /// Face ID / Touch ID met terugval op de toegangscode.
    static func authenticate(reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return false }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }

    func setEnabled(_ enabled: Bool) async -> Bool {
        if enabled {
            guard await Self.authenticate(reason: String(localized: "Turn on app lock for Docr")) else { return false }
        }
        UserDefaults.standard.set(enabled, forKey: StorageKey.faceID)
        objectWillChange.send()
        return true
    }
}

// MARK: - Navigatie en deep links

@MainActor
final class Router: ObservableObject {
    enum Tab: Hashable { case documents, folders, settings }
    enum ScanMode: String, Identifiable { case document, idCard, businessCard, whiteboard, receipt, book
        var id: String { rawValue }
    }

    @Published var tab: Tab = .documents
    @Published var documentsPath: [UUID] = []
    @Published var scanMode: ScanMode? = nil
    /// Geïmporteerde foto's die de scanflow moet gebruiken in plaats van de camera.
    @Published var pendingImages: [UIImage] = []
    /// Als gezet: nieuwe scans worden aan dit document toegevoegd.
    @Published var appendTargetID: UUID? = nil
    /// Workflow die op een document uitgevoerd moet worden.
    @Published var workflowRequest: WorkflowRequest? = nil
    /// Teller voor geopende flows; de review-prompt wacht tot deze 0 is.
    @Published var busyCount = 0

    var isCalm: Bool { busyCount == 0 && scanMode == nil }

    func startScan(_ mode: ScanMode = .document, images: [UIImage] = [], appendTo id: UUID? = nil) {
        pendingImages = images
        appendTargetID = id
        scanMode = mode
    }

    func open(documentID: UUID) {
        tab = .documents
        documentsPath = [documentID]
    }

    /// docr://scan, docr://scan/idcard, docr://document/<uuid>
    func handle(_ url: URL) -> Bool {
        guard url.scheme == "docr" else { return false }
        let parts = url.pathComponents.filter { $0 != "/" }
        switch url.host {
        case "scan":
            switch parts.first {
            case "idcard": scanMode = .idCard
            case "businesscard": scanMode = .businessCard
            case "whiteboard": scanMode = .whiteboard
            case "receipt": scanMode = .receipt
            default: scanMode = .document
            }
            return true
        case "document":
            if let id = parts.first.flatMap(UUID.init(uuidString:)) { open(documentID: id) }
            return true
        default:
            return false
        }
    }
}

struct WorkflowRequest: Identifiable {
    let id = UUID()
    let workflowID: UUID
    let documentID: UUID
}

// MARK: - Meldingen openen

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    @MainActor static var openDocument: ((UUID) -> Void)?
    @MainActor static var pendingDocument: UUID?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        if let raw = response.notification.request.content.userInfo["documentID"] as? String,
           let id = UUID(uuidString: raw) {
            Task { @MainActor in
                if let open = AppDelegate.openDocument { open(id) } else { AppDelegate.pendingDocument = id }
            }
        }
        completionHandler()
    }
}
