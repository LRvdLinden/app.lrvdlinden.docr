import Contacts
import ContactsUI
import MessageUI
import PDFKit
import PencilKit
import SwiftUI
import UIKit
import VisionKit

// MARK: - Documentcamera (VisionKit)

struct DocumentCameraView: UIViewControllerRepresentable {
    var onFinish: ([UIImage]) -> Void
    var onCancel: () -> Void

    static var isSupported: Bool { VNDocumentCameraViewController.isSupported }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: DocumentCameraView
        init(_ parent: DocumentCameraView) { self.parent = parent }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            let images = (0..<scan.pageCount).map { scan.imageOfPage(at: $0).normalized() }
            parent.onFinish(images)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.onCancel()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            parent.onCancel()
        }
    }
}

// MARK: - PDF-weergave

/// Houdt een verwijzing naar de PDFView bij, voor selectie, huidige pagina en tikken om te plaatsen.
@MainActor
final class PDFViewController: ObservableObject {
    weak var pdfView: PDFView?
    @Published var currentPageIndex = 0
    @Published var pageCount = 0
    @Published var hasSelection = false
    /// Als gezet: de volgende tik op een pagina roept dit aan (punt in PDF-coördinaten).
    @Published var placement: ((Int, CGPoint) -> Void)?

    var document: PDFDocument? { pdfView?.document }

    func go(to index: Int) {
        guard let doc = pdfView?.document, let page = doc.page(at: index) else { return }
        pdfView?.go(to: page)
    }
}

struct PDFKitView: UIViewRepresentable {
    let data: Data?
    /// Verandert wanneer de PDF opnieuw geladen moet worden.
    let version: Date
    var password: String? = nil
    @ObservedObject var controller: PDFViewController

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.pageShadowsEnabled = true
        view.backgroundColor = .secondarySystemBackground
        controller.pdfView = view

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)

        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.pageChanged),
                                               name: .PDFViewPageChanged, object: view)
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.selectionChanged),
                                               name: .PDFViewSelectionChanged, object: view)
        load(into: view, coordinator: context.coordinator)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if context.coordinator.loadedVersion != version || context.coordinator.loadedPassword != password {
            let index = controller.currentPageIndex
            load(into: view, coordinator: context.coordinator)
            controller.go(to: min(index, max(controller.pageCount - 1, 0)))
        }
    }

    private func load(into view: PDFView, coordinator: Coordinator) {
        coordinator.loadedVersion = version
        coordinator.loadedPassword = password
        guard let data, let doc = PDFDocument(data: data) else {
            view.document = nil
            return
        }
        if doc.isLocked, let password { _ = doc.unlock(withPassword: password) }
        view.document = doc
        let count = doc.pageCount
        let controller = controller
        Task { @MainActor in controller.pageCount = count }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject {
        let parent: PDFKitView
        var loadedVersion: Date?
        var loadedPassword: String?

        init(_ parent: PDFKitView) { self.parent = parent }

        @objc func pageChanged(_ note: Notification) {
            guard let view = note.object as? PDFView, let page = view.currentPage,
                  let index = view.document?.index(for: page) else { return }
            Task { @MainActor in self.parent.controller.currentPageIndex = index }
        }

        @objc func selectionChanged(_ note: Notification) {
            guard let view = note.object as? PDFView else { return }
            let has = !(view.currentSelection?.string ?? "").isEmpty
            Task { @MainActor in self.parent.controller.hasSelection = has }
        }

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? PDFView else { return }
            let location = gesture.location(in: view)
            guard let page = view.page(for: location, nearest: true),
                  let index = view.document?.index(for: page) else { return }
            let point = view.convert(location, to: page)
            Task { @MainActor in
                guard let handler = self.parent.controller.placement else { return }
                self.parent.controller.placement = nil
                handler(index, point)
            }
        }
    }
}

// MARK: - Delen, mail, bestanden, contact

struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct MailView: UIViewControllerRepresentable {
    let recipients: [String]
    let subject: String
    let attachments: [URL]
    @Environment(\.dismiss) private var dismiss

    static var canSend: Bool { MFMailComposeViewController.canSendMail() }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let vc = MFMailComposeViewController()
        vc.mailComposeDelegate = context.coordinator
        vc.setToRecipients(recipients)
        vc.setSubject(subject)
        for url in attachments {
            if let data = try? Data(contentsOf: url) {
                let mime: String
                switch url.pathExtension.lowercased() {
                case "pdf": mime = "application/pdf"
                case "jpg", "jpeg": mime = "image/jpeg"
                case "txt": mime = "text/plain"
                case "docx": mime = "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
                case "pptx": mime = "application/vnd.openxmlformats-officedocument.presentationml.presentation"
                default: mime = "application/octet-stream"
                }
                vc.addAttachmentData(data, mimeType: mime, fileName: url.lastPathComponent)
            }
        }
        return vc
    }

    func updateUIViewController(_ uiViewController: MFMailComposeViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, MFMailComposeViewControllerDelegate {
        let parent: MailView
        init(_ parent: MailView) { self.parent = parent }

        func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
            parent.dismiss()
        }
    }
}

/// "Bewaar in Bestanden": kopieert exportbestanden naar een gekozen map.
struct FileExportPicker: UIViewControllerRepresentable {
    let urls: [URL]

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        UIDocumentPickerViewController(forExporting: urls, asCopy: true)
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}
}

struct NewContactView: UIViewControllerRepresentable {
    let contact: CNContact
    var onDone: () -> Void

    func makeUIViewController(context: Context) -> UINavigationController {
        let vc = CNContactViewController(forNewContact: contact)
        vc.contactStore = CNContactStore()
        vc.delegate = context.coordinator
        return UINavigationController(rootViewController: vc)
    }

    func updateUIViewController(_ uiViewController: UINavigationController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, CNContactViewControllerDelegate {
        let parent: NewContactView
        init(_ parent: NewContactView) { self.parent = parent }

        func contactViewController(_ viewController: CNContactViewController, didCompleteWith contact: CNContact?) {
            parent.onDone()
        }
    }
}

// MARK: - Tekenen (PencilKit)

struct CanvasView: UIViewRepresentable {
    @Binding var canvas: PKCanvasView
    var showsToolPicker = true
    var drawingPolicy: PKCanvasViewDrawingPolicy = .anyInput

    func makeUIView(context: Context) -> PKCanvasView {
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = drawingPolicy
        canvas.tool = PKInkingTool(.pen, color: .systemBlue, width: 4)
        if showsToolPicker {
            context.coordinator.toolPicker.setVisible(true, forFirstResponder: canvas)
            context.coordinator.toolPicker.addObserver(canvas)
            DispatchQueue.main.async { canvas.becomeFirstResponder() }
        }
        return canvas
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        let toolPicker = PKToolPicker()
    }
}
