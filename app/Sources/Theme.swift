import SwiftUI
import UIKit

enum Theme {
    // App Store blue. The old SayoSign names stay so every screen picks the new colours up.
    static let coral = Color(red: 0.0, green: 0.48, blue: 1.0)
    static let rose = Color(red: 0.0, green: 0.44, blue: 0.95)
    static let peach = Color(red: 0.55, green: 0.78, blue: 1.0)
    static let cream = Color(red: 0.94, green: 0.97, blue: 1.0)
    static let ribbon = Color(red: 0.0, green: 0.40, blue: 0.90)
    static let gradient = LinearGradient(colors: [Color(red: 0.13, green: 0.78, blue: 1.0), Color(red: 0.09, green: 0.33, blue: 0.94)],
                                         startPoint: .top, endPoint: .bottom)
    static let soft = LinearGradient(colors: [coral.opacity(0.14), coral.opacity(0.10)], startPoint: .top, endPoint: .bottom)
}

struct Bow: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        let c = CGPoint(x: r.midX, y: r.minY + h * 0.38)
        p.move(to: c)
        p.addCurve(to: CGPoint(x: r.minX, y: r.minY + h * 0.08), control1: CGPoint(x: r.minX + w * 0.32, y: r.minY - h * 0.05), control2: CGPoint(x: r.minX + w * 0.05, y: r.minY - h * 0.05))
        p.addCurve(to: c, control1: CGPoint(x: r.minX - w * 0.04, y: r.minY + h * 0.55), control2: CGPoint(x: r.minX + w * 0.25, y: r.minY + h * 0.75))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.minY + h * 0.08), control1: CGPoint(x: r.maxX - w * 0.32, y: r.minY - h * 0.05), control2: CGPoint(x: r.maxX - w * 0.05, y: r.minY - h * 0.05))
        p.addCurve(to: c, control1: CGPoint(x: r.maxX + w * 0.04, y: r.minY + h * 0.55), control2: CGPoint(x: r.maxX - w * 0.25, y: r.minY + h * 0.75))
        p.move(to: c)
        p.addLine(to: CGPoint(x: r.minX + w * 0.28, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + w * 0.40, y: r.maxY - h * 0.08))
        p.addLine(to: c)
        p.addLine(to: CGPoint(x: r.maxX - w * 0.28, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX - w * 0.40, y: r.maxY - h * 0.08))
        p.closeSubpath()
        p.addEllipse(in: CGRect(x: c.x - w * 0.09, y: c.y - h * 0.11, width: w * 0.18, height: h * 0.22))
        return p
    }
}

struct Card<Content: View>: View {
    let content: Content
    init(@ViewBuilder _ content: () -> Content) { self.content = content() }
    var body: some View {
        content
            .padding(15)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.primary.opacity(0.06), lineWidth: 0.5))
            )
    }
}

struct AppIconView: View {
    let image: UIImage?
    var url: String? = nil
    var size: CGFloat = 54
    var body: some View {
        Group {
            if let image = image {
                Image(uiImage: image).resizable()
            } else if let s = url, let u = URL(string: s), !s.isEmpty {
                AsyncImage(url: u) { phase in
                    if let img = phase.image { img.resizable() } else { placeholder }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: size * 0.225, style: .continuous).stroke(Color.primary.opacity(0.08), lineWidth: 0.5))
    }

    var placeholder: some View {
        ZStack {
            Color(.tertiarySystemFill)
            Image(systemName: "app.dashed").font(.system(size: size * 0.42, weight: .light)).foregroundColor(.secondary)
        }
    }
}

struct Pill: View {
    let text: String
    var color: Color = Theme.coral
    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.16)))
            .foregroundColor(color)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Theme.coral))
            .opacity(configuration.isPressed ? 0.82 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SmallButtonStyle: ButtonStyle {
    var filled = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .foregroundColor(filled ? .white : Theme.rose)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(filled ? AnyShapeStyle(Theme.coral) : AnyShapeStyle(Theme.coral.opacity(0.14))))
            .opacity(configuration.isPressed ? 0.82 : 1)
    }
}

struct EmptyState: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "bag").font(.system(size: 52, weight: .light)).foregroundStyle(Theme.gradient)
            Text(title).font(.title3.weight(.bold))
            Text(subtitle).font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

struct ToastView: View {
    let text: String
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundColor(.white)
            Text(text).font(.subheadline.weight(.semibold)).foregroundColor(.white).lineLimit(3)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .liquidGlass(Capsule(), tint: Theme.coral)
        .padding(.horizontal, 20)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

@available(iOS 26.0, *)
func storeGlass(tint: Color?, interactive: Bool) -> Glass {
    var g = Glass.regular
    if let t = tint { g = g.tint(t) }
    if interactive { g = g.interactive() }
    return g
}

extension View {
    /// Liquid Glass (iOS 26/27) in any shape; a material on older systems.
    @ViewBuilder func liquidGlass<S: Shape>(_ shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(storeGlass(tint: tint, interactive: interactive), in: shape)
        } else {
            self.background(tint.map { AnyShapeStyle($0.opacity(0.85)) } ?? AnyShapeStyle(.ultraThinMaterial), in: shape)
        }
    }

    /// The App Store's blue Get button: prominent Liquid Glass on iOS 26+.
    @ViewBuilder func prominentGlassButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
        }
    }

    /// Bars shrink while scrolling down, as in the App Store on iOS 26/27.
    @ViewBuilder func minimizingTabBar() -> some View {
        if #available(iOS 26.0, *) {
            self.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }

    @ViewBuilder func glassy() -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.tint(Theme.coral.opacity(0.15)), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        } else {
            self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        #else
        self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        #endif
    }
}

let dateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .medium
    f.timeStyle = .none
    return f
}()
