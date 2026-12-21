import SwiftUI

/// The «Приложения» tab: the App Store's Apps page built from the sources.
struct StoreView: View {
    @EnvironmentObject var state: AppState
    @State private var path = NavigationPath()

    /// Newest first by the sources' dates; apps without one keep their order at the end.
    var recent: [RepoApp] {
        let apps = state.storeApps
        let dated = apps.enumerated().sorted { a, b in
            switch (a.element.releaseDate, b.element.releaseDate) {
            case let (x?, y?): return x > y
            case (.some, nil): return true
            case (nil, .some): return false
            default: return a.offset < b.offset
            }
        }
        return dated.map { $0.element }
    }

    var featured: [RepoApp] {
        // Apps with screenshots or a colour look best as big cards.
        let rich = recent.filter { !$0.screenshots.isEmpty || Color(hex: $0.tint) != nil }
        return Array((rich.count >= 3 ? rich : recent).prefix(6))
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 30) {
                    if state.sources.isEmpty {
                        emptyStore
                    } else {
                        if !featured.isEmpty {
                            FeaturedCarousel(apps: featured)
                        }
                        if !recent.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                ShelfHeader(title: L("New & Updated"), subtitle: L("Fresh versions from your sources"), route: .recent)
                                AppShelf(apps: Array(recent.prefix(15)))
                            }
                        }
                        ForEach(state.sources) { s in
                            if !s.apps.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    ShelfHeader(title: s.name, subtitle: LF("%d apps", s.apps.count), route: .source(s.id))
                                    AppShelf(apps: Array(s.apps.prefix(12)))
                                }
                            }
                        }
                        if !state.storeTweaks.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                ShelfHeader(title: L("Tweaks"), subtitle: L("Added to apps when you sign them"))
                                TweakShelf(tweaks: Array(state.storeTweaks.prefix(12)))
                            }
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.bottom, 30)
            }
            .navigationTitle(L("Apps"))
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { AccountButton() } }
            .refreshable { await state.refreshSources() }
            .storeDestinations()
        }
    }

    var emptyStore: some View {
        VStack(spacing: 16) {
            EmptyState(title: L("No sources"), subtitle: L("Add an AltStore, SideStore, Feather or ESign repository to fill the store."))
            Button {
                Task { await state.addSource(AppState.defaultSource) }
            } label: {
                Text(L("Add fuckmmw.space")).font(.headline).padding(.horizontal, 24).padding(.vertical, 12)
                    .foregroundColor(.white).background(Capsule().fill(Color.accentColor))
            }
            Button(L("Other source…")) { state.openAccount(.sources) }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

extension View {
    /// Pages reachable from any store screen.
    func storeDestinations() -> some View {
        self
            .navigationDestination(for: RepoApp.self) { AppPageView(app: $0) }
            .navigationDestination(for: StoreRoute.self) { r in
                switch r {
                case .source(let id): SourceAppsView(sourceID: id)
                case .recent: AllAppsView(title: L("New & Updated"))
                case .versions(let app): VersionHistoryView(app: app)
                }
            }
    }
}

/// Big App Store cards: screenshot or colour, the app's name and a bar with its Get button.
struct FeaturedCarousel: View {
    let apps: [RepoApp]

    var body: some View {
        let width = max(280, UIScreen.main.bounds.width - 40)
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 12) {
                ForEach(apps) { app in
                    FeaturedCard(app: app).frame(width: width, height: width * 1.08)
                }
            }
            .storeScrollTargetLayout()
            .padding(.horizontal, 20)
        }
        .storePaging()
    }
}

struct FeaturedCard: View {
    @EnvironmentObject var state: AppState
    let app: RepoApp

    var tint: Color { Color(hex: app.tint) ?? Theme.coral }

    var body: some View {
        NavigationLink(value: app) {
            ZStack(alignment: .bottom) {
                background
                LinearGradient(colors: [.black.opacity(0.45), .clear, .clear, .black.opacity(0.35)],
                               startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 4) {
                    Text(kicker.uppercased()).font(.caption.weight(.bold)).foregroundColor(.white.opacity(0.8))
                    Text(app.name).font(.title.weight(.bold)).foregroundColor(.white).lineLimit(2)
                    if !app.subtitle.isEmpty {
                        Text(app.subtitle).font(.title3).foregroundColor(.white.opacity(0.85)).lineLimit(2)
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                bar
            }
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
        }
        .buttonStyle(.plain)
    }

    var kicker: String {
        if let d = app.releaseDate, Date().timeIntervalSince(d) < 14 * 86400 { return L("New update") }
        return state.sourceName(app.sourceID)
    }

    @ViewBuilder var background: some View {
        if let shot = app.screenshots.first, let u = URL(string: shot) {
            GeometryReader { g in
                AsyncImage(url: u) { p in
                    if let i = p.image {
                        i.resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                    } else {
                        tint
                    }
                }
            }
        } else {
            ZStack {
                LinearGradient(colors: [tint, tint.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing)
                AppIconView(image: nil, url: app.iconURL, size: 170)
                    .shadow(color: .black.opacity(0.25), radius: 20, y: 10)
                    .offset(y: -10)
            }
        }
    }

    var bar: some View {
        HStack(spacing: 12) {
            AppIconView(image: nil, url: app.iconURL, size: 48)
            VStack(alignment: .leading, spacing: 1) {
                Text(app.name).font(.subheadline.weight(.semibold)).foregroundColor(.white).lineLimit(1)
                Text(app.developer.isEmpty ? state.sourceName(app.sourceID) : app.developer)
                    .font(.caption).foregroundColor(.white.opacity(0.75)).lineLimit(1)
            }
            Spacer(minLength: 4)
            GetButton(app: app)
                .environment(\.colorScheme, .dark)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
    }
}

/// Tweaks in a paged shelf; each opens nothing, it is got right there.
struct TweakShelf: View {
    let tweaks: [RepoTweak]

    var body: some View {
        let width = max(260, UIScreen.main.bounds.width - 56)
        let columns = stride(from: 0, to: tweaks.count, by: 3).map { Array(tweaks[$0..<min($0 + 3, tweaks.count)]) }
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 16) {
                ForEach(Array(columns.enumerated()), id: \.offset) { _, column in
                    VStack(spacing: 0) {
                        ForEach(Array(column.enumerated()), id: \.element.id) { i, t in
                            StoreTweakRow(tweak: t, showDivider: i < column.count - 1)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(width: width)
                }
            }
            .storeScrollTargetLayout()
            .padding(.horizontal, 20)
        }
        .storePaging()
    }
}

struct StoreTweakRow: View {
    @EnvironmentObject var state: AppState
    let tweak: RepoTweak
    var showDivider = true
    @State private var working = false

    var body: some View {
        let inst = state.installed(tweak)
        let outdated = inst.map { $0.version != tweak.version || $0.downloadURL != tweak.downloadURL } ?? false
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                icon
                VStack(alignment: .leading, spacing: 2) {
                    Text(tweak.name).font(.body).lineLimit(1)
                    Text(targets).font(.subheadline).foregroundColor(.secondary).lineLimit(2)
                }
                Spacer(minLength: 0)
                if working {
                    ProgressRing(progress: 0.3).frame(width: 28, height: 28).frame(minWidth: 78)
                } else if inst != nil && !outdated {
                    Image(systemName: "checkmark.circle.fill").font(.title2).foregroundColor(.secondary).frame(minWidth: 78)
                } else {
                    Button {
                        working = true
                        Task { _ = await state.installTweak(tweak); working = false }
                    } label: {
                        Text(inst == nil ? L("GET") : L("UPDATE"))
                            .font(.subheadline.weight(.bold)).padding(.horizontal, 16).padding(.vertical, 6)
                            .frame(minWidth: 78)
                            .background(Capsule().fill(Color(.tertiarySystemFill)))
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.vertical, 8)
            if showDivider { Divider().padding(.leading, 74) }
        }
        .contextMenu {
            if let i = inst {
                Button { state.setAutoUpdate(i, !i.autoUpdate) } label: {
                    Label(i.autoUpdate ? L("Stop updating automatically") : L("Update automatically"),
                          systemImage: i.autoUpdate ? "pause.circle" : "arrow.triangle.2.circlepath")
                }
                Button(role: .destructive) { state.removeTweak(i) } label: { Label(L("Remove"), systemImage: "trash") }
            }
            Button { UIPasteboard.general.string = tweak.downloadURL } label: { Label(L("Copy link"), systemImage: "doc.on.doc") }
        }
    }

    @ViewBuilder var icon: some View {
        if tweak.iconURL.isEmpty {
            Image(systemName: tweak.downloadURL.lowercased().hasSuffix(".deb") ? "shippingbox.fill" : "puzzlepiece.extension.fill")
                .font(.title2).foregroundColor(.white)
                .frame(width: 62, height: 62)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.gradient))
        } else {
            AppIconView(image: nil, url: tweak.iconURL, size: 62)
        }
    }

    var targets: String {
        if tweak.targets.isEmpty || tweak.targets.contains("*") {
            return tweak.description.isEmpty ? (tweak.developer.isEmpty ? L("Any app") : tweak.developer) : tweak.description
        }
        let names = tweak.targets.map { id in state.storeApps.first { $0.bundleID == id }?.name ?? id }
        return LF("For %@", names.joined(separator: ", "))
    }
}

/// «См. все» for one source.
struct SourceAppsView: View {
    @EnvironmentObject var state: AppState
    let sourceID: UUID

    var body: some View {
        let s = state.sources.first { $0.id == sourceID }
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(s?.apps ?? []) { app in StoreAppRow(app: app) }
                if let tweaks = s?.tweaks, !tweaks.isEmpty {
                    Text(L("Tweaks")).font(.title2.weight(.bold)).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 24)
                    ForEach(tweaks) { t in StoreTweakRow(tweak: t) }
                }
            }
            .padding(.horizontal, 20)
        }
        .navigationTitle(s?.name ?? "")
        .navigationBarTitleDisplayMode(.large)
    }
}

struct AllAppsView: View {
    @EnvironmentObject var state: AppState
    let title: String

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(state.storeApps.sorted { ($0.releaseDate ?? .distantPast) > ($1.releaseDate ?? .distantPast) }) { app in
                    StoreAppRow(app: app)
                }
            }
            .padding(.horizontal, 20)
        }
        .navigationTitle(title)
    }
}
