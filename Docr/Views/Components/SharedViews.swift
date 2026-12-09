import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

extension Router.ScanMode {
    var title: LocalizedStringKey {
        switch self {
        case .document: "Document"
        case .idCard: "ID card"
        case .businessCard: "Business card"
        case .whiteboard: "Whiteboard"
        case .receipt: "Receipt"
        case .book: "Book"
        }
    }

    var symbol: String { kind.symbol }

    var kind: DocKind {
        switch self {
        case .document: .document
        case .idCard: .idCard
        case .businessCard: .businessCard
        case .whiteboard: .whiteboard
        case .receipt: .receipt
        case .book: .book
        }
    }
}

struct ThumbnailView: View {
    let document: ScanDocument
    var width: CGFloat = 52

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Theme.accentSoft)
            if document.isPasswordProtected {
                Image(systemName: "lock.fill").foregroundStyle(Theme.accent)
            } else if let image = document.thumbnail {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: document.kind.symbol).foregroundStyle(Theme.accent)
            }
        }
        .frame(width: width, height: width * 1.3)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Theme.line, lineWidth: 0.5))
        .accessibilityHidden(true)
    }
}

/// Zwevende scanknop: tikken = document scannen, vasthouden = andere soorten en importeren.
struct ScanButton: View {
    @EnvironmentObject private var router: Router
    @Environment(\.modelContext) private var context
    var folder: DocFolder? = nil

    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showPhotos = false
    @State private var showFiles = false

    var body: some View {
        Menu {
            Section {
                ForEach([Router.ScanMode.document, .receipt, .idCard, .businessCard, .whiteboard, .book]) { mode in
                    Button { router.startScan(mode) } label: { Label(mode.title, systemImage: mode.symbol) }
                }
            }
            Section {
                Button { showPhotos = true } label: { Label("Import photos", systemImage: "photo.on.rectangle") }
                Button { showFiles = true } label: { Label("Import files", systemImage: "folder") }
            }
        } label: {
            Image(systemName: "doc.viewfinder")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 64, height: 64)
                .background(Theme.accent, in: Circle())
                .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
        } primaryAction: {
            router.startScan(.document)
        }
        .accessibilityLabel("Scan")
        .accessibilityHint("Hold for more options")
        .padding(20)
        .photosPicker(isPresented: $showPhotos, selection: $photoItems, maxSelectionCount: 30, matching: .images)
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            Task {
                var images: [UIImage] = []
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        images.append(image.normalized())
                    }
                }
                photoItems = []
                if !images.isEmpty { router.startScan(.document, images: images) }
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { result in
            guard case let .success(urls) = result else { return }
            Task {
                let docs = await Library.importFiles(urls, into: context, folder: folder)
                if docs.count == 1, let doc = docs.first { router.open(documentID: doc.id) }
            }
        }
    }
}

/// Kleine tag-chip.
struct TagChip: View {
    let text: String
    var selected = false

    var body: some View {
        Text(verbatim: "#\(text)")
            .font(.caption.weight(.medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(selected ? Theme.accent : Theme.accentSoft, in: Capsule())
            .foregroundStyle(selected ? Color.white : Theme.accent)
    }
}

struct DocumentRow: View {
    let document: ScanDocument

    var body: some View {
        HStack(spacing: 12) {
            ThumbnailView(document: document)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(verbatim: document.title)
                        .font(.headline)
                        .lineLimit(2)
                    if document.isFavorite {
                        Image(systemName: "star.fill").font(.caption).foregroundStyle(.yellow)
                            .accessibilityLabel("Favorite")
                    }
                }
                HStack(spacing: 6) {
                    Image(systemName: document.kind.symbol)
                    Text(document.updatedAt, format: .dateTime.day().month(.abbreviated).year())
                    Text(verbatim: "·")
                    Text("\(document.pageCount) pages")
                    if document.reminderDate != nil {
                        Image(systemName: "bell.fill").accessibilityLabel("Reminder")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if let folder = document.folder {
                    Label { Text(verbatim: folder.name) } icon: { Image(systemName: folder.symbol) }
                        .font(.caption)
                        .foregroundStyle(folder.color)
                }
                if !document.tags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(document.tags.prefix(3), id: \.self) { TagChip(text: $0) }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Sheets voor documenteigenschappen

struct FolderPickerSheet: View {
    let document: ScanDocument
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \DocFolder.name) private var folders: [DocFolder]
    @State private var newFolderName = ""

    var body: some View {
        NavigationStack {
            List {
                Button {
                    document.folder = nil
                    finish()
                } label: {
                    HStack {
                        Label("No folder", systemImage: "tray")
                        Spacer()
                        if document.folder == nil { Image(systemName: "checkmark") }
                    }
                }
                ForEach(folders) { folder in
                    Button {
                        document.folder = folder
                        finish()
                    } label: {
                        HStack {
                            Label { Text(verbatim: folder.name) } icon: {
                                Image(systemName: folder.symbol).foregroundStyle(folder.color)
                            }
                            Spacer()
                            if document.folder?.id == folder.id { Image(systemName: "checkmark") }
                        }
                    }
                }
                Section("New folder") {
                    HStack {
                        TextField("Name", text: $newFolderName)
                        Button("Add") {
                            let folder = DocFolder(name: newFolderName.trimmingCharacters(in: .whitespaces))
                            context.insert(folder)
                            document.folder = folder
                            finish()
                        }
                        .disabled(newFolderName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .foregroundStyle(.primary)
            .navigationTitle("Move to folder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private func finish() {
        document.updatedAt = .now
        try? context.save()
        dismiss()
    }
}

struct TagEditorSheet: View {
    let document: ScanDocument
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var allDocuments: [ScanDocument]
    @State private var tags: [String] = []
    @State private var newTag = ""

    private var suggestions: [String] {
        let all = Set(allDocuments.flatMap(\.tags))
        return all.subtracting(tags).sorted()
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("New tag", text: $newTag)
                            .textInputAutocapitalization(.never)
                            .onSubmit(addTag)
                        Button("Add", action: addTag)
                            .disabled(newTag.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                if !tags.isEmpty {
                    Section("Tags") {
                        ForEach(tags, id: \.self) { tag in
                            Text(verbatim: "#\(tag)")
                        }
                        .onDelete { tags.remove(atOffsets: $0) }
                    }
                }
                if !suggestions.isEmpty {
                    Section("Suggestions") {
                        ForEach(suggestions, id: \.self) { tag in
                            Button { tags.append(tag) } label: { Text(verbatim: "#\(tag)") }
                        }
                    }
                }
            }
            .navigationTitle("Tags")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        document.tags = tags
                        document.updatedAt = .now
                        try? context.save()
                        dismiss()
                    }
                }
            }
            .onAppear { tags = document.tags }
        }
    }

    private func addTag() {
        let tag = newTag.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: " ")
        guard !tag.isEmpty, !tags.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) else { return }
        tags.append(tag)
        newTag = ""
    }
}

struct ReminderSheet: View {
    let document: ScanDocument
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var date = Calendar.current.date(byAdding: .month, value: 1, to: .now) ?? .now
    @State private var note = ""
    @State private var denied = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("Date", selection: $date, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                    TextField("Note (e.g. passport expires)", text: $note, axis: .vertical)
                } footer: {
                    Text("Handy for expiry dates of ID cards, warranties and contracts.")
                }
                if document.reminderDate != nil {
                    Section {
                        Button("Remove reminder", role: .destructive) {
                            NotificationService.cancelReminder(for: document)
                            document.reminderDate = nil
                            document.reminderNote = ""
                            try? context.save()
                            dismiss()
                        }
                    }
                }
                if denied {
                    Section {
                        Label("Allow notifications for Docr in Settings to receive reminders.", systemImage: "bell.slash")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            if await NotificationService.scheduleReminder(for: document, at: date, note: note) {
                                document.reminderDate = date
                                document.reminderNote = note
                                try? context.save()
                                dismiss()
                            } else {
                                denied = true
                            }
                        }
                    }
                }
            }
            .onAppear {
                if let existing = document.reminderDate { date = existing }
                note = document.reminderNote
            }
        }
    }
}

struct PasswordSheet: View {
    let document: ScanDocument
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var password = ""
    @State private var repeatPassword = ""
    @State private var failed = false

    private var removing: Bool { document.isPasswordProtected }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Password", text: $password)
                    if !removing {
                        SecureField("Repeat password", text: $repeatPassword)
                    }
                } footer: {
                    if removing {
                        Text("Enter the password to remove the protection.")
                    } else {
                        Text("The PDF is encrypted. Without the password nobody can open it, not even Docr. Docr cannot recover a forgotten password.")
                    }
                }
                if failed {
                    Label(removing ? LocalizedStringKey("Wrong password.") : LocalizedStringKey("Could not protect the PDF."),
                          systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                }
            }
            .navigationTitle(removing ? LocalizedStringKey("Remove password") : LocalizedStringKey("Protect with password"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(removing ? LocalizedStringKey("Remove") : LocalizedStringKey("Protect")) { apply() }
                        .disabled(password.isEmpty || (!removing && password != repeatPassword))
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func apply() {
        guard let data = document.pdfData else { return }
        if removing {
            guard let open = PDFTools.decrypt(data, password: password) else { failed = true; return }
            document.replacePDF(open)
            document.isPasswordProtected = false
        } else {
            guard let locked = PDFTools.encrypt(data, password: password) else { failed = true; return }
            document.pdfData = locked
            document.isPasswordProtected = true
            document.updatedAt = .now
        }
        try? context.save()
        dismiss()
    }
}

struct RenameSheet: View {
    let document: ScanDocument
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var title = ""
    @State private var kind: DocKind = .document

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $title)
                Picker("Type", selection: $kind) {
                    ForEach(DocKind.allCases) { k in
                        Label(k.title, systemImage: k.symbol).tag(k)
                    }
                }
            }
            .navigationTitle("Rename")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        document.title = title.trimmingCharacters(in: .whitespaces)
                        document.kind = kind
                        document.updatedAt = .now
                        try? context.save()
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                title = document.title
                kind = document.kind
            }
        }
        .presentationDetents([.medium])
    }
}
