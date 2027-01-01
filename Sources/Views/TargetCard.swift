import SwiftUI

enum RouteMotion {
    static let merge = Animation.timingCurve(0.38, 0.18, 0.42, 1, duration: 0.32)
    static let separate = Animation.easeOut(duration: 0.145)
    static let reveal = Animation.spring(response: 0.30, dampingFraction: 0.80)
    static let glideSeconds = 0.155
    static let hover = Animation.easeOut(duration: 0.115)
    static let fade = Animation.easeOut(duration: 0.09)
    static let dropSeconds = 0.135
    static let cancelSeconds = 0.085
}

final class CardLight: ObservableObject {
    @Published var active = false
    @Published var pointer = UnitPoint.center
    var contact = UnitPoint.center

    func releaseContact() {
        contact = pointer
        active = false
    }
}

struct TargetCard: View {
    let item: FolderItem
    let mode: RouteMode
    @ObservedObject var light: CardLight
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    @State private var appeared = false

    private var active: Bool { light.active }
    private var strong: Bool { contrast == .increased }
    private var clearSurface: Bool { !opaque && !strong }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 18, style: .continuous) }
    private var status: String {
        item.status == .available ? mode.rawValue + "到" : item.status.rawValue
    }

    var body: some View {
        surface
            .overlay {
                if clearSurface {
                    reflections
                }
                if strong {
                    shape.strokeBorder(Color.primary, lineWidth: active ? 2 : 1)
                }
            }
            .scaleEffect(active && !still ? 1.016 : 1)
            .animation(still ? nil : RouteMotion.hover, value: active)
            .scaleEffect(appeared || still ? 1 : 0.96)
            .animation(still ? nil : RouteMotion.reveal, value: appeared)
            .opacity(appeared ? 1 : 0.72)
            .animation(RouteMotion.fade, value: appeared)
            .onAppear { appeared = true }
            .frame(width: 310, height: 64)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(item.displayName + "，" + (item.record.lastKnownPath ?? "路径未知")))
            .accessibilityValue(Text(active ? "已选中，松开以" + mode.rawValue : status))
            .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var reflections: some View {
        ZStack {
            shape.strokeBorder(Color.black.opacity(0.10), lineWidth: 0.7)
            shape.strokeBorder(
                LinearGradient(colors: [
                    .white.opacity(scheme == .dark ? 0.64 : 0.78),
                    .white.opacity(0.10), .clear, .white.opacity(0.38)
                ], startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 0.8
            )
            if active && !still {
                shape.strokeBorder(
                    RadialGradient(colors: [.white.opacity(0.98), .white.opacity(0.34), .clear],
                                   center: light.pointer, startRadius: 0, endRadius: 76),
                    lineWidth: 2.0
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var surface: some View {
        if opaque || strong {
            label.background(Color(nsColor: .windowBackgroundColor), in: shape)
        } else if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 0) {
                label.glassEffect(.clear, in: shape)
            }
        } else {
            label
        }
    }

    private var label: some View {
        HStack(spacing: 11) {
            Image(systemName: active ? "checkmark.circle.fill" : "folder.fill")
                .font(.title2)
                .foregroundStyle(clearSurface ? Color.white : Color.primary)
                .opacity(clearSurface && item.status != .available ? 0.68 : 1)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.displayName).font(.headline).lineLimit(1).truncationMode(.middle)
                Text(item.record.lastKnownPath ?? "路径未知")
                    .font(.caption)
                    .foregroundStyle(clearSurface ? Color.white.opacity(0.98) : Color.primary)
                    .lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 0)
            Text(status).font(.caption.bold()).fixedSize()
        }
        .foregroundStyle(clearSurface ? Color.white : Color.primary)
        .shadow(color: clearSurface ? .black.opacity(0.82) : .clear, radius: 0.9, x: 0, y: 0.4)
        .shadow(color: clearSurface ? .black.opacity(0.34) : .clear, radius: 2, x: 0, y: 0.6)
        .padding(.horizontal, 14)
        .frame(width: 304, height: 62)
        .background {
            ZStack {
                if still || opaque || strong {
                    shape.fill(Color.accentColor.opacity(active ? (clearSurface ? 0.05 : 0.12) : 0))
                } else {
                    LiquidJoin(contact: light.contact, progress: active ? 1 : 0)
                        .animation(active ? RouteMotion.merge : RouteMotion.separate, value: active)
                        .clipShape(shape)
                        .accessibilityHidden(true)
                }
                if active && !still && !opaque && !strong {
                    shape.fill(RadialGradient(colors: [.white.opacity(scheme == .dark ? 0.06 : 0.04), .clear],
                                              center: light.pointer, startRadius: 0, endRadius: 50))
                }
            }.allowsHitTesting(false)
        }
    }
}

private struct LiquidJoin: View, Animatable {
    let contact: UnitPoint
    var progress: CGFloat
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    @ViewBuilder var body: some View {
        if progress >= 1 {
            Color.accentColor.opacity(0.05)
        } else if progress > 0 {
            let t = min(1, max(0, progress))
            let swell = sin(t * CGFloat.pi)
            LinearGradient(colors: [.white.opacity(0.12 * Double(swell)), .accentColor.opacity(0.16 * Double(swell))],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .background(Color.accentColor.opacity(0.05))
                .mask {
                    Canvas { context, size in
                        let w = size.width
                        let h = size.height
                        let x = min(w - 10, max(10, contact.x * w))
                        let y = min(h - 10, max(10, contact.y * h))
                        let side = min(x, w - x) < min(y, h - y)
                        let dx: CGFloat = side ? (x < w / 2 ? 1 : -1) : 0
                        let dy: CGFloat = side ? 0 : (y < h / 2 ? 1 : -1)
                        let radius = 7 + 9 * swell
                        let gap = 36 - 24 * min(1, t / 0.46)
                        let drop = CGPoint(x: x + dx * (36 - gap), y: y + dy * (36 - gap))
                        let seed = CGPoint(x: x + dx * 36, y: y + dy * 36)
                        let u = max(0, (t - 0.32) / 0.68)
                        let spread = u * u * (3 - 2 * u)
                        let start = CGRect(x: seed.x - 15, y: seed.y - 15, width: 30, height: 30)
                        let pool = CGRect(x: start.minX * (1 - spread) - 8 * spread,
                                          y: start.minY * (1 - spread) - 8 * spread,
                                          width: 30 + (w - 14) * spread,
                                          height: 30 + (h - 14) * spread)
                        context.addFilter(.alphaThreshold(min: 0.40, color: .white))
                        context.addFilter(.blur(radius: 5))
                        context.drawLayer { layer in
                            layer.fill(Path(roundedRect: pool, cornerRadius: 15), with: .color(.white))
                            let orb = CGRect(x: drop.x - radius, y: drop.y - radius,
                                             width: 2 * radius, height: 2 * radius)
                            layer.fill(Path(ellipseIn: orb), with: .color(.white))
                        }
                    }
                }
                .opacity(Double(min(1, t * 9)))
        }
    }
}
