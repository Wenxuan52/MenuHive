import SwiftUI
import AppKit

struct SlotDrag {
    let source: Int
    let target: Int?
    let translation: CGSize

    init?(press: CanvasPress, end: CGPoint, grid: Honeycomb) {
        guard let index = grid.target(at: press.start, offset: press.origin) else { return nil }
        source = index
        target = grid.target(at: end, offset: press.origin)
        translation = CGSize(width: end.x - press.start.x, height: end.y - press.start.y)
    }
}

// One fixed input surface covers icons and the spaces between them. Hit-testing
// uses the same positions as drawing, even as the icons slide under the pointer.
struct PanSurface: NSViewRepresentable {
    let grid: Honeycomb
    @Binding var offset: CGPoint
    @Binding var hover: Int?
    var onBlank: (() -> Void)? = nil
    var onArrange: ((_ drag: SlotDrag, _ finished: Bool) -> Void)? = nil
    let open: (Int) -> Void

    func makeNSView(context: Context) -> CanvasView { CanvasView(frame: .zero) }
    func updateNSView(_ view: CanvasView, context: Context) { view.surface = self }
}

final class CanvasView: NSView {
    var surface: PanSurface?
    private var tracking: NSTrackingArea?
    private var press: CanvasPress?

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.inVisibleRect, .activeAlways, .mouseEnteredAndExited, .mouseMoved],
                                  owner: self, userInfo: nil)
        tracking = area
        addTrackingArea(area)
    }

    private func location(_ e: NSEvent) -> CGPoint { convert(e.locationInWindow, from: nil) }

    private func updatePointer(_ point: CGPoint) {
        guard let surface else { return }
        let hit = surface.grid.target(at:point, offset:surface.offset)
        if surface.hover != hit { surface.hover = hit }
        if !bounds.contains(point) { NSCursor.arrow.set() }
        else if surface.onArrange != nil { (hit == nil ? NSCursor.arrow : NSCursor.openHand).set() }
        else { (hit == nil ? NSCursor.openHand : NSCursor.pointingHand).set() }
    }

    override func mouseEntered(with event: NSEvent) { mouseMoved(with: event) }
    override func mouseMoved(with event: NSEvent) {
        if press == nil { updatePointer(location(event)) }
    }
    override func mouseExited(with event: NSEvent) {
        surface?.hover = nil
        if press == nil { NSCursor.arrow.set() }
    }

    override func mouseDown(with event: NSEvent) {
        guard let surface else { return }
        press = CanvasPress(start: location(event), origin: surface.offset)
    }

    override func mouseDragged(with event: NSEvent) {
        guard let surface, var input = press else { return }
        let end = location(event)
        let p = input.update(to: end, in: surface.grid)
        press = input
        guard input.dragged else { return }
        surface.hover = nil
        if let arrange = surface.onArrange {
            guard let drag = SlotDrag(press: input, end: end, grid: surface.grid) else { return }
            arrange(drag, false)
        } else {
            surface.offset = p
        }
        NSCursor.closedHand.set()
    }

    override func mouseUp(with event: NSEvent) {
        guard let surface, var input = press else { return }
        press = nil
        let end = location(event)
        let p = input.update(to: end, in: surface.grid)
        if let arrange = surface.onArrange {
            if input.dragged, let drag = SlotDrag(press: input, end: end, grid: surface.grid) {
                arrange(drag, true)
            }
        } else {
            surface.offset = p
        }
        updatePointer(end)
        if let index = input.click(at:end, in:surface.grid) {
            surface.open(index)
        } else if !input.dragged, surface.grid.target(at: input.start, offset: input.origin) == nil,
                  surface.grid.target(at: end, offset: surface.offset) == nil {
            surface.onBlank?()
        }
    }

    override func scrollWheel(with event: NSEvent) {
        guard let surface, press == nil, surface.onArrange == nil else { return }
        let factor: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 12
        surface.offset = surface.grid.clamped(CGPoint(x: surface.offset.x + factor * event.scrollingDeltaX,
                                                     y: surface.offset.y + factor * event.scrollingDeltaY))
        updatePointer(location(event))
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil {
            if press != nil { NSCursor.arrow.set() }
            press = nil
        }
        super.viewWillMove(toWindow: newWindow)
    }
}
