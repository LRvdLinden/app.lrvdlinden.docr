import SwiftData
import SwiftUI

enum Links {
    static let privacy = URL(string: "https://docr.lrvdlinden.app/privacy")!
    static let support = URL(string: "https://docr.lrvdlinden.app/support")!
    static let donate = URL(string: "https://lrvdlinden.app/donate")!
}

struct SettingsView: View {
    @EnvironmentObject private var lock: AppLock
    @Environment(\.modelContext) private var context
    @Query private var documents: [ScanDocument]
    @Query(sort: \Workflow.name) private var workflows: [Workflow]

    @AppStorage(StorageKey.appearance) private var appearance: AppearanceSetting = .system
    @AppStorage(StorageKey.onboardingDone) private var onboardingDone = true
    @AppStorage(StorageKey.faceID) private var faceID = false
    @AppStorage(StorageKey.defaultFilter) private var defaultFilter: ScanFilter = .enhanced
    @AppStorage(StorageKey.dewrinkle) private var dewrinkle = true
    @AppStorage(StorageKey.naming) private var naming: NamingMode = .firstLine
    @AppStorage(StorageKey.compression) private var compression: CompressionLevel = .medium
    @AppStorage(StorageKey.defaultWorkflow) private var defaultWorkflow = ""

    @State private var showWhatsNew = false
    @State private var lockToggle = false

    private var iCloudAvailable: Bool { FileManager.default.ubiquityIdentityToken != nil }
    private var totalSize: Int { documents.reduce(0) { $0 + $1.fileSize } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Default filter", selection: $defaultFilter) {
                        ForEach(ScanFilter.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                    Toggle("Reduce wrinkles and shadows", isOn: $dewrinkle)
                    Picker("Automatic name", selection: $naming) {
                        ForEach(NamingMode.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("PDF quality", selection: $compression) {
                        ForEach(CompressionLevel.allCases) { Text($0.title).tag($0) }
                    }
                    Picker("After scanning", selection: $defaultWorkflow) {
                        Text("Do nothing").tag("")
                        ForEach(workflows) { wf in Text(verbatim: wf.name).tag(wf.id.uuidString) }
                    }
                    NavigationLink {
                        WorkflowsView()
                    } label: {
                        Label("Workflows", systemImage: "bolt.horizontal")
                    }
                } header: {
                    Text("Scanning")
                } footer: {
                    Text("Text is always recognized on your device. Nothing is uploaded.")
                }

                Section {
                    Toggle(isOn: $lockToggle) {
                        Label("Lock with \(AppLock.biometryName)", systemImage: "faceid")
                    }
                    .onChange(of: lockToggle) { _, newValue in
                        guard newValue != faceID else { return }
                        Task {
                            let ok = await lock.setEnabled(newValue)
                            if !ok { lockToggle = faceID }
                        }
                    }
                } header: {
                    Text("Security")
                } footer: {
                    Text("Docr asks for \(AppLock.biometryName) when you open the app and hides your documents in the app switcher.")
                }

                Section("Storage") {
                    LabeledContent("iCloud sync") {
                        Text(iCloudAvailable ? LocalizedStringKey("On") : LocalizedStringKey("Not signed in to iCloud"))
                    }
                    LabeledContent("Documents") { Text(verbatim: "\(documents.count)") }
                    LabeledContent("Space used") { Text(verbatim: ByteCountFormatter.fileSize(totalSize)) }
                }

                Section("Appearance") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(AppearanceSetting.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Link(destination: Links.privacy) { Label("Privacy policy", systemImage: "hand.raised") }
                    Link(destination: Links.support) { Label("Support", systemImage: "questionmark.circle") }
                    Button { showWhatsNew = true } label: { Label("What's new", systemImage: "sparkles") }
                    Link(destination: Links.donate) { Label("Support with a donation", systemImage: "heart") }
                    Button { onboardingDone = false } label: { Label("Show the welcome screen", systemImage: "hand.wave") }
                }

                Section {
                    MoreAppsCard()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } header: {
                    Text(verbatim: MoreAppsText.current.section)
                }

                Section {
                    AppInfoFooter()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showWhatsNew) { WhatsNewView() }
            .onAppear { lockToggle = faceID }
        }
    }
}

struct WhatsNewView: View {
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    private let items: [(String, LocalizedStringKey, LocalizedStringKey)] = [
        ("doc.viewfinder", "Scan everything", "Documents, receipts, ID cards, business cards, books and whiteboards with automatic edge detection."),
        ("text.viewfinder", "Text recognition", "Searchable PDFs, copy text, read aloud and export to Word."),
        ("signature", "Edit PDFs", "Sign, add text, draw, highlight, black out, merge, split and reorder pages."),
        ("lock.shield", "Private by design", "Face ID lock, password-protected PDFs and sync through your own iCloud."),
        ("bolt.horizontal", "Workflows", "Mail, file or share a scan with one tap."),
    ]

    var body: some View {
        NavigationStack {
            List {
                ForEach(items, id: \.0) { item in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: item.0)
                            .font(.title2)
                            .foregroundStyle(Theme.accent)
                            .frame(width: 36)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.1).font(.headline)
                            Text(item.2).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(Text("What's new in \(version)"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct WorkflowsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Workflow.name) private var workflows: [Workflow]
    @State private var editing: Workflow?
    @State private var creating = false

    var body: some View {
        List {
            if workflows.isEmpty {
                ContentUnavailableView("No workflows", systemImage: "bolt.horizontal",
                                       description: Text("A workflow mails, files or shares a document with one tap, for example all receipts to your bookkeeper."))
                    .listRowBackground(Color.clear)
            }
            ForEach(workflows) { wf in
                Button { editing = wf } label: {
                    Label {
                        VStack(alignment: .leading) {
                            Text(verbatim: wf.name)
                            Text(wf.action.title).font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: wf.action.symbol)
                    }
                }
                .foregroundStyle(.primary)
            }
            .onDelete { offsets in
                offsets.map { workflows[$0] }.forEach { context.delete($0) }
                try? context.save()
            }
        }
        .navigationTitle("Workflows")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { creating = true } label: { Image(systemName: "plus").accessibilityLabel("New workflow") }
            }
        }
        .sheet(isPresented: $creating) { WorkflowEditor(workflow: nil) }
        .sheet(item: $editing) { WorkflowEditor(workflow: $0) }
    }
}

struct WorkflowEditor: View {
    let workflow: Workflow?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \DocFolder.name) private var folders: [DocFolder]

    @State private var name = ""
    @State private var action: WorkflowAction = .email
    @State private var recipient = ""
    @State private var folderID: UUID?
    @State private var format: ExportFormat = .pdf

    private var isValid: Bool {
        let hasName = !name.trimmingCharacters(in: .whitespaces).isEmpty
        switch action {
        case .email: return hasName && recipient.contains("@")
        case .moveToFolder: return hasName && folderID != nil
        default: return hasName
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name (e.g. Receipts to bookkeeper)", text: $name)
                Picker("Action", selection: $action) {
                    ForEach(WorkflowAction.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }
                switch action {
                case .email:
                    TextField("Email addresses (comma-separated)", text: $recipient)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    formatPicker
                case .moveToFolder:
                    Picker("Folder", selection: $folderID) {
                        Text("Choose…").tag(UUID?.none)
                        ForEach(folders) { Text(verbatim: $0.name).tag(Optional($0.id)) }
                    }
                case .share, .saveToFiles:
                    formatPicker
                }
            }
            .navigationTitle(workflow == nil ? LocalizedStringKey("New workflow") : LocalizedStringKey("Edit workflow"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!isValid)
                }
            }
            .onAppear {
                guard let workflow else { return }
                name = workflow.name
                action = workflow.action
                recipient = workflow.recipient
                folderID = workflow.folderID
                format = workflow.format
            }
        }
    }

    private var formatPicker: some View {
        Picker("Format", selection: $format) {
            ForEach(ExportFormat.allCases) { Text($0.title).tag($0) }
        }
    }

    private func save() {
        let target = workflow ?? Workflow(name: name, action: action)
        target.name = name.trimmingCharacters(in: .whitespaces)
        target.action = action
        target.recipient = recipient
        target.folderID = folderID
        target.format = format
        if workflow == nil { context.insert(target) }
        try? context.save()
        dismiss()
    }
}
