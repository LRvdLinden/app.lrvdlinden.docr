import SwiftData
import SwiftUI

struct FoldersView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \DocFolder.name) private var folders: [DocFolder]
    @Query private var documents: [ScanDocument]
    @State private var editing: DocFolder?
    @State private var creating = false
    @State private var deleting: DocFolder?

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    smartTile(title: "All documents", symbol: "doc.on.doc", color: Theme.accent,
                              count: documents.count, destination: AnyView(DocumentListContent(folder: nil, title: "All documents")))
                    ForEach(folders) { folder in
                        NavigationLink {
                            DocumentListContent(folder: folder, title: LocalizedStringKey(folder.name))
                        } label: {
                            FolderTile(name: Text(verbatim: folder.name), symbol: folder.symbol,
                                       color: folder.color, count: folder.documentCount)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button { editing = folder } label: { Label("Edit", systemImage: "pencil") }
                            Button(role: .destructive) { deleting = folder } label: { Label("Delete", systemImage: "trash") }
                        }
                    }
                    Button { creating = true } label: {
                        VStack(spacing: 10) {
                            Image(systemName: "folder.badge.plus").font(.title)
                            Text("New folder").font(.headline)
                        }
                        .frame(maxWidth: .infinity, minHeight: 120)
                        .foregroundStyle(Theme.accent)
                        .background(RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Theme.accent.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Folders")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { creating = true } label: { Image(systemName: "plus").accessibilityLabel("New folder") }
                }
            }
            .navigationDestination(for: UUID.self) { DocumentDestination(id: $0) }
            .sheet(isPresented: $creating) { FolderEditor(folder: nil) }
            .sheet(item: $editing) { FolderEditor(folder: $0) }
            .confirmationDialog("Delete folder?", isPresented: Binding(
                get: { deleting != nil }, set: { if !$0 { deleting = nil } }
            ), titleVisibility: .visible) {
                Button("Delete folder", role: .destructive) {
                    if let deleting { context.delete(deleting) }
                    try? context.save()
                    deleting = nil
                }
            } message: {
                Text("The documents in this folder are kept.")
            }
        }
    }

    private func smartTile(title: LocalizedStringKey, symbol: String, color: Color, count: Int, destination: AnyView) -> some View {
        NavigationLink { destination } label: {
            FolderTile(name: Text(title), symbol: symbol, color: color, count: count)
        }
        .buttonStyle(.plain)
    }
}

struct FolderTile: View {
    let name: Text
    let symbol: String
    let color: Color
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(color, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            name
                .font(.headline)
                .lineLimit(2)
                .foregroundStyle(.primary)
            Text("\(count) documents")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
        .padding(14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Theme.line, lineWidth: 0.5))
    }
}

struct FolderEditor: View {
    let folder: DocFolder?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var colorHex = Theme.folderColors[0]
    @State private var symbol = Theme.folderSymbols[0]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                }
                Section("Color") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 36))], spacing: 12) {
                        ForEach(Theme.folderColors, id: \.self) { hex in
                            Circle()
                                .fill(Color(hex: hex) ?? Theme.accent)
                                .frame(width: 32, height: 32)
                                .overlay(Circle().strokeBorder(.primary, lineWidth: colorHex == hex ? 3 : 0))
                                .onTapGesture { colorHex = hex }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityLabel(Text(verbatim: "#\(hex)"))
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section("Icon") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 40))], spacing: 12) {
                        ForEach(Theme.folderSymbols, id: \.self) { s in
                            Image(systemName: s)
                                .font(.title3)
                                .frame(width: 40, height: 40)
                                .background(symbol == s ? (Color(hex: colorHex) ?? Theme.accent) : Color.clear,
                                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .foregroundStyle(symbol == s ? Color.white : Color.primary)
                                .onTapGesture { symbol = s }
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(folder == nil ? LocalizedStringKey("New folder") : LocalizedStringKey("Edit folder"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = name.trimmingCharacters(in: .whitespaces)
                        if let folder {
                            folder.name = trimmed
                            folder.colorHex = colorHex
                            folder.symbol = symbol
                        } else {
                            context.insert(DocFolder(name: trimmed, colorHex: colorHex, symbol: symbol))
                        }
                        try? context.save()
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                if let folder {
                    name = folder.name
                    colorHex = folder.colorHex
                    symbol = folder.symbol
                }
            }
        }
    }
}
