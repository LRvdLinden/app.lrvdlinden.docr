import PDFKit
import PencilKit
import SwiftData
import SwiftUI

// MARK: - Tekenen en markeren op een pagina

struct MarkupView: View {
    let pdf: PDFDocument
    let index: Int
    var onSave: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var canvas = PKCanvasView()
    @State private var canvasSize: CGSize = .zero
    @State private var pageImage: UIImage?

    private var page: PDFPage { pdf.page(at: index) ?? PDFPage() }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .secondarySystemBackground).ignoresSafeArea()
                if let pageImage {
                    ZStack {
                        Image(uiImage: pageImage).resizable()
                        CanvasView(canvas: $canvas)
                    }
                    .aspectRatio(PDFTools.displaySize(of: page), contentMode: .fit)
                    .background(GeometryReader { geo in
                        Color.clear
                            .onAppear { canvasSize = geo.size }
                            .onChange(of: geo.size) { _, size in canvasSize = size }
                    })
                    .padding()
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Draw and annotate")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarLeading) {
                    Button { canvas.undoManager?.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                        .accessibilityLabel("Undo")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let bounds = CGRect(origin: .zero, size: canvasSize)
                        let image = canvas.drawing.image(from: bounds, scale: 3)
                        if !canvas.drawing.strokes.isEmpty { onSave(image) }
                        dismiss()
                    }
                }
            }
            .task { pageImage = PDFTools.render(page, scale: 2) }
        }
        .interactiveDismissDisabled()
    }
}

// MARK: - Zwart maken (redactie)

struct RedactView: View {
    let pdf: PDFDocument
    let index: Int
    /// Vlakken in paginacoördinaten (punten, oorsprong linksboven).
    var onSave: ([CGRect]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var rects: [CGRect] = []
    @State private var current: CGRect?
    @State private var viewSize: CGSize = .zero
    @State private var pageImage: UIImage?

    private var page: PDFPage { pdf.page(at: index) ?? PDFPage() }
    private var pageSize: CGSize { PDFTools.displaySize(of: page) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("Drag over the parts you want to black out. The text underneath is removed permanently.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                if let pageImage {
                    ZStack(alignment: .topLeading) {
                        Image(uiImage: pageImage).resizable()
                        ForEach(Array(rects.enumerated()), id: \.offset) { _, r in
                            Rectangle().fill(.black).frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
                        }
                        if let current {
                            Rectangle().fill(.black.opacity(0.6))
                                .frame(width: current.width, height: current.height)
                                .offset(x: current.minX, y: current.minY)
                        }
                    }
                    .aspectRatio(pageSize, contentMode: .fit)
                    .background(GeometryReader { geo in
                        Color.clear
                            .onAppear { viewSize = geo.size }
                            .onChange(of: geo.size) { _, size in viewSize = size }
                    })
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 2)
                        .onChanged { value in
                            current = CGRect(x: min(value.startLocation.x, value.location.x),
                                             y: min(value.startLocation.y, value.location.y),
                                             width: abs(value.location.x - value.startLocation.x),
                                             height: abs(value.location.y - value.startLocation.y))
                        }
                        .onEnded { _ in
                            if let current, current.width > 4, current.height > 4 { rects.append(current) }
                            current = nil
                        })
                    .padding(.horizontal)
                } else {
                    ProgressView().frame(maxHeight: .infinity)
                }
                Spacer(minLength: 0)
            }
            .background(Color(uiColor: .secondarySystemBackground))
            .navigationTitle("Black out")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarLeading) {
                    Button { _ = rects.popLast() } label: { Image(systemName: "arrow.uturn.backward") }
                        .disabled(rects.isEmpty)
                        .accessibilityLabel("Undo")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        let scale = viewSize.width > 0 ? pageSize.width / viewSize.width : 1
                        let pageRects = rects.map {
                            CGRect(x: $0.minX * scale, y: $0.minY * scale, width: $0.width * scale, height: $0.height * scale)
                        }
                        onSave(pageRects)
                        dismiss()
                    }
                    .disabled(rects.isEmpty)
                }
            }
            .task { pageImage = PDFTools.render(page, scale: 2) }
        }
        .interactiveDismissDisabled()
    }
}

// MARK: - Handtekeningen

struct SignaturePickerView: View {
    var onPick: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var signatures = SignatureStore.all()
    @State private var drawing = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { drawing = true } label: { Label("New signature", systemImage: "plus") }
                }
                if !signatures.isEmpty {
                    Section("Saved signatures") {
                        ForEach(signatures) { sig in
                            Button {
                                if let image = sig.image {
                                    onPick(image)
                                    dismiss()
                                }
                            } label: {
                                if let image = sig.image {
                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(height: 60)
                                        .frame(maxWidth: .infinity)
                                        .padding(8)
                                        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                                }
                            }
                        }
                        .onDelete { offsets in
                            offsets.map { signatures[$0] }.forEach(SignatureStore.delete)
                            signatures = SignatureStore.all()
                        }
                    }
                }
            }
            .navigationTitle("Sign")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .sheet(isPresented: $drawing) {
                SignatureDrawView { image in
                    SignatureStore.save(image)
                    signatures = SignatureStore.all()
                }
            }
        }
    }
}

struct SignatureDrawView: View {
    var onSave: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var canvas = PKCanvasView()

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                ZStack(alignment: .bottom) {
                    Color.white
                    Rectangle().fill(Color.gray.opacity(0.4)).frame(height: 1).padding(.horizontal, 24).padding(.bottom, 50)
                    CanvasView(canvas: $canvas, showsToolPicker: false)
                }
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.line))
                .padding()
                Text("Sign with your finger or Apple Pencil.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .navigationTitle("New signature")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Clear") { canvas.drawing = PKDrawing() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let drawing = canvas.drawing
                        guard !drawing.strokes.isEmpty else { return }
                        let rect = drawing.bounds.insetBy(dx: -8, dy: -8)
                        let image = drawing.image(from: rect, scale: 3)
                        onSave(image.withTintColor(.black, renderingMode: .alwaysOriginal))
                        dismiss()
                    }
                }
            }
            .onAppear {
                canvas.tool = PKInkingTool(.pen, color: .black, width: 3)
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Pagina's ordenen, draaien, verwijderen en splitsen

struct PageOrganizerView: View {
    @Bindable var document: ScanDocument
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    struct PageItem: Identifiable {
        let id = UUID()
        let originalIndex: Int
        var rotation: Int
        var image: UIImage
    }

    @State private var items: [PageItem] = []
    @State private var selection = Set<UUID>()
    @State private var editMode: EditMode = .active
    @State private var extracted = false

    var body: some View {
        NavigationStack {
            List(selection: $selection) {
                ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
                    HStack(spacing: 14) {
                        Image(uiImage: item.image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 60, height: 80)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.line))
                        Text("Page \(offset + 1)")
                        Spacer()
                        Button {
                            if let i = items.firstIndex(where: { $0.id == item.id }) {
                                items[i].rotation = (items[i].rotation + 90) % 360
                                items[i].image = items[i].image.rotated()
                            }
                        } label: {
                            Image(systemName: "rotate.right")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Rotate page")
                    }
                    .tag(item.id)
                }
                .onMove { items.move(fromOffsets: $0, toOffset: $1) }
                .onDelete { offsets in
                    guard items.count - offsets.count >= 1 else { return }
                    items.remove(atOffsets: offsets)
                }
            }
            .environment(\.editMode, $editMode)
            .navigationTitle("Pages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { saveChanges() }.disabled(items.isEmpty)
                }
                ToolbarItemGroup(placement: .bottomBar) {
                    Button(role: .destructive) {
                        if items.count > selection.count { items.removeAll { selection.contains($0.id) } }
                        selection = []
                    } label: { Label("Delete", systemImage: "trash") }
                        .disabled(selection.isEmpty || selection.count >= items.count)
                    Spacer()
                    Button { extractSelection() } label: { Label("New document from selection", systemImage: "doc.on.doc") }
                        .disabled(selection.isEmpty)
                }
            }
            .task { loadPages() }
            .sensoryFeedback(.success, trigger: extracted)
        }
    }

    private func loadPages() {
        guard items.isEmpty, let data = document.pdfData, let doc = PDFDocument(data: data) else { return }
        items = (0..<doc.pageCount).compactMap { i in
            guard let page = doc.page(at: i) else { return nil }
            return PageItem(originalIndex: i, rotation: 0, image: page.thumbnail(of: CGSize(width: 180, height: 240), for: .mediaBox))
        }
    }

    private func assemble(_ selected: [PageItem]) -> Data? {
        guard let data = document.pdfData, let doc = PDFDocument(data: data) else { return nil }
        let out = PDFDocument()
        for item in selected {
            guard let page = doc.page(at: item.originalIndex)?.copy() as? PDFPage else { continue }
            page.rotation = (page.rotation + item.rotation) % 360
            out.insert(page, at: out.pageCount)
        }
        return out.pageCount > 0 ? out.dataRepresentation() : nil
    }

    private func saveChanges() {
        if let data = assemble(items) {
            document.replacePDF(data)
            try? context.save()
        }
        dismiss()
    }

    private func extractSelection() {
        let selected = items.filter { selection.contains($0.id) }
        guard let data = assemble(selected) else { return }
        let text = PDFTools.info(for: data)?.text ?? ""
        Library.insertDocument(title: String(localized: "\(document.title) (part)"), kind: document.kind, pdf: data,
                               text: text, folder: document.folder, tags: document.tags, in: context)
        selection = []
        extracted.toggle()
    }
}
