import SwiftData
import SwiftUI

struct RootView: View {
    @EnvironmentObject private var router: Router
    @EnvironmentObject private var lock: AppLock
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(StorageKey.onboardingDone) private var onboardingDone = false

    @State private var showSplash = true
    @State private var isImporting = false

    var body: some View {
        ZStack {
            MainTabView()
                .disabled(lock.isLocked)

            if isImporting {
                ProgressView("Importing…")
                    .padding(24)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

            // Inhoud verbergen in de app-wisselaar en wanneer vergrendeld.
            if lock.isLocked || (lock.isEnabled && scenePhase != .active) {
                LockView()
                    .transition(.opacity)
                    .zIndex(2)
            }

            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(3)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: lock.isLocked)
        .fullScreenCover(isPresented: Binding(
            get: { !onboardingDone && !showSplash },
            set: { if !$0 { onboardingDone = true } }
        )) {
            OnboardingView { onboardingDone = true }
        }
        .reviewPrompt(isCalm: !showSplash && onboardingDone && !lock.isLocked && router.isCalm)
        .task {
            AppDelegate.openDocument = { id in router.open(documentID: id) }
            if let pending = AppDelegate.pendingDocument {
                router.open(documentID: pending)
                AppDelegate.pendingDocument = nil
            }
            try? await Task.sleep(for: .milliseconds(950))
            withAnimation(.easeOut(duration: 0.3)) { showSplash = false }
            if lock.isLocked { await lock.unlock() }
            await Library.importInbox(into: context)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background:
                lock.lockIfNeeded()
                SpeechService.shared.stop()
            case .active:
                Task {
                    if lock.isLocked && !showSplash { await lock.unlock() }
                    await Library.importInbox(into: context)
                }
            default:
                break
            }
        }
        .onOpenURL { url in
            if router.handle(url) { return }
            guard url.isFileURL else { return }
            isImporting = true
            Task {
                let docs = await Library.importFiles([url], into: context)
                isImporting = false
                if let first = docs.first { router.open(documentID: first.id) }
            }
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject private var router: Router

    var body: some View {
        TabView(selection: $router.tab) {
            DocumentsView()
                .tabItem { Label("Documents", systemImage: "doc.on.doc") }
                .tag(Router.Tab.documents)
            FoldersView()
                .tabItem { Label("Folders", systemImage: "folder") }
                .tag(Router.Tab.folders)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(Router.Tab.settings)
        }
        .fullScreenCover(item: $router.scanMode) { mode in
            ScanFlowView(mode: mode)
        }
        .workflowRunner()
    }
}
