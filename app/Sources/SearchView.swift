import SwiftUI

/// The «Поиск» tab: every source and the library, App Store style.
struct SearchView: View {
    @EnvironmentObject var state: AppState
    @State private var query = ""
    @State private var path = NavigationPath()
    @AppStorage("recentSearches") private var recentRaw = ""

    var searchPlacement: SearchFieldPlacement {
        if #available(iOS 26.0, *) { return .automatic }
        return .navigationBarDrawer(displayMode: .always)
    }

    var recent: [String] { recentRaw.split(separator: "\n").map(String.init) }

    func remember(_ q: String) {
        let t = q.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty else { return }
        recentRaw = ([t] + recent.filter { $0.caseInsensitiveCompare(t) != .orderedSame }).prefix(8).joined(separator: "\n")
    }

    func matches(_ fields: [String]) -> Bool {
        let words = query.lowercased().split(separator: " ").map(String.init)
        return words.allSatisfy { w in fields.contains { $0.lowercased().contains(w) } }
    }

    var apps: [RepoApp] {
        state.storeApps.filter { matches([$0.name, $0.bundleID, $0.developer, $0.subtitle, $0.category ?? ""]) }
            .sorted { a, b in
                // Names that start with the query first.
                let q = query.lowercased()
                let pa = a.name.lowercased().hasPrefix(q), pb = b.name.lowercased().hasPrefix(q)
                return pa != pb ? pa : a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
            }
    }

    var tweaks: [RepoTweak] {
        state.storeTweaks.filter { matches([$0.name, $0.identifier, $0.developer, $0.description] + $0.targets) }
    }

    var library: [LibraryApp] {
        state.library.filter { matches([$0.name, $0.bundleID]) }
    }

    /// A few app names to start from, picked once per visit.
    @State private var suggestions: [String] = []

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    discover
                } else {
                    results
                }
            }
            .navigationTitle(L("Search"))
            .toolbar { ToolbarItem(placement: .navigationBarTrailing) { AccountButton() } }
            .searchable(text: $query, placement: searchPlacement, prompt: L("Apps, tweaks and more"))
            .autocorrectionDisabled()
            .onSubmit(of: .search) { remember(query) }
            .onAppear {
                if suggestions.isEmpty { suggestions = Array(state.storeApps.map { $0.name }.prefix(40).shuffled().prefix(7)) }
            }
            .storeDestinations()
        }
    }

    var discover: some View {
        List {
            if !recent.isEmpty {
                Section {
                    ForEach(recent, id: \.self) { r in
                        Button { query = r } label: {
                            Label(r, systemImage: "clock.arrow.circlepath").foregroundColor(.accentColor)
                        }
                    }
                } header: {
                    HStack {
                        Text(L("Recent")).font(.title2.weight(.bold)).foregroundColor(.primary).textCase(nil)
                        Spacer()
                        Button(L("Clear")) { recentRaw = "" }.font(.body).textCase(nil)
                    }
                }
            }
            if !suggestions.isEmpty {
                Section {
                    ForEach(suggestions, id: \.self) { s in
                        Button { query = s; remember(s) } label: {
                            Label(s, systemImage: "magnifyingglass").foregroundColor(.accentColor)
                        }
                    }
                } header: {
                    Text(L("Discover")).font(.title2.weight(.bold)).foregroundColor(.primary).textCase(nil)
                }
            }
            if state.sources.isEmpty {
                Section {
                    Button(L("Add a source")) { state.openAccount(.sources) }
                } footer: {
                    Text(L("Search looks through your sources and your library."))
                }
            }
        }
        .listStyle(.plain)
    }

    var results: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if apps.isEmpty && tweaks.isEmpty && library.isEmpty {
                    VStack(spacing: 8) {
                        Text(L("No Results")).font(.title2.weight(.bold))
                        Text(LF("for “%@”", query)).foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 80)
                }
                ForEach(apps) { app in
                    SearchResultCard(app: app).simultaneousGesture(TapGesture().onEnded { remember(query) })
                }
                if !tweaks.isEmpty {
                    Text(L("Tweaks")).font(.title2.weight(.bold)).padding(.top, 20).padding(.bottom, 4)
                    ForEach(Array(tweaks.enumerated()), id: \.element.id) { i, t in
                        StoreTweakRow(tweak: t, showDivider: i < tweaks.count - 1)
                    }
                }
                if !library.isEmpty {
                    Text(L("In Library")).font(.title2.weight(.bold)).padding(.top, 20).padding(.bottom, 8)
                    ForEach(library) { a in
                        HStack(spacing: 12) {
                            AppIconView(image: state.icon(for: a), size: 62)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(a.name).lineLimit(1)
                                Text(LF("Version %@", a.version)).font(.subheadline).foregroundColor(.secondary)
                            }
                            Spacer()
                            Button { state.pendingSign = a } label: {
                                Text(L("SIGN")).font(.subheadline.weight(.bold)).padding(.horizontal, 16).padding(.vertical, 6)
                                    .frame(minWidth: 78).background(Capsule().fill(Color(.tertiarySystemFill)))
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 8)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 30)
        }
        .scrollDismissesKeyboard(.immediately)
    }
}

/// A search result: the app's row and up to three screenshots under it.
struct SearchResultCard: View {
    let app: RepoApp

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            StoreAppRow(app: app, showDivider: false)
            if !app.screenshots.isEmpty {
                NavigationLink(value: app) {
                    HStack(spacing: 8) {
                        ForEach(app.screenshots.prefix(3), id: \.self) { s in
                            AsyncImage(url: URL(string: s)) { p in
                                if let i = p.image { i.resizable().scaledToFill() } else { Color(.secondarySystemFill) }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 230)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 0.5))
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 10)
    }
}
