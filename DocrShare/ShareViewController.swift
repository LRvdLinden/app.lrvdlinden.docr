import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Share-extensie: zet PDF's en afbeeldingen in de App Group-inbox.
/// Docr importeert ze de volgende keer dat de app actief wordt.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: ShareView(model: model) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        })
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)

        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? [])
            .flatMap { $0.attachments ?? [] }
        Task { await model.save(providers) }
    }
}

@MainActor
final class ShareModel: ObservableObject {
    enum State { case working, done(Int), failed }
    @Published var state: State = .working

    func save(_ providers: [NSItemProvider]) async {
        let batch = AppGroup.newInboxBatch()
        var count = 0
        for (index, provider) in providers.enumerated() {
            let prefix = String(format: "%03d", index)
            if provider.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) {
                if await copy(provider, type: .pdf, to: batch.appendingPathComponent("\(prefix).pdf")) { count += 1 }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                if await copyImage(provider, to: batch.appendingPathComponent("\(prefix).jpg")) { count += 1 }
            }
        }
        if count == 0 {
            try? FileManager.default.removeItem(at: batch)
            state = .failed
        } else {
            state = .done(count)
        }
    }

    private func copy(_ provider: NSItemProvider, type: UTType, to destination: URL) async -> Bool {
        await withCheckedContinuation { continuation in
            _ = provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, _ in
                guard let url else { continuation.resume(returning: false); return }
                do {
                    try FileManager.default.copyItem(at: url, to: destination)
                    continuation.resume(returning: true)
                } catch {
                    continuation.resume(returning: false)
                }
            }
        }
    }

    private func copyImage(_ provider: NSItemProvider, to destination: URL) async -> Bool {
        await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                guard let data, let image = UIImage(data: data),
                      let jpeg = image.jpegData(compressionQuality: 0.9) else {
                    continuation.resume(returning: false)
                    return
                }
                do {
                    try jpeg.write(to: destination)
                    continuation.resume(returning: true)
                } catch {
                    continuation.resume(returning: false)
                }
            }
        }
    }
}

struct ShareView: View {
    @ObservedObject var model: ShareModel
    var onClose: () -> Void

    private var isWorking: Bool {
        if case .working = model.state { return true }
        return false
    }

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            switch model.state {
            case .working:
                ProgressView()
                Text("Adding to Docr…")
            case .done(let count):
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(Color(red: 0x27 / 255, green: 0x47 / 255, blue: 0xE8 / 255))
                Text("Added to Docr").font(.title2.bold())
                Text("\(count) files are waiting. Open Docr to see them as a document.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            case .failed:
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.orange)
                Text("Docr can only add PDFs and images.")
                    .multilineTextAlignment(.center)
            }
            Spacer()
            Button {
                onClose()
            } label: {
                Text("Done").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(red: 0x27 / 255, green: 0x47 / 255, blue: 0xE8 / 255))
            .disabled(isWorking)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }
}
