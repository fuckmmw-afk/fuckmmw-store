import SwiftUI

/// An app's page, laid out like the App Store's product page.
struct AppPageView: View {
    @EnvironmentObject var state: AppState
    let app: RepoApp
    @State private var share: URL?

    var tweaks: [RepoTweak] {
        guard !app.bundleID.isEmpty else { return [] }
        return state.storeTweaks.filter { $0.fits(app.bundleID) && !$0.targets.contains("*") }
    }

    var moreFromSource: [RepoApp] {
        (state.sources.first { $0.id == app.sourceID }?.apps ?? []).filter { $0.bundleID != app.bundleID || $0.downloadURL != app.downloadURL }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header.padding(.horizontal, 20).padding(.top, 8)
                infoStrip.padding(.top, 18)
                Divider().padding(.horizontal, 20)

                if !app.version.isEmpty || app.versionNotes != nil {
                    whatsNew.padding(20)
                    Divider().padding(.horizontal, 20)
                }

                if !app.screenshots.isEmpty {
                    Text(L("Preview")).font(.title2.weight(.bold)).padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 12)
                    ScreenshotStrip(urls: app.screenshots)
                    Divider().padding(.horizontal, 20).padding(.top, 20)
                }

                if !app.description.isEmpty {
                    ExpandableText(text: app.description).padding(20)
                    Divider().padding(.horizontal, 20)
                }

                if !tweaks.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L("Tweaks for this app")).font(.title2.weight(.bold))
                        Text(L("Downloaded with the app and added when you sign it")).font(.subheadline).foregroundColor(.secondary)
                            .padding(.bottom, 6)
                        ForEach(Array(tweaks.enumerated()), id: \.element.id) { i, t in
                            StoreTweakRow(tweak: t, showDivider: i < tweaks.count - 1)
                        }
                    }
                    .padding(20)
                    Divider().padding(.horizontal, 20)
                }

                information.padding(20)

                if !moreFromSource.isEmpty {
                    ShelfHeader(title: LF("More from %@", state.sourceName(app.sourceID)), route: .source(app.sourceID))
                        .padding(.top, 10).padding(.bottom, 10)
                    AppShelf(apps: Array(moreFromSource.prefix(9)))
                }
            }
            .padding(.bottom, 40)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if let u = URL(string: app.downloadURL) {
                    Button { share = u } label: { Image(systemName: "square.and.arrow.up") }
                }
            }
        }
        .sheet(item: Binding(get: { share.map { ShareItem(url: $0) } }, set: { share = $0?.url })) { item in
            ShareSheet(items: [item.url])
        }
    }

    var header: some View {
        HStack(alignment: .top, spacing: 16) {
            AppIconView(image: nil, url: app.iconURL, size: 118)
            VStack(alignment: .leading, spacing: 4) {
                Text(app.name).font(.title2.weight(.bold)).lineLimit(3)
                Text(app.subtitle.isEmpty ? (app.developer.isEmpty ? state.sourceName(app.sourceID) : app.developer) : app.subtitle)
                    .font(.subheadline).foregroundColor(.secondary).lineLimit(2)
                Spacer(minLength: 10)
                HStack {
                    GetButton(app: app, prominent: true)
                    Spacer()
                }
            }
            .frame(minHeight: 118)
        }
    }

    /// The scrolling row of facts under the header.
    var infoStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                if !app.version.isEmpty {
                    fact(L("VERSION"), big: Text(app.version), small: StoreDate.relative(app.date))
                }
                if app.size > 0 {
                    divider
                    fact(L("SIZE"), big: Text(formatSizeShort(app.size)), small: L("IPA"))
                }
                if !app.developer.isEmpty {
                    divider
                    fact(L("DEVELOPER"), big: Text(Image(systemName: "person.crop.square")), small: app.developer)
                }
                divider
                fact(L("SOURCE"), big: Text(Image(systemName: "shippingbox")), small: state.sourceName(app.sourceID))
                if let c = app.category {
                    divider
                    fact(L("CATEGORY"), big: Text(Image(systemName: "square.grid.2x2")), small: c)
                }
                if let m = app.minOS {
                    divider
                    fact(L("COMPATIBILITY"), big: Text("iOS"), small: LF("%@ or later", m))
                }
                if !tweaks.isEmpty {
                    divider
                    fact(L("TWEAKS"), big: Text("\(tweaks.count)"), small: L("for this app"))
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 14)
        }
    }

    var divider: some View { Rectangle().fill(Color.primary.opacity(0.12)).frame(width: 0.5, height: 40) }

    func fact(_ title: String, big: Text, small: String) -> some View {
        VStack(spacing: 5) {
            Text(title).font(.caption2.weight(.semibold)).foregroundColor(.secondary).lineLimit(1)
            big.font(.title3.weight(.bold)).foregroundColor(.secondary).lineLimit(1)
            Text(small).font(.caption).foregroundColor(.secondary).lineLimit(1)
        }
        .frame(minWidth: 96, maxWidth: 140)
        .padding(.horizontal, 8)
    }

    var whatsNew: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .lastTextBaseline) {
                Text(L("What's New")).font(.title2.weight(.bold))
                Spacer()
                if (app.versions?.count ?? 0) > 1 {
                    NavigationLink(value: StoreRoute.versions(app)) { Text(L("Version History")) }
                }
            }
            HStack {
                if !app.version.isEmpty { Text(LF("Version %@", app.version)).foregroundColor(.secondary) }
                Spacer()
                Text(StoreDate.relative(app.date)).foregroundColor(.secondary)
            }
            .font(.subheadline)
            if let n = app.versionNotes, !n.isEmpty {
                ExpandableText(text: n)
            }
        }
    }

    var information: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(L("Information")).font(.title2.weight(.bold)).padding(.bottom, 8)
            infoRow(L("Source"), state.sourceName(app.sourceID))
            if !app.developer.isEmpty { infoRow(L("Developer"), app.developer) }
            if app.size > 0 { infoRow(L("Size"), formatSize(app.size)) }
            if let c = app.category { infoRow(L("Category"), c) }
            if let m = app.minOS { infoRow(L("Compatibility"), LF("Requires iOS %@ or later.", m)) }
            if !app.bundleID.isEmpty { infoRow("Bundle ID", app.bundleID) }
            if !app.version.isEmpty { infoRow(L("Version"), app.version) }
            if let lib = state.libraryApp(for: app) ?? state.olderLibraryApp(for: app) {
                infoRow(L("In Library"), LF("Version %@", lib.version))
            }
        }
    }

    func infoRow(_ title: String, _ value: String) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) {
                Text(title).foregroundColor(.secondary)
                Spacer(minLength: 16)
                Text(value).multilineTextAlignment(.trailing).textSelection(.enabled)
            }
            .font(.subheadline)
            .padding(.vertical, 10)
            Divider()
        }
    }
}

/// «История версий»: every version the source lists, each can be downloaded.
struct VersionHistoryView: View {
    @EnvironmentObject var state: AppState
    let app: RepoApp

    var body: some View {
        List {
            ForEach(Array((app.versions ?? []).enumerated()), id: \.offset) { _, v in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(v.version).font(.headline)
                        Spacer()
                        Text(StoreDate.relative(v.date)).font(.subheadline).foregroundColor(.secondary)
                    }
                    if !v.notes.isEmpty { Text(v.notes).font(.subheadline).fixedSize(horizontal: false, vertical: true) }
                    HStack {
                        if v.size > 0 { Text(formatSize(v.size)).font(.caption).foregroundColor(.secondary) }
                        Spacer()
                        if let u = URL(string: v.downloadURL), !v.downloadURL.isEmpty {
                            if state.downloads.contains(where: { $0.url == v.downloadURL }) {
                                ProgressView()
                            } else {
                                Button(L("GET")) {
                                    Task { await state.download(u, name: app.name + " " + v.version) }
                                }
                                .font(.subheadline.weight(.bold))
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .listStyle(.plain)
        .navigationTitle(L("Version History"))
    }
}
