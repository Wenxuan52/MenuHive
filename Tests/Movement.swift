import SwiftUI

@MainActor enum Movement {
    static func layoutTests() {
        expandedLayoutTests()
        for n in 0...50 {
            let grid = Honeycomb(count:n)
            precondition(grid.points.count == n)
            for (i,a) in grid.points.enumerated() {
                let pan = grid.clamped(.init(x:-a.x,y:-a.y))
                precondition(grid.target(at:Honeycomb.center, offset:pan) == i)
                let tile = grid.tile(i,at:.zero)
                if n <= 7 {
                    precondition(abs(a.x) + tile.diameter/2 + 10 < Honeycomb.center.x)
                    precondition(abs(a.y) + tile.diameter/2 + 10 < Honeycomb.center.y)
                }
                for b in grid.points.dropFirst(i+1) {
                    precondition(hypot(a.x-b.x, a.y-b.y) >= grid.spacing - 0.01)
                }
            }
        }
        let grid = Honeycomb(count:7)
        precondition(grid.clamped(.init(x:10000,y:-10000)) == CGPoint(x: Honeycomb.gap, y:-Honeycomb.step))
        var gesture = CanvasPress(start:Honeycomb.center,origin:.zero)
        let shifted = CGPoint(x:Honeycomb.center.x+20,y:Honeycomb.center.y)
        _ = gesture.update(to:shifted,in:grid)
        _ = gesture.update(to:Honeycomb.center,in:grid)
        precondition(gesture.click(at:Honeycomb.center,in:grid) == nil)
    }

    static func expandedLayoutTests() {
        let positions = Honeycomb(count: 7)
        for size in [CGSize(width: 1512, height: 982), CGSize(width: 1280, height: 720),
                     CGSize(width: 900, height: 1440), CGSize(width: 1920, height: 1080)] {
            for total in [0, 1, 2, 3, 4, 5, 6, 7, 8, 19, 104, 105, 198, 400] {
                let grid = Honeycomb(count: total, fitting: size)
                precondition(grid.points.count == total)
                for i in grid.points.indices {
                    let t = grid.tile(i, at: .zero)
                    let r = t.diameter / 2
                    precondition(t.position.x - r >= 41 && t.position.x + r < size.width - 41)
                    precondition(t.position.y - r >= 71 && t.position.y + r < size.height - 71)
                    precondition(grid.target(at: t.position, offset: .zero) == i)
                    let pan = grid.clamped(CGPoint(x: -grid.points[i].x, y: -grid.points[i].y))
                    precondition(grid.target(at: grid.midpoint, offset: pan) == i)
                    if total >= 7 && i < 7 {
                        let p = positions.points[i], q = grid.points[i]
                        precondition(abs(q.x / grid.spacing - p.x / positions.spacing) < 0.001)
                        precondition(abs(q.y / grid.spacing - p.y / positions.spacing) < 0.001)
                    }
                    for point in grid.points.prefix(i) {
                        let p = grid.points[i]
                        precondition(hypot(point.x - p.x, point.y - p.y) >= grid.spacing - 0.01)
                    }
                }
            }
        }
        print("Passed: all-app grid bounds, spacing, center positions and hit targets for 1–400 icons.")
    }

    static func canvas(in window: NSWindow) -> CanvasView? {
        func descend(_ v:NSView) -> CanvasView? {
            if let found = v as? CanvasView { return found }
            for child in v.subviews {
                if let found = descend(child) { return found }
            }
            return nil
        }
        return descend(window.contentView!)
    }

    static func arrangeAcrossRings(model: HiveModel) {
        let view = NSHostingView(rootView: HivePanel(model: model))
        view.frame = NSRect(origin: .zero, size: HivePanel.size)
        let window = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        let canvas = canvas(in: window)!
        let surface = canvas.surface!
        precondition(surface.onArrange != nil)
        let start = Honeycomb.center
        let end = surface.grid.tile(18, at: .zero).position
        let ids = model.favorites.map(\.id)
        func mouse(_ type: NSEvent.EventType, at p: CGPoint) {
            let e = NSEvent.mouseEvent(with: type, location: canvas.convert(p, to: nil), modifierFlags: [],
                                      timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                      context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!
            switch type {
            case .leftMouseDown: canvas.mouseDown(with: e)
            case .leftMouseDragged: canvas.mouseDragged(with: e)
            case .leftMouseUp: canvas.mouseUp(with: e)
            default: fatalError()
            }
        }
        mouse(.leftMouseDown, at: start)
        mouse(.leftMouseDragged, at: .zero)
        mouse(.leftMouseUp, at: .zero)
        precondition(model.favorites.map(\.id) == ids && surface.offset == .zero)
        mouse(.leftMouseDown, at: start)
        mouse(.leftMouseDragged, at: end)
        mouse(.leftMouseUp, at: end)
        var expected = ids
        expected.swapAt(0, 18)
        precondition(model.favorites.map(\.id) == expected && surface.offset == .zero)
    }

    static func nativeEvents(in window:NSWindow) {
        let canvas = canvas(in:window)!
        precondition(canvas.bounds.size == Honeycomb.viewport)
        var hits:[Int] = []
        let surface = canvas.surface!
        canvas.surface = PanSurface(grid: surface.grid, offset: surface.$offset, hover: surface.$hover) { hits.append($0) }
        let mid = Honeycomb.center
        let root = window.contentView!
        let hit = root.hitTest(canvas.convert(mid, to: root.superview))
        precondition(hit === canvas, "Canvas does not receive clicks: \(String(describing:hit))")
        func event(_ type:NSEvent.EventType, _ x:CGFloat, _ y:CGFloat) {
            let point = canvas.convert(CGPoint(x:x,y:y),to:nil)
            let e = NSEvent.mouseEvent(with:type,location:point,modifierFlags:[],timestamp:ProcessInfo.processInfo.systemUptime,
                                        windowNumber:window.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1)!
            switch type {
            case .leftMouseDown: canvas.mouseDown(with:e)
            case .leftMouseDragged: canvas.mouseDragged(with:e)
            case .leftMouseUp: canvas.mouseUp(with:e)
            default: fatalError()
            }
        }
        event(.leftMouseDown,mid.x,mid.y)
        event(.leftMouseUp,mid.x+2,mid.y+1)
        precondition(hits == [0])
        event(.leftMouseDown,mid.x,mid.y)
        event(.leftMouseDragged,mid.x+60,mid.y+15)
        event(.leftMouseDragged,mid.x,mid.y)
        event(.leftMouseUp,mid.x,mid.y)
        precondition(hits == [0] && canvas.surface?.offset == .zero)
        event(.leftMouseDown,12,12)
        event(.leftMouseDragged,12+Honeycomb.gap,12)
        event(.leftMouseUp,12+Honeycomb.gap,12)
        precondition(hits == [0] && canvas.surface?.offset.x == Honeycomb.gap)
        event(.leftMouseDown,mid.x,mid.y)
        event(.leftMouseUp,mid.x,mid.y)
        precondition(hits == [0,1])
        event(.leftMouseDown,mid.x,mid.y)
        event(.leftMouseDragged,mid.x-50,mid.y+44)
        event(.leftMouseUp,mid.x-50,mid.y+44)
        precondition(hits == [0,1] && canvas.surface?.offset == CGPoint(x:Honeycomb.gap-50,y:44))
    }
}
