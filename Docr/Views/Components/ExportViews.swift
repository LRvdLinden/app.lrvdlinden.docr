import SwiftData
import SwiftUI

/// Delen/exporteren met keuze voor formaat en compressie, met de geschatte grootte vooraf.
struct ExportSheet: View {
    let document: ScanDocument
    @Environment(\.dismiss) private var dismiss
    @AppStorage(StorageKey.compression) private var defaultLevel: CompressionLevel = .medium

    @State private var format: ExportFormat = .pdf
    @State private var compress = false
    @State private var level: CompressionLevel = .medium
    @State private var sizes: [CompressionLevel: Int] = [:]
    @State private var isWorking = false
    @State private var errorText: String?
    @State private var shareItems: ShareItems?
    @State private var saveItems: ShareItems?

    struct ShareItems: Identifiable {
        let id = UUID()
        let urls: [URL]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Format") {
                    Picker("Format", selection: $format) {
                        ForEach(ExportFormat.allCases) { f in
                            Label(f.title, systemImage: f.symbol).tag(f)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }

                if format == .pdf && !document.isPasswordProtected {
                    Section {
                        Toggle("Make file smaller", isOn: $compress)
                        if compress {
                            Picker("Quality", selection: $level) {
                                ForEach(CompressionLevel.allCases) { l in
                                    HStack {
                                        Text(l.title)
                                        Spacer()
                                        if let size = sizes[l] {
                                            Text(verbatim: ByteCountFormatter.fileSize(size)).foregroundStyle(.secondary)
                                        }
                                    }
                                    .tag(l)
                                }
                            }
                            .pickerStyle(.inline)
                        }
                    } header: {
                        Text("File size")
                    } footer: {
                        Text("Current size: \(ByteCountFormatter.fileSize(document.fileSize))")
                    }
                }

                if let errorText {
                    Section { Label { Text(verbatim: errorText) } icon: { Image(systemName: "exclamationmark.triangle") }.foregroundStyle(.red) }
                }

                Section {
                    Button {
                        run { shareItems = ShareItems(urls: $0) }
                    } label: {
                        Label("Share…", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        run { saveItems = ShareItems(urls: $0) }
                    } label: {
                        Label("Save to Files", systemImage: "folder")
                    }
                }
                .disabled(isWorking)
            }
            .overlay { if isWorking { ProgressView().controlSize(.large) } }
            .navigationTitle("Share")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
            .sheet(item: $shareItems) { items in
                ActivityView(items: items.urls).ignoresSafeArea()
            }
            .sheet(item: $saveItems) { items in
                FileExportPicker(urls: items.urls).ignoresSafeArea()
            }
            .onAppear { level = defaultLevel }
            .task(id: compress) {
                guard compress, sizes.isEmpty, let data = document.pdfData else { return }
                let result = await Task.detached(priority: .userInitiated) { ExportService.estimatedSizes(for: data) }.value
                sizes = result
            }
        }
    }

    private func run(_ completion: @escaping ([URL]) -> Void) {
        isWorking = true
        errorText = nil
        let doc = document
        let fmt = format
        let lvl: CompressionLevel? = (format == .pdf && compress) ? level : nil
        Task { @MainActor in
            defer { isWorking = false }
            do {
                let urls = try ExportService.export(doc, as: fmt, level: lvl)
                completion(urls)
            } catch {
                errorText = error.localizedDescription
            }
        }
    }
}

/// Voert een workflow uit op een document (mail, map, delen, bewaren in Bestanden).
struct WorkflowRunnerModifier: ViewModifier {
    @EnvironmentObject private var router: Router
    @Environment(\.modelContext) private var context

    @State private var mail: MailPayload?
    @State private var share: ExportSheet.ShareItems?
    @State private var save: ExportSheet.ShareItems?
    @State private var message: String?

    struct MailPayload: Identifiable {
        let id = UUID()
        let recipients: [String]
        let subject: String
        let urls: [URL]
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: router.workflowRequest?.id) { _, _ in
                guard let request = router.workflowRequest else { return }
                router.workflowRequest = nil
                // Even wachten tot een sluitende scanflow weg is, anders kan het sheet niet openen.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(700))
                    run(request)
                }
            }
            .sheet(item: $mail) { payload in
                MailView(recipients: payload.recipients, subject: payload.subject, attachments: payload.urls)
                    .ignoresSafeArea()
            }
            .sheet(item: $share) { items in ActivityView(items: items.urls).ignoresSafeArea() }
            .sheet(item: $save) { items in FileExportPicker(urls: items.urls).ignoresSafeArea() }
            .alert("Workflow", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(verbatim: message ?? "")
            }
    }

    private func run(_ request: WorkflowRequest) {
        let workflowID = request.workflowID
        let documentID = request.documentID
        guard let workflow = try? context.fetch(FetchDescriptor<Workflow>(predicate: #Predicate<Workflow> { $0.id == workflowID })).first,
              let document = try? context.fetch(FetchDescriptor<ScanDocument>(predicate: #Predicate<ScanDocument> { $0.id == documentID })).first
        else { return }
        switch workflow.action {
        case .moveToFolder:
            let folderID = workflow.folderID
            let folders = (try? context.fetch(FetchDescriptor<DocFolder>())) ?? []
            document.folder = folders.first { $0.id == folderID }
            document.updatedAt = .now
            try? context.save()
            message = String(localized: "Moved to \(document.folder?.name ?? String(localized: "No folder")).")
        case .email, .share, .saveToFiles:
            do {
                let urls = try ExportService.export(document, as: workflow.format)
                switch workflow.action {
                case .email:
                    let recipients = workflow.recipient.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                    if MailView.canSend {
                        mail = MailPayload(recipients: recipients, subject: document.title, urls: urls)
                    } else {
                        share = ExportSheet.ShareItems(urls: urls)
                    }
                case .saveToFiles:
                    save = ExportSheet.ShareItems(urls: urls)
                default:
                    share = ExportSheet.ShareItems(urls: urls)
                }
            } catch {
                message = error.localizedDescription
            }
        }
    }
}

extension View {
    func workflowRunner() -> some View { modifier(WorkflowRunnerModifier()) }
}
