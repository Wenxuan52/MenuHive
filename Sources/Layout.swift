import Foundation
import CoreGraphics

enum PanelLayout: String { case honeycomb, ordered }

struct Honeycomb {
    static let baseCount = 1 + 6
    static let favoriteLimit = baseCount + 12
    static let viewport = CGSize(width: 334, height: 268)
    static let center = CGPoint(x: viewport.width / 2, y: viewport.height / 2)
    static let gap: CGFloat = 91
    static let step = gap * sqrt(3) / 2
    let points: [CGPoint]
    let spacing: CGFloat
    let extent: CGSize
    private let expanded: Bool
    var midpoint: CGPoint { CGPoint(x: extent.width / 2, y: extent.height / 2) }
    private let xBounds: ClosedRange<CGFloat>
    private let yBounds: ClosedRange<CGFloat>

    init(count: Int) {
        // Leave room for the upper-row badges and for hover scaling at two rings.
        let spacing = count > 7 ? 61 : Self.gap
        self.init(points: Self.slots(count: count, dx: spacing), spacing: spacing,
                  extent: Self.viewport, expanded: false)
    }

    private init(points: [CGPoint], spacing: CGFloat, extent: CGSize, expanded: Bool) {
        self.points = points
        self.spacing = spacing
        self.extent = extent
        self.expanded = expanded
        let xs = points.map(\.x) + [0], ys = points.map(\.y) + [0]
        xBounds = (-xs.max()!)...(-xs.min()!)
        yBounds = (-ys.max()!)...(-ys.min()!)
    }

    // Grow out from the same seven positions as the popover. A rounded
    // rectangle on a triangular lattice uses wide screens without distorting
    // the 60-degree angles or clipping the top and bottom rows.
    init(count: Int, fitting size: CGSize) {
        let width = max(1, size.width - 84)
        let height = max(1, size.height - 144)
        let aspect = width / height
        var slots = Self.slots(count: min(7, count), dx: 1)
        if count > 7 {
            let radius = Int(ceil(sqrt(Double(count)))) + 1
            var candidates: [(p: CGPoint, score: CGFloat)] = []
            for row in -radius...radius {
                let y = CGFloat(row) * sqrt(3) / 2
                for col in -radius...radius {
                    let x = CGFloat(col) + (row.isMultiple(of: 2) ? 0 : 0.5)
                    guard x*x + y*y > 1.01 else { continue }
                    let u = abs(x / aspect), v = abs(y)
                    candidates.append((CGPoint(x: x, y: y), u*u*u + v*v*v))
                }
            }
            candidates.sort { a, b in
                if a.score != b.score { return a.score < b.score }
                // For partially filled rows, prefer opposite corners in pairs.
                let lhs = (abs(a.p.y), a.p.x*a.p.y, a.p.y, a.p.x)
                let rhs = (abs(b.p.y), b.p.x*b.p.y, b.p.y, b.p.x)
                return lhs < rhs
            }
            slots += candidates.prefix(count - 7).map(\.p)
        }
        let dx = slots.map { abs($0.x) }.max() ?? 0
        let dy = slots.map { abs($0.y) }.max() ?? 0
        let step = min(162, width / (2*dx + 1), height / (2*dy + 1))
        self.init(points: slots.map { CGPoint(x: $0.x*step, y: $0.y*step) },
                  spacing: step, extent: size, expanded: true)
    }

    private static func slots(count: Int, dx:CGFloat) -> [CGPoint] {
        let dy = dx * sqrt(3) / 2
        let ring: [CGPoint] = [.init(x:-dx,y:0), .init(x:dx,y:0),
                               .init(x:-dx/2,y:-dy), .init(x:dx/2,y:-dy),
                               .init(x:-dx/2,y:dy), .init(x:dx/2,y:dy)]
        switch count {
        case 0: return []
        case 1: return [.zero]
        case 2: return [.init(x:-dx/2,y:0),.init(x:dx/2,y:0)]
        case 3: return [.init(x:0,y:-2*dy/3),.init(x:-dx/2,y:dy/3),.init(x:dx/2,y:dy/3)]
        case 4: return [.init(x:0,y:-dy),.init(x:-dx/2,y:0),.init(x:dx/2,y:0),.init(x:0,y:dy)]
        case 5: return [.zero] + ring.suffix(4)
        case 6: return ring
        default: break
        }
        // Keep the original seven in their familiar places, then fill each outer hexagon.
        var result: [CGPoint] = [.zero] + ring
        var radius = 2
        while result.count < count {
            var q = 0, r = -radius
            for (dq,dr) in [(1,0),(0,1),(-1,1),(-1,0),(0,-1),(1,-1)] {
                for _ in 0..<radius {
                    result.append(.init(x: dx * (CGFloat(q) + CGFloat(r)/2), y: dy * CGFloat(r)))
                    if result.count == count { return result }
                    q += dq
                    r += dr
                }
            }
            radius += 1
        }
        return result
    }

    func clamped(_ delta: CGPoint) -> CGPoint {
        .init(x: min(max(delta.x, xBounds.lowerBound), xBounds.upperBound),
              y: min(max(delta.y, yBounds.lowerBound), yBounds.upperBound))
    }

    struct Tile {
        let position: CGPoint
        let diameter: CGFloat
    }

    func tile(_ index: Int, at offset: CGPoint) -> Tile {
        let x = points[index].x + offset.x, y = points[index].y + offset.y
        let distance = hypot(x,y)
        let position = CGPoint(x: midpoint.x + x, y: midpoint.y + y)
        if expanded {
            let lift = max(0, 1 - distance / (spacing * 2.5))
            return Tile(position: position, diameter: spacing * (0.80 + 0.12 * lift))
        }
        let centerBoost = max(0, 1 - distance / (spacing * 1.3))
        let edge = min(Self.center.x - abs(x), Self.center.y - abs(y))
        let size = (63 + 16 * centerBoost - 16 * max(0, min(1, (45 - edge) / 45))) * spacing / Self.gap
        return Tile(position: position, diameter:size)
    }

    func target(at point: CGPoint, offset: CGPoint) -> Int? {
        guard CGRect(origin:.zero, size:extent).contains(point) else { return nil }
        return points.indices.first { index in
            let t = tile(index, at:offset)
            return hypot(point.x - t.position.x, point.y - t.position.y) <= t.diameter / 2 + 3
        }
    }
}

// Once a drag starts, even returning to the starting icon cannot launch it.
struct CanvasPress {
    let start: CGPoint
    let origin: CGPoint
    private(set) var dragged = false

    init(start: CGPoint, origin: CGPoint) {
        self.start = start
        self.origin = origin
    }

    mutating func update(to p: CGPoint, in grid: Honeycomb) -> CGPoint {
        let dx = p.x - start.x, dy = p.y - start.y
        dragged = dragged || hypot(dx, dy) >= 5
        return dragged ? grid.clamped(.init(x:origin.x+dx, y:origin.y+dy)) : origin
    }

    func click(at point: CGPoint, in grid: Honeycomb) -> Int? {
        guard !dragged, let index = grid.target(at:start, offset:origin),
              grid.target(at:point, offset:origin) == index else { return nil }
        return index
    }
}
