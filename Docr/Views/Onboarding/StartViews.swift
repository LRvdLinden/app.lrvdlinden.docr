import SwiftUI

/// Het Docr-icoon, natief getekend (zelfde ontwerp als het app-icoon).
struct DocrMark: View, Animatable {
    var size: CGFloat = 120
    /// 0...1: positie van de scanlijn (0,5 = midden, zoals het icoon).
    var scanProgress: CGFloat = 0.5
    var showBackground = true

    var animatableData: CGFloat {
        get { scanProgress }
        set { scanProgress = newValue }
    }

    var body: some View {
        Canvas { ctx, canvas in
            let s = canvas.width / 140
            func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                CGRect(x: x * s, y: y * s, width: w * s, height: h * s)
            }
            if showBackground {
                ctx.fill(Path(roundedRect: CGRect(origin: .zero, size: canvas), cornerRadius: 31 * s, style: .continuous),
                         with: .color(Color(red: 0xF1 / 255, green: 0xF2 / 255, blue: 0xF6 / 255)))
            }
            var page = Path()
            page.move(to: CGPoint(x: 40 * s, y: 24 * s))
            page.addLine(to: CGPoint(x: 82 * s, y: 24 * s))
            page.addLine(to: CGPoint(x: 100 * s, y: 42 * s))
            page.addLine(to: CGPoint(x: 100 * s, y: 116 * s))
            page.addLine(to: CGPoint(x: 40 * s, y: 116 * s))
            page.closeSubpath()
            ctx.fill(page, with: .color(Color(red: 0x27 / 255, green: 0x47 / 255, blue: 0xE8 / 255)))

            var fold = Path()
            fold.move(to: CGPoint(x: 82 * s, y: 24 * s))
            fold.addLine(to: CGPoint(x: 82 * s, y: 42 * s))
            fold.addLine(to: CGPoint(x: 100 * s, y: 42 * s))
            fold.closeSubpath()
            let light = Color(red: 0x8A / 255, green: 0x9D / 255, blue: 0xFF / 255)
            ctx.fill(fold, with: .color(light))

            ctx.fill(Path(roundedRect: r(50, 52, 34, 5), cornerRadius: 2.5 * s), with: .color(.white))
            ctx.fill(Path(roundedRect: r(50, 64, 40, 5), cornerRadius: 2.5 * s), with: .color(light))
            ctx.fill(Path(roundedRect: r(50, 88, 40, 5), cornerRadius: 2.5 * s), with: .color(light))
            ctx.fill(Path(roundedRect: r(50, 100, 26, 5), cornerRadius: 2.5 * s), with: .color(light))

            // Scanlijn: van boven (y 24) naar onder (y 116) over de pagina.
            let y = 24 + (116 - 24) * scanProgress - 3.5
            ctx.fill(Path(roundedRect: r(26, y, 88, 7), cornerRadius: 3.5 * s),
                     with: .color(Color(red: 0x12 / 255, green: 0x17 / 255, blue: 0x26 / 255)))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Korte splash (±0,9 s): de scanlijn schuift over de pagina.
struct SplashView: View {
    @State private var progress: CGFloat = 0

    var body: some View {
        ZStack {
            Color("LaunchBackground").ignoresSafeArea()
            DocrMark(size: 132, scanProgress: progress, showBackground: false)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.7)) { progress = 0.5 }
        }
    }
}

struct LockView: View {
    @EnvironmentObject private var lock: AppLock

    var body: some View {
        ZStack {
            Rectangle().fill(.regularMaterial).ignoresSafeArea()
            VStack(spacing: 20) {
                DocrMark(size: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                Text("Docr is locked")
                    .font(.title2.bold())
                if lock.isLocked {
                    Button {
                        Task { await lock.unlock() }
                    } label: {
                        Label("Unlock with \(AppLock.biometryName)", systemImage: "faceid")
                            .font(.headline)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
        }
    }
}

/// Welkomstschermen bij de eerste start.
struct OnboardingView: View {
    var onFinish: () -> Void
    @State private var page = 0

    private struct Page {
        let symbol: String
        let title: LocalizedStringKey
        let text: LocalizedStringKey
    }

    private let pages: [Page] = [
        Page(symbol: "doc.viewfinder", title: "Scan anything",
             text: "Documents, receipts, ID cards, business cards and whiteboards. Edges are found and straightened automatically."),
        Page(symbol: "text.viewfinder", title: "Searchable and editable",
             text: "Text is recognized on your device, also in Dutch. Search all scans, sign, fill in, highlight and black out."),
        Page(symbol: "lock.icloud", title: "Private and in sync",
             text: "Your documents stay yours: no account, synced through your own iCloud and locked with Face ID if you want."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip") { onFinish() }
                    .padding()
                    .opacity(page < pages.count - 1 ? 1 : 0)
            }
            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    VStack(spacing: 24) {
                        Spacer()
                        if i == 0 {
                            DocrMark(size: 140)
                                .clipShape(RoundedRectangle(cornerRadius: 31, style: .continuous))
                                .shadow(color: .black.opacity(0.08), radius: 12, y: 6)
                        } else {
                            Image(systemName: pages[i].symbol)
                                .font(.system(size: 76, weight: .regular))
                                .foregroundStyle(Theme.accent)
                                .frame(height: 140)
                        }
                        Text(pages[i].title)
                            .font(.largeTitle.bold())
                            .multilineTextAlignment(.center)
                        Text(pages[i].text)
                            .font(.title3)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                        Spacer()
                        Spacer()
                    }
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button {
                if page < pages.count - 1 {
                    withAnimation { page += 1 }
                } else {
                    onFinish()
                }
            } label: {
                Text(page < pages.count - 1 ? LocalizedStringKey("Next") : LocalizedStringKey("Get started"))
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
            .sensoryFeedback(.selection, trigger: page)
        }
        .interactiveDismissDisabled()
    }
}
