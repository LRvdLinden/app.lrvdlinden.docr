import SwiftData
import SwiftUI

enum DocumentSort: String, CaseIterable, Identifiable {
    case updated, created, name, size

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .updated: "Last modified"
        case .created: "Date created"
        case .name: "Name"
        case .size: "File size"
        }
    }
}

enum DocumentFilter: Hashable {
    case all, favorites, reminders, kind(DocKind), tag(String)
}

struct DocumentsView: View {
    @EnvironmentObject private var router: Router

    var body: some View {
        NavigationStack(path: $router.documentsPath) {
            DocumentListContent(folder: nil, title: "Documents")
                .navigationDestination(for: UUID.self) { id in
                    DocumentDestination(id: id)
                }
        }
    }
}

/// Zoekt het document bij een id (navigatie, meldingen, deep links).
struct DocumentDestination: View {
    @Query private var matches: [ScanDocument]

    init(id: UUID) {
        let target = id
        _matches = Query(filter: #Predicate<ScanDocument> { $0.id == target })
    }

    var body: some View {
        if let document = matches.first {
            DocumentDetailView(document: document)
        } else {
            ContentUnavailableView("Document not found", systemImage: "doc.questionmark",
                                   description: Text("It may have been deleted or is still syncing with iCloud."))
        }
    }
}

/// Lijst met zoeken, filters, sorteren en meervoudige selectie.
/// `folder == nil` toont alle documenten.
struct DocumentListContent: View {
    let folder: DocFolder?
    let title: LocalizedStringKey

    @EnvironmentObject private var router: Router
    @Environment(\.modelContext) private var context
    @Query(sort: \ScanDocument.updatedAt, order: .reverse) private var allDocuments: [ScanDocument]
    @AppStorage(StorageKey.sort) private var sort: DocumentSort = .updated

    @State private var search = ""
    @State private var filter: DocumentFilter = .all
    @State private var editMode: EditMode = .inactive
    @State private var selection = Set<UUID>()
    @State private var renaming: ScanDocument?
    @State private var moving: ScanDocument?
    @State private var sharing: ScanDocument?
    @State private var confirmDelete: [ScanDocument] = []
    @State private var isMovingSelection = false

    private var scoped: [ScanDocument] {
        guard let folder else { return allDocuments }
        return allDocuments.filter { $0.folder?.id == folder.id }
    }

    private var allTags: [String] {
        Array(Set(scoped.flatMap(\.tags))).sorted()
    }

    private var visible: [ScanDocument] {
        var docs = scoped.filter { $0.matches(search) }
        switch filter {
        case .all: break
        case .favorites: docs = docs.filter(\.isFavorite)
        case .reminders: docs = docs.filter { $0.reminderDate != nil }
        case .kind(let k): docs = docs.filter { $0.kind == k }
        case .tag(let t): docs = docs.filter { $0.tags.contains(t) }
        }
        switch sort {
        case .updated: docs.sort { $0.updatedAt > $1.updatedAt }
        case .created: docs.sort { $0.createdAt > $1.createdAt }
        case .name: docs.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .size: docs.sort { $0.fileSize > $1.fileSize }
        }
        return docs
    }

    private var selectedDocuments: [ScanDocument] {
        visible.filter { selection.contains($0.id) }
    }

    var body: some View {
        Group {
            if scoped.isEmpty {
                ContentUnavailableView {
                    Label("No documents yet", systemImage: "doc.viewfinder")
                } description: {
                    Text("Tap the scan button to scan your first document, or hold it to import photos and files.")
                }
            } else {
                list
            }
        }
        .navigationTitle(title)
        .searchable(text: $search, prompt: Text("Search titles, text and tags"))
        .toolbar { toolbar }
        .environment(\.editMode, $editMode)
        .overlay(alignment: .bottomTrailing) {
            if !editMode.isEditing { ScanButton(folder: folder) }
        }
        .safeAreaInset(edge: .bottom) {
            if editMode.isEditing { selectionBar }
        }
        .sheet(item: $renaming) { RenameSheet(document: $0) }
        .sheet(item: $moving) { FolderPickerSheet(document: $0) }
        .sheet(item: $sharing) { ExportSheet(document: $0) }
        .sheet(isPresented: $isMovingSelection) {
            BulkFolderPicker(documents: selectedDocuments) { editMode = .inactive; selection = [] }
        }
        .confirmationDialog("Delete documents?", isPresented: Binding(
            get: { !confirmDelete.isEmpty }, set: { if !$0 { confirmDelete = [] } }
        ), titleVisibility: .visible) {
            Button("Delete \(confirmDelete.count) documents", role: .destructive) {
                Library.delete(confirmDelete, in: context)
                confirmDelete = []
                selection = []
                editMode = .inactive
            }
        } message: {
            Text("This also removes them from your other devices. This cannot be undone.")
        }
        .sensoryFeedback(.selection, trigger: filter)
    }

    private var list: some View {
        // Alleen een selectie-binding in de selecteermodus; anders opent een tik het document niet
        // maar selecteert hij de rij.
        List(selection: editMode.isEditing ? $selection : nil) {
            if !allTags.isEmpty || filter != .all {
                filterChips
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            if visible.isEmpty {
                ContentUnavailableView.search(text: search)
                    .listRowBackground(Color.clear)
            }
            ForEach(visible) { doc in
                NavigationLink(value: doc.id) {
                    DocumentRow(document: doc)
                }
                .tag(doc.id)
                .swipeActions(edge: .leading) {
                    Button {
                        doc.isFavorite.toggle()
                        try? context.save()
                    } label: {
                        Label(doc.isFavorite ? LocalizedStringKey("Remove from favorites") : LocalizedStringKey("Favorite"),
                              systemImage: doc.isFavorite ? "star.slash" : "star")
                    }
                    .tint(.yellow)
                }
                .swipeActions(edge: .trailing) {
                    Button(role: .destructive) { confirmDelete = [doc] } label: { Label("Delete", systemImage: "trash") }
                    Button { sharing = doc } label: { Label("Share", systemImage: "square.and.arrow.up") }
                        .tint(Theme.accent)
                }
                .contextMenu { contextMenu(for: doc) }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip("All", isOn: filter == .all) { filter = .all }
                chip("Favorites", isOn: filter == .favorites) { filter = .favorites }
                chip("Reminders", isOn: filter == .reminders) { filter = .reminders }
                ForEach(DocKind.allCases) { kind in
                    if scoped.contains(where: { $0.kind == kind }) {
                        chip(kind.title, isOn: filter == .kind(kind)) { filter = .kind(kind) }
                    }
                }
                ForEach(allTags, id: \.self) { tag in
                    Button { filter = .tag(tag) } label: { TagChip(text: tag, selected: filter == .tag(tag)) }
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private func chip(_ title: LocalizedStringKey, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isOn ? Theme.accent : Theme.card, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.line, lineWidth: isOn ? 0 : 1))
                .foregroundStyle(isOn ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Picker("Sort by", selection: $sort) {
                    ForEach(DocumentSort.allCases) { Text($0.title).tag($0) }
                }
                Divider()
                Button {
                    withAnimation { editMode = editMode.isEditing ? .inactive : .active }
                    selection = []
                } label: {
                    Label("Select", systemImage: "checkmark.circle")
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .accessibilityLabel("More")
            }
        }
        if editMode.isEditing {
            ToolbarItem(placement: .topBarLeading) {
                Button("Done") {
                    withAnimation { editMode = .inactive }
                    selection = []
                }
            }
        }
    }

    private var selectionBar: some View {
        HStack {
            Button {
                if let merged = Library.merge(selectedDocuments, in: context) {
                    selection = []
                    editMode = .inactive
                    router.open(documentID: merged.id)
                }
            } label: {
                Label("Merge", systemImage: "rectangle.stack.badge.plus")
            }
            .disabled(selectedDocuments.count < 2)
            Spacer()
            Button { isMovingSelection = true } label: { Label("Move", systemImage: "folder") }
                .disabled(selectedDocuments.isEmpty)
            Spacer()
            Button(role: .destructive) { confirmDelete = selectedDocuments } label: { Label("Delete", systemImage: "trash") }
                .disabled(selectedDocuments.isEmpty)
        }
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    @ViewBuilder
    private func contextMenu(for doc: ScanDocument) -> some View {
        Button { renaming = doc } label: { Label("Rename", systemImage: "pencil") }
        Button { moving = doc } label: { Label("Move to folder", systemImage: "folder") }
        Button {
            doc.isFavorite.toggle()
            try? context.save()
        } label: {
            Label(doc.isFavorite ? LocalizedStringKey("Remove from favorites") : LocalizedStringKey("Favorite"), systemImage: "star")
        }
        Button { Library.duplicate(doc, in: context) } label: { Label("Duplicate", systemImage: "plus.square.on.square") }
        Button { sharing = doc } label: { Label("Share", systemImage: "square.and.arrow.up") }
        Divider()
        Button(role: .destructive) { confirmDelete = [doc] } label: { Label("Delete", systemImage: "trash") }
    }
}

struct BulkFolderPicker: View {
    let documents: [ScanDocument]
    var onDone: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \DocFolder.name) private var folders: [DocFolder]

    var body: some View {
        NavigationStack {
            List {
                Button { move(to: nil) } label: { Label("No folder", systemImage: "tray") }
                ForEach(folders) { folder in
                    Button { move(to: folder) } label: {
                        Label { Text(verbatim: folder.name) } icon: { Image(systemName: folder.symbol).foregroundStyle(folder.color) }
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

    private func move(to folder: DocFolder?) {
        for doc in documents {
            doc.folder = folder
            doc.updatedAt = .now
        }
        try? context.save()
        onDone()
        dismiss()
    }
}
