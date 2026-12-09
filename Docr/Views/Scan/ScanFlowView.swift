import Contacts
import PhotosUI
import SwiftData
import SwiftUI

/// Eén pagina tijdens het nakijken: origineel + uitsnede, draaiing en filter.
struct ReviewPage: Identifiable {
    let id = UUID()
    var original: UIImage
    var quad: ImageProcessor.Quad = .full
    var rotation = 0
    var filter: ScanFilter
    var processed: UIImage

    init(original: UIImage, filter: ScanFilter) {
        self.original = original
        self.filter = filter
        self.processed = original
    }
}

struct ScanFlowView: View {
    let mode: Router.ScanMode
    @EnvironmentObject private var router: Router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \DocFolder.name) private var folders: [DocFolder]
    @Query private var workflows: [Workflow]

    @AppStorage(StorageKey.defaultFilter) private var defaultFilter: ScanFilter = .enhanced
    @AppStorage(StorageKey.dewrinkle) private var dewrinkleDefault = true
    @AppStorage(StorageKey.naming) private var naming: NamingMode = .firstLine
    @AppStorage(StorageKey.compression) private var defaultLevel: CompressionLevel = .medium
    @AppStorage(StorageKey.defaultWorkflow) private var defaultWorkflowID = ""

    enum Phase { case camera, review, saving }

    @State private var phase: Phase = .camera
    @State private var pages: [ReviewPage] = []
    @State private var currentPage: UUID?
    @State private var title = ""
    @State private var kind: DocKind = .document
    @State private var folderID: UUID?
    @State private var level: CompressionLevel = .medium
    @State private var dewrinkle = true
    @State private var estimatedSize = 0
    @State private var progress = 0.0
    @State private var cropping: ReviewPage?
    @State private var addingMore = false
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var contactBox: ContactBox?
    @State private var started = false
    @State private var showDetails = false

    private var appendTarget: UUID? { router.appendTargetID }

    var body: some View {
        Group {
            switch phase {
            case .camera:
                cameraPhase
            case .review:
                reviewPhase
            case .saving:
                VStack(spacing: 16) {
                    ProgressView(value: progress)
                        .frame(maxWidth: 260)
                    Text("Recognizing text and creating PDF…")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear(perform: start)
        .sheet(item: $cropping) { page in
            CropView(page: page) { quad in
                if let i = pages.firstIndex(where: { $0.id == page.id }) {
                    pages[i].quad = quad
                    reprocess(i)
                }
            }
        }
        .fullScreenCover(isPresented: $addingMore) {
            DocumentCameraView { images in
                addingMore = false
                add(images)
            } onCancel: {
                addingMore = false
            }
            .ignoresSafeArea()
        }
        .sheet(item: $contactBox, onDismiss: close) { box in
            NewContactView(contact: box.contact) {
                contactBox = nil
            }
            .ignoresSafeArea()
        }
    }

    private struct ContactBox: Identifiable {
        let id = UUID()
        let contact: CNContact
    }

    // MARK: - Camera

    @ViewBuilder
    private var cameraPhase: some View {
        if DocumentCameraView.isSupported {
            DocumentCameraView { images in
                add(images)
            } onCancel: {
                if pages.isEmpty { close() } else { phase = .review }
            }
            .ignoresSafeArea()
        } else {
            NavigationStack {
                ContentUnavailableView {
                    Label("Camera not available", systemImage: "camera")
                } description: {
                    Text("Choose photos to turn them into a document.")
                } actions: {
                    PhotosPicker(selection: $photoItems, maxSelectionCount: 30, matching: .images) {
                        Text("Choose photos")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { close() } } }
            }
            .onChange(of: photoItems) { _, items in
                Task {
                    var images: [UIImage] = []
                    for item in items {
                        if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                            images.append(image.normalized())
                        }
                    }
                    photoItems = []
                    if !images.isEmpty { add(images, detectEdges: true) }
                }
            }
        }
    }

    // MARK: - Nakijken

    private var reviewPhase: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TabView(selection: $currentPage) {
                    ForEach(pages) { page in
                        Image(uiImage: page.processed)
                            .resizable()
                            .scaledToFit()
                            .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                            .padding(20)
                            .tag(Optional(page.id))
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: pages.count > 1 ? .always : .never))
                .indexViewStyle(.page(backgroundDisplayMode: .always))
                .background(Color(uiColor: .secondarySystemBackground))

                filterBar
                pageTools
            }
            .navigationTitle(Text("\(pages.count) pages"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { close() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }.bold().disabled(pages.isEmpty)
                }
            }
            .sheet(isPresented: $showDetails) { detailsSheet }
            .task(id: estimateKey) { await estimate() }
        }
    }

    private var currentIndex: Int? {
        pages.firstIndex { $0.id == currentPage }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(ScanFilter.allCases) { filter in
                    let isOn = currentIndex.map { pages[$0].filter == filter } ?? false
                    Button {
                        applyFilter(filter)
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: filter.symbol).font(.title3)
                            Text(filter.title).font(.caption2)
                        }
                        .frame(width: 78, height: 56)
                        .background(isOn ? Theme.accent : Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundStyle(isOn ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button { applyFilter(filter, toAll: true) } label: { Label("Apply to all pages", systemImage: "square.stack") }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(.bar)
    }

    private var pageTools: some View {
        HStack {
            toolButton("Crop", "crop") {
                if let i = currentIndex { cropping = pages[i] }
            }
            toolButton("Rotate", "rotate.right") {
                if let i = currentIndex {
                    pages[i].rotation = (pages[i].rotation + 90) % 360
                    reprocess(i)
                }
            }
            toolButton("Add", "plus.viewfinder") {
                if DocumentCameraView.isSupported { addingMore = true }
            }
            toolButton("Delete", "trash") {
                if let i = currentIndex {
                    pages.remove(at: i)
                    if pages.isEmpty { phase = .camera } else { currentPage = pages[min(i, pages.count - 1)].id }
                }
            }
            toolButton("Details", "slider.horizontal.3") { showDetails = true }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
        .background(.bar)
    }

    private func toolButton(_ title: LocalizedStringKey, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.title3)
                Text(title).font(.caption2)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.plain)
    }

    private var detailsSheet: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name (automatic when empty)", text: $title)
                    Picker("Type", selection: $kind) {
                        ForEach(DocKind.allCases) { k in Label(k.title, systemImage: k.symbol).tag(k) }
                    }
                    if appendTarget == nil {
                        Picker("Folder", selection: $folderID) {
                            Text("No folder").tag(UUID?.none)
                            ForEach(folders) { f in Text(verbatim: f.name).tag(Optional(f.id)) }
                        }
                    }
                }
                Section {
                    Toggle("Reduce wrinkles and shadows", isOn: $dewrinkle)
                        .onChange(of: dewrinkle) { _, _ in reprocessAll() }
                    Picker("Quality", selection: $level) {
                        ForEach(CompressionLevel.allCases) { Text($0.title).tag($0) }
                    }
                } footer: {
                    if estimatedSize > 0 {
                        Text("Estimated size: \(ByteCountFormatter.fileSize(estimatedSize))")
                    }
                }
            }
            .navigationTitle("Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showDetails = false } } }
        }
        .presentationDetents([.medium, .large])
    }

    // MARK: - Logica

    private func start() {
        guard !started else { return }
        started = true
        kind = mode.kind
        level = defaultLevel
        dewrinkle = dewrinkleDefault
        if !router.pendingImages.isEmpty {
            let images = router.pendingImages
            router.pendingImages = []
            add(images, detectEdges: true)
        }
    }

    private func filter(for kind: DocKind) -> ScanFilter {
        kind == .document ? defaultFilter : kind.defaultFilter
    }

    private func add(_ images: [UIImage], detectEdges: Bool = false) {
        guard !images.isEmpty else { return }
        var source = images
        if mode == .idCard {
            // Voor- en achterkant samen op één pagina.
            source = [ImageProcessor.composeIDCard(front: images[0], back: images.count > 1 ? images[1] : nil)]
        }
        let newPages = source.map { ReviewPage(original: $0, filter: filter(for: kind)) }
        let startIndex = pages.count
        pages.append(contentsOf: newPages)
        currentPage = newPages.first?.id ?? currentPage
        phase = .review
        Task {
            for offset in newPages.indices {
                let i = startIndex + offset
                guard pages.indices.contains(i) else { continue }
                if detectEdges, let quad = await ImageProcessor.detectQuad(in: pages[i].original) {
                    pages[i].quad = quad
                }
                reprocess(i)
            }
        }
    }

    private func applyFilter(_ filter: ScanFilter, toAll: Bool = false) {
        if toAll {
            for i in pages.indices { pages[i].filter = filter; reprocess(i) }
        } else if let i = currentIndex {
            pages[i].filter = filter
            reprocess(i)
        }
    }

    private func reprocessAll() {
        for i in pages.indices { reprocess(i) }
    }

    private func reprocess(_ index: Int) {
        guard pages.indices.contains(index) else { return }
        let page = pages[index]
        let wrinkles = dewrinkle
        Task {
            let output = await Task.detached(priority: .userInitiated) { () -> UIImage in
                var image = ImageProcessor.perspectiveCorrect(page.original, quad: page.quad)
                for _ in 0..<(page.rotation / 90) { image = image.rotated() }
                return ImageProcessor.apply(page.filter, to: image, dewrinkle: wrinkles)
            }.value
            if let i = pages.firstIndex(where: { $0.id == page.id }) {
                pages[i].processed = output
            }
        }
    }

    private var estimateKey: String {
        "\(level.rawValue)-\(pages.count)-\(pages.map(\.filter.rawValue).joined())"
    }

    private func estimate() async {
        let images = pages.map(\.processed)
        let lvl = level
        let size = await Task.detached(priority: .utility) {
            images.reduce(0) { $0 + (ImageProcessor.jpegData($1, level: lvl)?.count ?? 0) }
        }.value
        estimatedSize = size
    }

    private func save() async {
        phase = .saving
        progress = 0
        let images = pages.map(\.processed)
        let result = await Library.buildPDF(from: images, level: level, title: title.isEmpty ? nil : title) { p in
            progress = p
        }

        var savedDocument: ScanDocument?
        if let targetID = appendTarget,
           let target = try? context.fetch(FetchDescriptor<ScanDocument>(predicate: #Predicate<ScanDocument> { $0.id == targetID })).first,
           let existing = target.pdfData,
           let merged = PDFTools.append(existing, with: result.data) {
            target.replacePDF(merged, ocrText: [target.ocrText, result.text].filter { !$0.isEmpty }.joined(separator: "\n\n"))
            try? context.save()
            savedDocument = target
        } else {
            let name = title.trimmingCharacters(in: .whitespaces).isEmpty
                ? naming.suggestedName(ocrText: result.text, kind: kind)
                : title.trimmingCharacters(in: .whitespaces)
            let folder = folders.first { $0.id == folderID }
            savedDocument = Library.insertDocument(title: name, kind: kind, pdf: result.data, text: result.text,
                                                   folder: folder, in: context)
        }

        UINotificationFeedbackGenerator().notificationOccurred(.success)

        guard let doc = savedDocument else { close(); return }
        if appendTarget == nil,
           let wfID = UUID(uuidString: defaultWorkflowID),
           workflows.contains(where: { $0.id == wfID }) {
            router.workflowRequest = WorkflowRequest(workflowID: wfID, documentID: doc.id)
        }
        if kind == .businessCard {
            contactBox = ContactBox(contact: ContactParser.contact(from: result.text))
        } else {
            if appendTarget == nil { router.open(documentID: doc.id) }
            close()
        }
    }

    private func close() {
        router.appendTargetID = nil
        router.pendingImages = []
        router.scanMode = nil
        dismiss()
    }
}

// MARK: - Uitsnede aanpassen (vier hoeken)

struct CropView: View {
    let page: ReviewPage
    var onDone: (ImageProcessor.Quad) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var quad: ImageProcessor.Quad = .full
    @State private var size: CGSize = .zero
    @State private var detecting = false

    var body: some View {
        NavigationStack {
            VStack {
                ZStack {
                    Image(uiImage: page.original)
                        .resizable()
                        .scaledToFit()
                        .overlay(GeometryReader { geo in
                            let s = geo.size
                            ZStack {
                                Path { p in
                                    let pts = quad.points.map { CGPoint(x: $0.x * s.width, y: $0.y * s.height) }
                                    p.addLines(pts)
                                    p.closeSubpath()
                                }
                                .fill(Theme.accent.opacity(0.15))
                                Path { p in
                                    let pts = quad.points.map { CGPoint(x: $0.x * s.width, y: $0.y * s.height) }
                                    p.addLines(pts)
                                    p.closeSubpath()
                                }
                                .stroke(Theme.accent, lineWidth: 2)
                                ForEach(0..<4, id: \.self) { i in
                                    Circle()
                                        .fill(.white)
                                        .overlay(Circle().strokeBorder(Theme.accent, lineWidth: 3))
                                        .frame(width: 28, height: 28)
                                        .position(x: quad[i].x * s.width, y: quad[i].y * s.height)
                                        .gesture(DragGesture().onChanged { v in
                                            quad[i] = CGPoint(x: min(max(v.location.x / s.width, 0), 1),
                                                              y: min(max(v.location.y / s.height, 0), 1))
                                        })
                                        .accessibilityLabel("Corner \(i + 1)")
                                }
                            }
                        })
                }
                .padding(24)
                HStack {
                    Button { quad = .full } label: { Label("Full page", systemImage: "arrow.up.left.and.arrow.down.right") }
                    Spacer()
                    Button {
                        detecting = true
                        Task {
                            if let found = await ImageProcessor.detectQuad(in: page.original) { quad = found }
                            detecting = false
                        }
                    } label: {
                        Label("Detect edges", systemImage: "viewfinder")
                    }
                    .disabled(detecting)
                }
                .padding(.horizontal, 24)
                .padding(.bottom)
            }
            .background(Color(uiColor: .secondarySystemBackground))
            .navigationTitle("Crop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onDone(quad)
                        dismiss()
                    }
                }
            }
            .onAppear { quad = page.quad }
        }
        .interactiveDismissDisabled()
    }
}
