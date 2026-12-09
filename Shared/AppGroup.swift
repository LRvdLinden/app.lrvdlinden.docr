import Foundation

/// Gedeelde opslag tussen de app en de share-extensie.
/// De extensie zet bestanden in `Inbox/<uuid>/`; de app importeert elke map als één document.
enum AppGroup {
    static let id = "group.app.lrvdlinden.docr"

    static var containerURL: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
            ?? FileManager.default.temporaryDirectory
    }

    static var inboxURL: URL {
        let url = containerURL.appendingPathComponent("Inbox", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Maakt een nieuwe, lege inbox-map voor één deel-actie.
    static func newInboxBatch() -> URL {
        let url = inboxURL.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
