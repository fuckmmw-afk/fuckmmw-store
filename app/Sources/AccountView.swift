import SwiftUI

/// The account sheet opened by the round picture in the corner, as in the App Store.
struct AccountView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var path: [AccountPage]

    init(start: AccountPage) {
        _path = State(initialValue: start == .home ? [] : [start])
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image("Logo").resizable().frame(width: 60, height: 60).clipShape(Circle())
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Fuckmmw Store").font(.title3.weight(.semibold))
                            if let c = state.selectedCertificate {
                                HStack(spacing: 6) {
                                    StatusDot(status: c.ocsp, expired: c.isExpired)
                                    Text(c.nickname).font(.subheadline).foregroundColor(.secondary).lineLimit(1)
                                }
                            } else {
                                Text(L("No certificate")).font(.subheadline).foregroundColor(.red)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    NavigationLink(value: AccountPage.certificates) {
                        row(L("Certificates"), "checkmark.seal.fill", .green,
                            detail: state.certificates.isEmpty ? nil : "\(state.certificates.count)")
                    }
                    NavigationLink(value: AccountPage.sources) {
                        row(L("Sources"), "shippingbox.fill", .orange, detail: "\(state.sources.count)")
                    }
                    NavigationLink(value: AccountPage.tweaks) {
                        row(L("Tweaks"), "puzzlepiece.extension.fill", .purple,
                            detail: state.installedTweaks.isEmpty ? nil : "\(state.installedTweaks.count)")
                    }
                }
                Section {
                    NavigationLink(value: AccountPage.settings) { row(L("Settings"), "gearshape.fill", .gray, detail: nil) }
                }
                Section {
                    Button {
                        Task {
                            await state.refreshSources()
                            await state.refreshAllOCSP()
                            state.show(L("Sources refreshed"))
                        }
                    } label: { Text(L("Refresh sources and certificates")) }
                }
            }
            .navigationTitle(L("Account"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(L("Done")) { dismiss() } }
            }
            .navigationDestination(for: AccountPage.self) { p in
                switch p {
                case .certificates: CertificatesView()
                case .sources: SourcesManageView()
                case .tweaks: TweaksView()
                case .settings: SettingsView()
                case .home: EmptyView()
                }
            }
        }
    }

    func row(_ title: String, _ icon: String, _ color: Color, detail: String?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                .frame(width: 30, height: 30)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(color))
            Text(title)
            Spacer()
            if let d = detail { Text(d).foregroundColor(.secondary) }
        }
    }
}

/// Adding, refreshing and removing sources.
struct SourcesManageView: View {
    @EnvironmentObject var state: AppState
    @State private var adding = false
    @State private var newURL = ""

    var body: some View {
        List {
            if !state.sources.contains(where: { $0.url == AppState.defaultSource }) {
                Section {
                    Button {
                        Task { await state.addSource(AppState.defaultSource) }
                    } label: {
                        Label(L("Add fuckmmw.space"), systemImage: "plus.circle.fill")
                    }
                }
            }
            Section {
                ForEach(state.sources) { s in
                    HStack(spacing: 12) {
                        AppIconView(image: nil, url: s.iconURL ?? s.apps.first?.iconURL, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(s.name).font(.body.weight(.semibold)).lineLimit(1)
                            Text(LF("%d apps · %d tweaks", s.apps.count, (s.tweaks ?? []).count))
                                .font(.caption).foregroundColor(.secondary)
                            Text(s.url).font(.caption2).foregroundColor(.secondary).lineLimit(1)
                        }
                    }
                    .padding(.vertical, 2)
                    .swipeActions {
                        Button(role: .destructive) { state.removeSource(s) } label: { Label(L("Remove"), systemImage: "trash") }
                    }
                    .contextMenu {
                        Button { UIPasteboard.general.string = s.url } label: { Label(L("Copy link"), systemImage: "doc.on.doc") }
                        Button(role: .destructive) { state.removeSource(s) } label: { Label(L("Remove"), systemImage: "trash") }
                    }
                }
            } footer: {
                Text(L("AltStore, SideStore, Feather and ESign repositories work. Pull down to refresh."))
            }
        }
        .navigationTitle(L("Sources"))
        .refreshable { await state.refreshSources() }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { adding = true } label: { Image(systemName: "plus") }
            }
        }
        .alert(L("Add source"), isPresented: $adding) {
            TextField("https://example.com/repo.json", text: $newURL)
                .autocapitalization(.none).disableAutocorrection(true).keyboardType(.URL)
            Button(L("Cancel"), role: .cancel) { newURL = "" }
            Button(L("Add")) {
                let u = newURL
                newURL = ""
                Task { await state.addSource(u) }
            }
        } message: {
            Text(L("Paste a repository link"))
        }
    }
}

/// Tweaks taken from sources: kept up to date and attached when their apps are signed.
struct TweaksView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        List {
            Section {
                Toggle(L("Update tweaks automatically"), isOn: $state.settings.autoUpdateTweaks)
                Toggle(L("Attach tweaks when signing their apps"), isOn: $state.settings.autoAttachTweaks)
            }
            if !state.installedTweaks.isEmpty {
                Section(header: Text(L("Downloaded tweaks"))) {
                    ForEach(state.installedTweaks) { i in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(i.name)
                                Text(i.version.isEmpty ? i.file : LF("Version %@", i.version))
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            if state.hasUpdate(i) {
                                Text(L("Update")).font(.caption.weight(.bold)).foregroundColor(.accentColor)
                            }
                        }
                        .swipeActions {
                            Button(role: .destructive) { state.removeTweak(i) } label: { Label(L("Remove"), systemImage: "trash") }
                            Button { state.setAutoUpdate(i, !i.autoUpdate) } label: {
                                Label(i.autoUpdate ? L("Stop updating automatically") : L("Update automatically"),
                                      systemImage: i.autoUpdate ? "pause.circle" : "arrow.triangle.2.circlepath")
                            }
                            .tint(.orange)
                        }
                    }
                }
            }
            if !state.storeTweaks.isEmpty {
                Section(header: Text(L("From sources"))) {
                    ForEach(state.storeTweaks) { t in StoreTweakRow(tweak: t, showDivider: false) }
                }
            }
        }
        .navigationTitle(L("Tweaks"))
        .refreshable { await state.refreshSources(); await state.updateTweaks() }
    }
}
