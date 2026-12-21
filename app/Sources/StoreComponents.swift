import SwiftUI
import UIKit

// Building blocks shared by the App Store-style screens (Apps, app page, Search).

enum AccountPage: String, Identifiable, Hashable {
    case home, certificates, sources, tweaks, settings
    var id: String { rawValue }
}

enum StoreRoute: Hashable {
    case source(UUID)
    case recent
    case versions(RepoApp)
}

extension AppState {
    /// Every app of every source, one entry per bundle ID (the first source wins).
    var storeApps: [RepoApp] {
        var seen = Set<String>()
        return sources.flatMap { $0.apps }.filter { a in
            let key = a.bundleID.isEmpty ? a.downloadURL : a.bundleID.lowercased()
            return seen.insert(key).inserted
        }
    }

    var storeTweaks: [RepoTweak] { sources.flatMap { $0.tweaks ?? [] } }

    func sourceName(_ id: UUID) -> String { sources.first { $0.id == id }?.name ?? "" }

    /// The running download of this app, if any.
    func downloadTask(for app: RepoApp) -> DownloadTask? {
        downloads.first { $0.url == app.downloadURL }
    }

    /// This app in the library: the same file, or the same bundle ID and version.
    func libraryApp(for app: RepoApp) -> LibraryApp? {
        library.first { $0.originURL == app.downloadURL }
            ?? library.first { !app.bundleID.isEmpty && $0.bundleID == app.bundleID && $0.version == app.version }
    }

    /// An older copy of this app in the library (the source has a newer one).
    func olderLibraryApp(for app: RepoApp) -> LibraryApp? {
        guard !app.bundleID.isEmpty else { return nil }
        return library.first { $0.bundleID == app.bundleID && $0.version != app.version }
    }
}

extension RepoApp {
    var releaseDate: Date? { StoreDate.parse(date) }
}

enum StoreDate {
    private static let iso = ISO8601DateFormatter()
    private static let isoFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let day: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func parse(_ s: String) -> Date? {
        if s.isEmpty { return nil }
        return iso.date(from: s) ?? isoFrac.date(from: s) ?? day.date(from: String(s.prefix(10)))
    }

    /// "2 дн. назад" for the last week, a date otherwise (as the App Store shows it).
    static func relative(_ s: String) -> String {
        guard let d = parse(s) else { return s }
        if Date().timeIntervalSince(d) < 7 * 86400 {
            let f = RelativeDateTimeFormatter()
            f.unitsStyle = .short
            return f.localizedString(for: d, relativeTo: Date())
        }
        return dateFormatter.string(from: d)
    }
}

extension Color {
    /// "#RRGGBB" or "RRGGBB" from a source's tintColor.
    init?(hex: String?) {
        guard var h = hex?.trimmingCharacters(in: .whitespaces), !h.isEmpty else { return nil }
        if h.hasPrefix("#") { h.removeFirst() }
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        self.init(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
    }
}

/// The round account picture in the top-right corner, like the App Store's.
struct AccountButton: View {
    @EnvironmentObject var state: AppState
    var body: some View {
        Button { state.openAccount() } label: {
            ZStack(alignment: .topTrailing) {
                Image("Logo").resizable().frame(width: 32, height: 32).clipShape(Circle())
                if state.selectedCertificate == nil || state.selectedCertificate?.isExpired == true {
                    Circle().fill(Color.red).frame(width: 10, height: 10)
                        .overlay(Circle().stroke(Color(.systemBackground), lineWidth: 1.5))
                        .offset(x: 2, y: -2)
                }
            }
        }
        .accessibilityLabel(L("Account"))
    }
}

/// «ЗАГРУЗИТЬ» → progress ring → «ПОДПИСАТЬ» / «ОБНОВИТЬ».
struct GetButton: View {
    @EnvironmentObject var state: AppState
    let app: RepoApp
    /// Blue filled (the app page header) instead of the grey capsule of lists.
    var prominent = false

    var body: some View {
        if let d = state.downloadTask(for: app) {
            ProgressRing(progress: d.progress)
                .frame(width: prominent ? 32 : 28, height: prominent ? 32 : 28)
                .frame(minWidth: 78)
        } else if let lib = state.libraryApp(for: app) {
            capsule(L("SIGN")) { state.pendingSign = lib }
        } else if state.olderLibraryApp(for: app) != nil {
            capsule(L("UPDATE")) { start() }
        } else {
            capsule(L("GET")) { start() }
        }
    }

    func start() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        Task { await state.get(app) }
    }

    @ViewBuilder func capsule(_ title: String, action: @escaping () -> Void) -> some View {
        if prominent {
            Button(action: action) {
                Text(title).font(.subheadline.weight(.bold)).lineLimit(1)
                    .padding(.horizontal, 10).padding(.vertical, 2).frame(minWidth: 60)
            }
            .prominentGlassButton()
        } else {
            plainCapsule(title, action: action)
        }
    }

    func plainCapsule(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
                .padding(.horizontal, prominent ? 22 : 16)
                .padding(.vertical, prominent ? 8 : 6)
                .frame(minWidth: 78)
                .foregroundColor(prominent ? .white : .accentColor)
                .background(Capsule().fill(prominent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color(.tertiarySystemFill))))
        }
        .buttonStyle(.borderless)
    }
}

struct ProgressRing: View {
    let progress: Double
    var body: some View {
        ZStack {
            Circle().stroke(Color(.tertiarySystemFill), lineWidth: 3)
            Circle().trim(from: 0, to: max(0.02, progress))
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.2), value: progress)
            RoundedRectangle(cornerRadius: 2).fill(Color.accentColor).frame(width: 8, height: 8)
        }
    }
}

/// One app in a list: icon, name, subtitle and the Get button, opening the app page.
struct StoreAppRow: View {
    @EnvironmentObject var state: AppState
    let app: RepoApp
    var iconSize: CGFloat = 62
    var showDivider = true

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                NavigationLink(value: app) {
                    HStack(spacing: 12) {
                        AppIconView(image: nil, url: app.iconURL, size: iconSize)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(app.name).font(.body).foregroundColor(.primary).lineLimit(1)
                            Text(subtitle).font(.subheadline).foregroundColor(.secondary).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                GetButton(app: app)
            }
            .padding(.vertical, 8)
            if showDivider {
                Divider().padding(.leading, iconSize + 12)
            }
        }
    }

    var subtitle: String {
        if !app.subtitle.isEmpty { return app.subtitle }
        if !app.developer.isEmpty { return app.developer }
        return state.sourceName(app.sourceID)
    }
}

/// "Title  See All" above a shelf.
struct ShelfHeader: View {
    let title: String
    var subtitle: String? = nil
    var route: StoreRoute? = nil

    var body: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                if let route = route {
                    NavigationLink(value: route) {
                        HStack(spacing: 4) {
                            Text(title).font(.title2.weight(.bold)).foregroundColor(.primary)
                            Image(systemName: "chevron.right").font(.headline.weight(.bold)).foregroundColor(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(title).font(.title2.weight(.bold))
                }
                if let s = subtitle, !s.isEmpty {
                    Text(s).font(.subheadline).foregroundColor(.secondary)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
    }
}

/// A horizontally paged grid of three rows, like the App Store's app shelves.
struct AppShelf: View {
    let apps: [RepoApp]
    var rows = 3

    var body: some View {
        let width = max(260, UIScreen.main.bounds.width - 56)
        let columns = stride(from: 0, to: apps.count, by: rows).map { Array(apps[$0..<min($0 + rows, apps.count)]) }
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 16) {
                ForEach(Array(columns.enumerated()), id: \.offset) { _, column in
                    VStack(spacing: 0) {
                        ForEach(Array(column.enumerated()), id: \.element.id) { i, app in
                            StoreAppRow(app: app, showDivider: i < column.count - 1)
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

extension View {
    /// Snaps horizontal shelves to their columns on iOS 17 and later.
    @ViewBuilder func storePaging() -> some View {
        if #available(iOS 17.0, *) {
            self.scrollTargetBehavior(.viewAligned)
        } else {
            self
        }
    }

    @ViewBuilder func storeScrollTargetLayout() -> some View {
        if #available(iOS 17.0, *) {
            self.scrollTargetLayout()
        } else {
            self
        }
    }
}

/// Text cut to a few lines with «ещё», as App Store descriptions are.
struct ExpandableText: View {
    let text: String
    var lines = 3
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text)
                .font(.body)
                .lineLimit(expanded ? nil : lines)
                .fixedSize(horizontal: false, vertical: true)
            if !expanded && (text.count > lines * 45 || text.filter({ $0 == "\n" }).count >= lines) {
                Button(L("more")) { withAnimation(.easeInOut(duration: 0.2)) { expanded = true } }
                    .font(.body)
            }
        }
    }
}

/// Screenshots in a row; tall ones as phone screens, wide ones as landscape.
struct ScreenshotStrip: View {
    let urls: [String]
    var height: CGFloat = 440

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 10) {
                ForEach(urls, id: \.self) { s in
                    AsyncImage(url: URL(string: s)) { p in
                        if let i = p.image {
                            i.resizable().scaledToFit()
                        } else {
                            Color(.secondarySystemFill).frame(width: height * 0.46)
                        }
                    }
                    .frame(height: height)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 0.5))
                }
            }
            .storeScrollTargetLayout()
            .padding(.horizontal, 20)
        }
        .storePaging()
    }
}

func formatSizeShort(_ bytes: Int64) -> String {
    let f = ByteCountFormatter()
    f.countStyle = .file
    f.allowedUnits = [.useMB, .useGB, .useKB]
    return f.string(fromByteCount: bytes)
}
