import Contacts
import PDFKit
import SwiftData
import SwiftUI

struct DocumentDetailView: View {
    @Bindable var document: ScanDocument
    @EnvironmentObject private var router: Router
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Workflow.name) private var workflows: [Workflow]
    @StateObject private var pdf = PDFViewController()
    @ObservedObject private var speech = SpeechService.shared

    @State private var sheet: DetailSheet?
    @State private var viewPassword: String?
    @State private var passwordInput = ""
    @State private var wrongPassword = false
    @State private var confirmDelete = false
    @State private var placingHint: LocalizedStringKey?
    @State private var isWorking = false
    @State private var saved = false

    enum DetailSheet: Identifiable {
        case rename, tags, folder, reminder, password, export, text, markup(Int), redact(Int),
             signatures, addText, pages, contact(CNContact)

        var id: String {
            switch self {
            case .rename: "rename"
            case .tags: "tags"
            case .folder: "folder"
            case .reminder: "reminder"
            case .password: "password"
            case .export: "export"
            case .text: "text"
            case .markup(let i): "markup\(i)"
            case .redact(let i): "redact\(i)"
            case .signatures: "signatures"
            case .addText: "addText"
            case .pages: "pages"
            case .contact: "contact"
            }
        }
    }

    private var isLockedForViewing: Bool {
        guard let data = document.pdfData else { return false }
        return PDFTools.isLocked(data) && viewPassword == nil
    }

    /// Bewerken kan alleen zonder wachtwoord (eerst ontgrendelen via "Wachtwoord verwijderen").
    private var canEdit: Bool { !document.isPasswordProtected && document.pdfData != nil }

    var body: some View {
        Group {
            if isLockedForViewing {
                unlockView
            } else {
                PDFKitView(data: document.pdfData, version: document.updatedAt, password: viewPassword, controller: pdf)
                    .ignoresSafeArea(edges: .bottom)
                    .overlay(alignment: .bottom) { bottomOverlay }
            }
        }
        .navigationTitle(Text(verbatim: document.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .sheet(item: $sheet, onDismiss: { router.busyCount = max(router.busyCount - 1, 0) }) { sheet in
            sheetContent(sheet)
        }
        .onChange(of: sheet?.id) { old, new in
            if old == nil && new != nil { router.busyCount += 1 }
        }
        .confirmationDialog("Delete document?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Library.delete([document], in: context)
                dismiss()
            }
        } message: {
            Text("This also removes it from your other devices. This cannot be undone.")
        }
        .sensoryFeedback(.success, trigger: saved)
        .onDisappear { speech.stop() }
    }

    // MARK: - Onderdelen

    private var unlockView: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.doc").font(.system(size: 56)).foregroundStyle(Theme.accent)
            Text("This PDF is protected").font(.title3.bold())
            SecureField("Password", text: $passwordInput)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 320)
                .onSubmit(tryUnlock)
            if wrongPassword {
                Text("Wrong password.").foregroundStyle(.red).font(.callout)
            }
            Button("Open", action: tryUnlock)
                .buttonStyle(.borderedProminent)
                .disabled(passwordInput.isEmpty)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var bottomOverlay: some View {
        VStack(spacing: 8) {
            if let placingHint {
                HStack {
                    Image(systemName: "hand.tap")
                    Text(placingHint)
                    Spacer()
                    Button("Cancel") {
                        pdf.placement = nil
                        self.placingHint = nil
                    }
                }
                .font(.subheadline.weight(.medium))
                .padding(12)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal)
            }
            if isWorking {
                ProgressView().padding(12).background(.regularMaterial, in: Capsule())
            }
            if pdf.pageCount > 1 {
                Text("Page \(pdf.currentPageIndex + 1) of \(pdf.pageCount)")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.regularMaterial, in: Capsule())
            }
        }
        .padding(.bottom, 24)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { sheet = .export } label: {
                Image(systemName: "square.and.arrow.up").accessibilityLabel("Share")
            }
            if canEdit { editMenu }
            moreMenu
        }
    }

    private var editMenu: some View {
        Menu {
            Section {
                Button { sheet = .markup(pdf.currentPageIndex) } label: { Label("Draw and annotate", systemImage: "pencil.tip.crop.circle") }
                Button { sheet = .signatures } label: { Label("Sign", systemImage: "signature") }
                Button { sheet = .addText } label: { Label("Add text", systemImage: "textformat") }
                Button { highlightSelection() } label: { Label("Highlight selected text", systemImage: "highlighter") }
                    .disabled(!pdf.hasSelection)
                Button { sheet = .redact(pdf.currentPageIndex) } label: { Label("Black out", systemImage: "rectangle.inset.filled") }
            }
            Section {
                Button { sheet = .pages } label: { Label("Pages", systemImage: "square.grid.2x2") }
                Button { router.startScan(.document, appendTo: document.id) } label: { Label("Add scanned pages", systemImage: "doc.badge.plus") }
                Button { rotateCurrentPage() } label: { Label("Rotate page", systemImage: "rotate.right") }
                Button { Task { await recognizeText() } } label: { Label("Recognize text (OCR)", systemImage: "text.viewfinder") }
            }
        } label: {
            Image(systemName: "pencil.circle").accessibilityLabel("Edit")
        }
    }

    private var moreMenu: some View {
        Menu {
            Section {
                Button { sheet = .text } label: { Label("Show text", systemImage: "text.alignleft") }
                Button {
                    if speech.isSpeaking { speech.stop() } else { speech.speak(ExportService.text(of: document)) }
                } label: {
                    Label(speech.isSpeaking ? LocalizedStringKey("Stop reading") : LocalizedStringKey("Read aloud"),
                          systemImage: speech.isSpeaking ? "stop.circle" : "speaker.wave.2")
                }
                if document.kind == .businessCard {
                    Button {
                        sheet = .contact(ContactParser.contact(from: document.ocrText))
                    } label: { Label("Save as contact", systemImage: "person.crop.circle.badge.plus") }
                }
            }
            Section {
                Button { sheet = .rename } label: { Label("Rename", systemImage: "pencil") }
                Button { sheet = .folder } label: { Label("Move to folder", systemImage: "folder") }
                Button { sheet = .tags } label: { Label("Tags", systemImage: "tag") }
                Button {
                    document.isFavorite.toggle()
                    try? context.save()
                } label: {
                    Label(document.isFavorite ? LocalizedStringKey("Remove from favorites") : LocalizedStringKey("Favorite"),
                          systemImage: document.isFavorite ? "star.slash" : "star")
                }
                Button { sheet = .reminder } label: { Label("Reminder", systemImage: "bell") }
                Button { sheet = .password } label: {
                    Label(document.isPasswordProtected ? LocalizedStringKey("Remove password") : LocalizedStringKey("Protect with password"),
                          systemImage: document.isPasswordProtected ? "lock.open" : "lock")
                }
            }
            if !workflows.isEmpty {
                Section("Workflows") {
                    ForEach(workflows) { wf in
                        Button {
                            router.workflowRequest = WorkflowRequest(workflowID: wf.id, documentID: document.id)
                        } label: {
                            Label { Text(verbatim: wf.name) } icon: { Image(systemName: wf.action.symbol) }
                        }
                    }
                }
            }
            Section {
                Button { Library.duplicate(document, in: context) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
                Button(role: .destructive) { confirmDelete = true } label: { Label("Delete", systemImage: "trash") }
            }
        } label: {
            Image(systemName: "ellipsis.circle").accessibilityLabel("More")
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: DetailSheet) -> some View {
        switch sheet {
        case .rename: RenameSheet(document: document)
        case .tags: TagEditorSheet(document: document)
        case .folder: FolderPickerSheet(document: document)
        case .reminder: ReminderSheet(document: document)
        case .password: PasswordSheet(document: document)
        case .export: ExportSheet(document: document)
        case .text: TextSheet(text: ExportService.text(of: document), title: document.title)
        case .markup(let index):
            if let pdf = loadPDF(), pdf.page(at: index) != nil {
                MarkupView(pdf: pdf, index: index) { image in
                    applyOverlay(at: index) { ctx, size in
                        image.draw(in: CGRect(origin: .zero, size: size))
                        _ = ctx
                    }
                }
            }
        case .redact(let index):
            if let pdf = loadPDF(), pdf.page(at: index) != nil {
                RedactView(pdf: pdf, index: index) { rects in
                    applyOverlay(at: index, redactions: rects) { ctx, _ in
                        ctx.setFillColor(UIColor.black.cgColor)
                        ctx.fill(rects)
                    }
                }
            }
        case .signatures:
            SignaturePickerView { image in
                startPlacing(hint: "Tap where the signature should go") { index, point in
                    placeSignature(image, page: index, at: point)
                }
            }
        case .addText:
            AddTextSheet { text, size in
                startPlacing(hint: "Tap where the text should go") { index, point in
                    addText(text, size: size, page: index, at: point)
                }
            }
        case .pages:
            PageOrganizerView(document: document)
        case .contact(let contact):
            NewContactView(contact: contact) { self.sheet = nil }
                .ignoresSafeArea()
        }
    }

    // MARK: - Acties

    private func tryUnlock() {
        guard let data = document.pdfData, let doc = PDFDocument(data: data) else { return }
        if doc.unlock(withPassword: passwordInput) {
            viewPassword = passwordInput
            wrongPassword = false
        } else {
            wrongPassword = true
        }
    }

    /// Houdt het PDFDocument vast zolang een pagina gebruikt wordt (PDFPage verwijst zwak naar zijn document).
    private func loadPDF() -> PDFDocument? {
        guard let data = document.pdfData else { return nil }
        return PDFDocument(data: data)
    }

    private func save(_ data: Data?) {
        guard let data else { return }
        document.replacePDF(data)
        try? context.save()
        saved.toggle()
    }

    private func applyOverlay(at index: Int, redactions: [CGRect] = [], draw: @escaping (CGContext, CGSize) -> Void) {
        guard let data = document.pdfData else { return }
        isWorking = true
        Task { @MainActor in
            let result = PDFTools.rebuildPage(data, at: index, removingTextIn: redactions, overlay: draw)
            if !redactions.isEmpty, let result, let info = PDFTools.info(for: result) {
                // Zwartgemaakte tekst ook uit de zoektekst halen.
                document.replacePDF(result, ocrText: info.text)
                try? context.save()
                saved.toggle()
            } else {
                save(result)
            }
            isWorking = false
        }
    }

    private func startPlacing(hint: LocalizedStringKey, handler: @escaping (Int, CGPoint) -> Void) {
        placingHint = hint
        pdf.placement = { index, point in
            placingHint = nil
            handler(index, point)
        }
    }

    /// Handtekening op de getikte plek (punt in PDF-coördinaten, oorsprong linksonder).
    private func placeSignature(_ image: UIImage, page index: Int, at point: CGPoint) {
        guard let pdf = loadPDF(), let pdfPage = pdf.page(at: index) else { return }
        let bounds = pdfPage.bounds(for: .mediaBox)
        let width = bounds.width * 0.35
        let height = width * image.size.height / max(image.size.width, 1)
        let topLeftY = bounds.maxY - point.y
        let rect = CGRect(x: point.x - bounds.minX - width / 2, y: topLeftY - height / 2, width: width, height: height)
        applyOverlay(at: index) { _, _ in
            image.draw(in: rect)
        }
    }

    /// Tekst als PDF-annotatie (blijft bewerkbaar in andere PDF-apps).
    private func addText(_ text: String, size: CGFloat, page index: Int, at point: CGPoint) {
        guard let data = document.pdfData, let doc = PDFDocument(data: data), let page = doc.page(at: index) else { return }
        let font = UIFont.systemFont(ofSize: size)
        let lines = text.components(separatedBy: .newlines)
        let longest = lines.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 100
        let height = CGFloat(lines.count) * font.lineHeight + 8
        let rect = CGRect(x: point.x, y: point.y - height, width: longest + 12, height: height)
        let annotation = PDFAnnotation(bounds: rect, forType: .freeText, withProperties: nil)
        annotation.contents = text
        annotation.font = font
        annotation.fontColor = .black
        annotation.color = .clear
        let border = PDFBorder()
        border.lineWidth = 0
        annotation.border = border
        page.addAnnotation(annotation)
        save(doc.dataRepresentation())
    }

    private func highlightSelection() {
        guard let view = pdf.pdfView, let selection = view.currentSelection, let doc = view.document else { return }
        for line in selection.selectionsByLine() {
            for page in line.pages {
                let annotation = PDFAnnotation(bounds: line.bounds(for: page), forType: .highlight, withProperties: nil)
                annotation.color = UIColor.systemYellow.withAlphaComponent(0.5)
                page.addAnnotation(annotation)
            }
        }
        view.clearSelection()
        save(doc.dataRepresentation())
    }

    private func rotateCurrentPage() {
        guard let data = document.pdfData else { return }
        save(PDFTools.rotate(data, pageIndex: pdf.currentPageIndex))
    }

    private func recognizeText() async {
        guard let data = document.pdfData else { return }
        isWorking = true
        defer { isWorking = false }
        let level = CompressionLevel(rawValue: UserDefaults.standard.string(forKey: StorageKey.compression) ?? "") ?? .medium
        if let result = await PDFTools.addTextLayer(data, level: level) {
            document.replacePDF(result.data, ocrText: result.text)
            try? context.save()
            saved.toggle()
        }
    }
}

// MARK: - Tekst bekijken, kopiëren, voorlezen

struct TextSheet: View {
    let text: String
    let title: String
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var speech = SpeechService.shared
    @State private var copied = false

    var body: some View {
        NavigationStack {
            Group {
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ContentUnavailableView("No text found", systemImage: "text.magnifyingglass",
                                           description: Text("Use “Recognize text (OCR)” in the edit menu."))
                } else {
                    ScrollView {
                        Text(verbatim: text)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                    }
                }
            }
            .navigationTitle("Text")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { speech.stop(); dismiss() } }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button {
                        UIPasteboard.general.string = text
                        copied.toggle()
                    } label: { Label("Copy", systemImage: "doc.on.doc") }
                    Spacer()
                    Button {
                        if speech.isSpeaking { speech.stop() } else { speech.speak(text) }
                    } label: {
                        Label(speech.isSpeaking ? LocalizedStringKey("Stop reading") : LocalizedStringKey("Read aloud"),
                              systemImage: speech.isSpeaking ? "stop.circle" : "speaker.wave.2")
                    }
                    Spacer()
                    ShareLink(item: text, subject: Text(verbatim: title)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .sensoryFeedback(.success, trigger: copied)
        }
    }
}

struct AddTextSheet: View {
    var onAdd: (String, CGFloat) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var size: CGFloat = 14

    var body: some View {
        NavigationStack {
            Form {
                TextField("Text", text: $text, axis: .vertical)
                    .lineLimit(3...8)
                HStack {
                    Text("Size")
                    Slider(value: $size, in: 8...36, step: 1)
                    Text(verbatim: "\(Int(size))").monospacedDigit().frame(width: 30)
                }
                Text(verbatim: text.isEmpty ? "Aa" : text)
                    .font(.system(size: size))
            }
            .navigationTitle("Add text")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Place") {
                        onAdd(text, size)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
