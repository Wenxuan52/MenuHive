import AppKit
import SwiftUI

// A borderless overlay stays on the current Space. WindowServer blurs the
// windows below it in place, with no desktop capture or saved background.
@MainActor final class HiveOverlay: NSPanel {
    override var canBecomeKey: Bool { true }
    private let motion = HiveMotion()
    private var closing = false
    private let collapse: () -> Void

    init(model: HiveModel, screen: NSScreen, origin: CGPoint, collapse: @escaping () -> Void) {
        self.collapse = collapse
        let size = screen.frame.size
        super.init(contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .popUpMenu
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary, .transient, .ignoresCycle]
        animationBehavior = .none
        hidesOnDeactivate = true
        setFrame(screen.frame, display: false)

        let frost = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
        frost.material = .fullScreenUI
        frost.blendingMode = .behindWindow
        frost.state = .active
        let root = ExpandedHive(model: model, motion: motion, size: size, origin: origin,
                                collapse: { [weak self] in self?.shrink() })
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        host.frame = frost.bounds
        host.autoresizingMask = [.width, .height]
        frost.addSubview(host)
        contentView = frost
    }

    func reveal() {
        alphaValue = 0
        makeKeyAndOrderFront(nil)
        contentView?.layoutSubtreeIfNeeded()
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.closing else { return }
            self.motion.visible = true
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                self.animator().alphaValue = 1
            }
        }
    }

    override func cancelOperation(_ sender: Any?) { shrink() }

    private func shrink() {
        guard !closing else { return }
        closing = true
        motion.visible = false
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0.13 : 0.26
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            animator().alphaValue = 0
        } completionHandler: { [weak self] in
            Task { @MainActor in self?.collapse() }
        }
    }
}

@MainActor private final class HiveMotion: ObservableObject {
    @Published var visible = false
}

private struct ExpandedHive: View {
    @ObservedObject var model: HiveModel
    let motion: HiveMotion
    let size: CGSize
    let origin: CGPoint
    let collapse: () -> Void

    var body: some View {
        let apps = model.expandedApps
        let grid = Honeycomb(count: apps.count, fitting: size)
        ExpandedCanvas(apps: apps, badges: model.state.badges, grid: grid, origin: origin,
                       motion: motion, collapse: collapse, open: model.open)
            .frame(width: size.width, height: size.height)
            .ignoresSafeArea()
            .hiveAlert(model)
    }
}

private struct ExpandedCanvas: View {
    let apps: [TargetApp]
    let badges: [String: Badge]
    let grid: Honeycomb
    let origin: CGPoint
    @ObservedObject var motion: HiveMotion
    let collapse: () -> Void
    let open: (TargetApp) -> Void
    @State private var pan: CGPoint = .zero
    @State private var hover: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func tile(_ index: Int, _ app: TargetApp) -> some View {
        let tile = grid.tile(index, at: pan)
        let offset = grid.points[index]
        let radius = hypot(offset.x, offset.y) / hypot(grid.midpoint.x, grid.midpoint.y)
        let start = CGPoint(x: origin.x + offset.x * 0.10, y: origin.y + offset.y * 0.10)
        let arrival = Animation.spring(duration: 0.50, bounce: 0.09).delay(0.12 * radius)
        let animation = motion.visible ? arrival : Animation.easeIn(duration: 0.24)
        let badge = badges[app.id] ?? .unknown
        let focused = hover == index
        return HoneyIcon(app: app, badge: badge, size: tile.diameter, hovered: false)
            .background {
                Circle().stroke(
                    LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.1), .white.opacity(0.5)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    .padding(-2.5)
            }
            .shadow(color: .black.opacity(focused ? 0.24 : 0.13), radius: focused ? 13 : 6, y: 4)
            .scaleEffect(focused ? 1.16 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.20, bounce: 0.08), value: focused)
            .scaleEffect(motion.visible || reduceMotion ? 1 : 0.14)
            .opacity(motion.visible ? 1 : 0)
            .position(motion.visible || reduceMotion ? tile.position : start)
            .animation(reduceMotion ? .easeOut(duration: 0.13) : animation, value: motion.visible)
            .zIndex(focused ? 1 : 0)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(app.name + "，" + badge.detail)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open(app) }
    }

    private func control(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .medium))
                .frame(width: 40, height: 40)
                .contentShape(Circle())
                .hiveGlass()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            LinearGradient(colors: [.white.opacity(0.14), .clear, .indigo.opacity(0.09)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            ZStack(alignment: .topLeading) {
                ForEach(Array(apps.enumerated()), id: \.element.id) { index, app in
                    tile(index, app)
                }
            }
            .frame(width: grid.extent.width, height: grid.extent.height)
            .overlay {
                PanSurface(grid: grid, offset: $pan, hover: $hover, onBlank: collapse) { index in
                    if motion.visible && apps.indices.contains(index) { open(apps[index]) }
                }
                .accessibilityHidden(true)
            }
            .overlay {
                if motion.visible, let hover, apps.indices.contains(hover) {
                    let t = grid.tile(hover, at: pan)
                    let below = t.position.y + t.diameter * 0.58 + 20
                    let above = t.position.y - t.diameter * 0.58 - 20
                    Text(apps[hover].name).font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white).lineLimit(1).padding(.horizontal, 13).padding(.vertical, 6)
                        .background(.black.opacity(0.74), in: Capsule())
                        .frame(maxWidth: 260)
                        .position(x: min(max(t.position.x, 132), grid.extent.width - 132),
                                  y: below < grid.extent.height - 20 ? below : above)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            HStack(spacing: 12) {
                if pan != .zero {
                    control("scope", label: "回到中心") {
                        withAnimation(reduceMotion ? nil : .spring(duration: 0.32, bounce: 0.08)) {
                            hover = nil
                            pan = .zero
                        }
                    }
                }
                control("arrow.down.right.and.arrow.up.left", label: "收起全屏蜂窝", action: collapse)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.top, 20)
            .padding(.trailing, 26)
        }
        .onChange(of: apps.map(\.id)) { hover = nil; pan = .zero }
    }
}

private extension View {
    @ViewBuilder func hiveGlass() -> some View {
        if #available(macOS 26, *) {
            glassEffect(.regular.interactive(), in: Circle())
        } else {
            background(.regularMaterial, in: Circle())
        }
    }
}
