import AppKit

// A favorite occupies one hexagon. Only active IDs outside that set
// contribute to the separate corner indicator, regardless of list filtering.
struct StatusIcon: Equatable {
    static let size = NSSize(width: 24, height: 20)
    let cells: [Bool]
    let hasOther: Bool
    let label: String

    init(favorites: [TargetApp], active: Set<String>) {
        cells = favorites.map { active.contains($0.id) }
        hasOther = !active.isSubset(of: favorites.map(\.id))
        var names = favorites.filter { active.contains($0.id) }.map(\.name)
        if hasOther { names.append("其他应用") }
        label = names.isEmpty ? "蜂窝提醒" : "蜂窝提醒，" + names.joined(separator: "、") + "有提醒"
    }

    // The panel's Y axis points down. NSImage draws up from the lower left.
    // Keep the corner free even when all twelve outer slots are occupied.
    private var centers: [CGPoint] {
        let grid = Honeycomb(count: cells.isEmpty ? Honeycomb.baseCount : cells.count)
        let step: CGFloat = cells.count > Honeycomb.baseCount ? 4 : 6
        return grid.points.map {
            CGPoint(x: 11 + $0.x * step / grid.spacing, y: 10 - $0.y * step / grid.spacing)
        }
    }

    // Point-up hexagons share parallel edges on the panel's triangular lattice.
    static func hexagon(at p: CGPoint, radius r: CGFloat) -> NSBezierPath {
        let x = r * sqrt(3) / 2
        let path = NSBezierPath()
        path.move(to: CGPoint(x: p.x, y: p.y + r))
        path.line(to: CGPoint(x: p.x + x, y: p.y + r/2))
        path.line(to: CGPoint(x: p.x + x, y: p.y - r/2))
        path.line(to: CGPoint(x: p.x, y: p.y - r))
        path.line(to: CGPoint(x: p.x - x, y: p.y - r/2))
        path.line(to: CGPoint(x: p.x - x, y: p.y + r/2))
        path.close()
        return path
    }

    func makeImage() -> NSImage {
        let points = centers
        let twoRings = cells.count > Honeycomb.baseCount
        let colored = hasOther || cells.contains(true)
        let image = NSImage(size: Self.size, flipped: false) { _ in
            let ink: NSColor = colored ? .labelColor : .black
            for (i, point) in points.enumerated() {
                let active = !cells.isEmpty && cells[i]
                let radius: CGFloat = twoRings ? 1.78 : (i == 0 ? 3.05 : 2.8)
                (active ? NSColor.systemRed : ink).setFill()
                Self.hexagon(at: point, radius: radius + (active ? 0.12 : 0)).fill()
            }
            if hasOther {
                NSColor.systemRed.setFill()
                NSBezierPath(ovalIn: NSRect(x: 18.35, y: 14.35, width: 5.3, height: 5.3)).fill()
            }
            return true
        }
        image.isTemplate = !colored
        if colored { image.cacheMode = .never }
        return image
    }

    @MainActor func apply(to button: NSStatusBarButton) {
        button.imageScaling = .scaleNone
        button.image = makeImage()
        button.toolTip = label
        button.setAccessibilityLabel(label)
    }
}
