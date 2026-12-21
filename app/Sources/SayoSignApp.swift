import SwiftUI
import UniformTypeIdentifiers

struct SayoSignApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var state = AppState.shared
    @StateObject private var certImport = CertificateImportCoordinator.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(state)
                .environmentObject(certImport)
                .tint(.accentColor)
                .preferredColorScheme(state.settings.appearance == 1 ? .light : state.settings.appearance == 2 ? .dark : nil)
                .onOpenURL { state.handleOpen($0) }
        }
    }
}

struct RootView: View {
    @EnvironmentObject var state: AppState
    @EnvironmentObject var certImport: CertificateImportCoordinator
    @Environment(\.scenePhase) var phase

    var body: some View {
        ZStack(alignment: .top) {
            tabs
            if let t = state.toast {
                ToastView(text: t)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .padding(.top, 8)
                    .onTapGesture { state.toast = nil }
                    .zIndex(10)
            }
            if let b = state.busy {
                HStack(spacing: 10) {
                    ProgressView()
                    Text(b).font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .glassy()
                .padding(.top, 8)
                .zIndex(9)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: state.toast)
        .sheet(isPresented: $certImport.presented) {
            ImportCertificateView(prefillP12: certImport.p12, prefillProfile: certImport.profile)
                .environmentObject(state)
        }
        .sheet(item: $state.accountPage) { page in
            AccountView(start: page).environmentObject(state)
        }
        .sheet(item: $state.pendingSign) { app in
            SignView(app: app).environmentObject(state)
        }
        .onChange(of: phase) { p in
            if p == .active { Task { await state.processPendingDownloads(); await state.scanInbox(); await state.autoRefreshTweaks() } }
            if p == .background { BackgroundRefresh.schedule() }
        }
        .task {
            await state.addDefaultSourceOnFirstLaunch()
            if Diagnostics.enabled { await Diagnostics.run(state) }
            await state.processPendingDownloads()
            await state.scanInbox()
            await state.autoRefreshTweaks()
            if state.certificates.contains(where: { $0.ocspChecked == nil || $0.ocspChecked! < Date().addingTimeInterval(-3600) }) {
                await state.refreshAllOCSP()
            }
        }
    }
}

extension RootView {
    /// Apps, Library and Search, as the App Store's tab bar (Search as its own button on iOS 18+).
    @ViewBuilder var tabs: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $state.tab) {
                Tab(L("Apps"), systemImage: "square.stack.3d.up.fill", value: 0) { StoreView() }
                Tab(L("Library"), systemImage: "square.grid.2x2.fill", value: 1) { LibraryView() }
                    .badge(state.downloads.count)
                Tab(value: 2, role: .search) { SearchView() }
            }
            .minimizingTabBar()
        } else {
            TabView(selection: $state.tab) {
                StoreView()
                    .tabItem { Label(L("Apps"), systemImage: "square.stack.3d.up.fill") }
                    .tag(0)
                LibraryView()
                    .tabItem { Label(L("Library"), systemImage: "square.grid.2x2.fill") }
                    .badge(state.downloads.count)
                    .tag(1)
                SearchView()
                    .tabItem { Label(L("Search"), systemImage: "magnifyingglass") }
                    .tag(2)
            }
        }
    }
}

extension UTType {
    static let ipa = UTType(filenameExtension: "ipa") ?? .data
    static let tipa = UTType(filenameExtension: "tipa") ?? .data
    static let p12 = UTType(filenameExtension: "p12") ?? .data
    static let mobileprovision = UTType(filenameExtension: "mobileprovision") ?? .data
    static let deb = UTType(filenameExtension: "deb") ?? .data
    static let dylib = UTType(filenameExtension: "dylib") ?? .data
}
