import SwiftUI

@MainActor enum StatusTests {
    static func run(catalog: [DockEntry]) throws {
        let key = "local.MenuHive.indicator." + UUID().uuidString
        let prefs = UserDefaults(suiteName: key)!
        defer { prefs.removePersistentDomain(forName: key) }
        let model = HiveModel(preferences: prefs)
        var seen = Set(model.favorites.map(\.id))
        let extra = catalog.filter { seen.insert($0.id).inserted }.prefix(22).map {
            TargetApp(id: $0.id, url: $0.url)
        }
        var added = 0
        func addNext() {
            model.addFavorite(extra[added])
            added += 1
        }
        while model.favorites.count < 7 { addNext() }
        let pins = model.favorites.map(\.id)
        model.remove(model.favorites[0])
        precondition(model.favorites.map(\.id) == pins && model.failure != nil)
        model.failure = nil
        let frame = CGRect(x: 0, y: 0, width: 28, height: 24)
        let window = NSWindow(contentRect: frame, styleMask: .borderless, backing: .buffered, defer: false)
        let button = NSStatusBarButton(frame: frame)
        window.isOpaque = false
        window.backgroundColor = .clear
        button.isBordered = false
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleNone
        button.title = ""
        window.contentView = button
        let hex = StatusIcon.hexagon(at: .zero, radius: 1)
        // AppKit can include an explicit line back to the start before closePath.
        precondition((7...8).contains(hex.elementCount) && hex.contains(.zero))
        precondition(!hex.contains(CGPoint(x: 0.93, y: 0)) && hex.contains(CGPoint(x: 0, y: 0.93)))
        var displayed = model.statusIcon
        model.statusChanged = { displayed = $0 }
        func entry(_ app: TargetApp, _ badge: Badge) -> DockEntry {
            DockEntry(id: app.id, url: app.url, badge: badge)
        }
        let other = extra.last!
        let outsider = entry(other, .count("19"))
        let excluded = ["com.apple.Safari", "com.microsoft.edgemac", "local.recordtool.MenuHive"].map {
            DockEntry(id: $0, url: other.url, badge: .count("81"))
        }
        precondition(model.refreshInterval == 15)
        for n in 7...19 {
            if n > 7 { addNext() }
            let fav = model.favorites
            precondition(fav.count == n && fav.prefix(7).map(\.id) == pins)
            let grid = Honeycomb(count: n)
            for index in fav.indices {
                let active = entry(fav[index], index.isMultiple(of: 2) ? .dot : .count("7"))
                model.finishRead(.ready(excluded + [active, active, entry(fav[index], .clear)]))
                precondition(displayed.cells == fav.indices.map { $0 == index } && !displayed.hasOther)
                precondition(displayed == model.statusIcon)
                try verifyPixels(displayed, on: button, grid: grid, name: nil)
            }
            model.finishRead(.ready([outsider]))
            precondition(displayed.hasOther && !displayed.cells.contains(true))
            try verifyPixels(displayed, on: button, grid: grid, name: "other")
            var selected = [entry(fav[0], .count("1")),entry(fav[5], .dot)]
            if n > 7 { selected.append(entry(fav[n-1], .count("3"))) }
            model.finishRead(.ready(selected))
            try verifyPixels(displayed, on: button, grid: grid, name: "favorites")
            model.finishRead(.ready(selected + [outsider]))
            precondition(displayed.hasOther && displayed.cells[0] && displayed.cells[5])
            try verifyPixels(displayed, on: button, grid: grid, name: "both")
            model.finishRead(.ready(fav.map { entry($0, .unknown) } + [entry(other, .clear)]))
            precondition(!displayed.hasOther && !displayed.cells.contains(true))
            try verifyPixels(displayed, on: button, grid: grid, name: "none")
            precondition(model.state == .waiting, "Background reads may not repopulate panel details")
        }
        let before = model.favorites
        let last = before.count - 1
        let first = entry(before[0], .count("3"))
        model.receive(.ready([first, outsider]), running: catalog)
        model.layout = .ordered
        precondition(model.listStarIDs.isEmpty && displayed.hasOther && displayed.cells[0])
        let originalIcon = displayed
        let expanded = model.expandedApps.map(\.id)
        for app in before + [other] { model.toggleListStar(app) }
        precondition(model.listStarIDs.count == 20 && model.apps.first?.id == other.id)
        precondition(model.favoriteEdit == nil && model.favorites.map(\.id) == before.map(\.id))
        precondition(displayed == originalIcon && model.statusIcon == originalIcon)
        precondition(model.expandedApps.map(\.id) == expanded)
        model.toggleListStar(before[0])
        precondition(!model.isStarred(before[0]) && displayed.cells[0])
        let listStars = model.listStarIDs
        model.searchText = "no-such-app-\(UUID())"
        precondition(model.apps.isEmpty && displayed.cells[0] && displayed.hasOther)
        model.addFavorite(other)
        guard case .replace(let pending) = model.favoriteEdit else { fatalError("20th must allow replacement") }
        precondition(pending.id == other.id && model.favorites.count == 19)
        try Checks.snapshot(model, name: "replace-19")
        model.favoriteEdit = nil
        precondition(model.favorites.map(\.id) == before.map(\.id))
        model.addFavorite(other, replacing: true)
        model.replaceFavorite(at: last)
        precondition(model.favorites[last].id == other.id && displayed.cells[last] && !displayed.hasOther)
        precondition(model.favorites.dropLast().map(\.id) == before.dropLast().map(\.id))
        model.layout = .honeycomb
        model.receive(.ready([first]), running: catalog)
        model.favoriteEdit = .arrange
        try Checks.snapshot(model, name: "arrange-19")
        Movement.arrangeAcrossRings(model: model)
        precondition(model.favorites[last].id == before[0].id && displayed.cells[last] && !displayed.cells[0])
        precondition(prefs.stringArray(forKey: "selectedBundleIDs") == model.favorites.map(\.id))
        model.favoriteEdit = nil
        model.receive(.ready(model.favorites.map { entry($0, .count("1099")) }), running: catalog)
        try Checks.snapshot(model, name: "badges-19")
        model.hide()
        precondition(displayed.cells.allSatisfy { $0 } && model.state == .waiting)
        model.finishRead(.locked)
        precondition(!displayed.cells.contains(true) && !displayed.hasOther)
        model.finishRead(.ready([outsider]))
        precondition(displayed.cells[0] && !displayed.hasOther)
        let oldOrder = model.favorites.map(\.id)
        model.remove(other)
        precondition(displayed.hasOther && !displayed.cells.contains(true))
        precondition(model.listStarIDs == listStars && model.isStarred(other))
        precondition(model.favorites.first?.id == oldOrder.last)
        precondition(model.favorites.dropFirst().map(\.id) == Array(oldOrder.dropFirst().dropLast()))
        model.finishRead(.unavailable)
        precondition(!displayed.hasOther)
        precondition(!window.isVisible)
        print("Passed: 7–19 slots, native light/dark status buttons, separate corner, hidden panel, replacement and drag swap.")
    }

    static func verifyPixels(_ icon: StatusIcon, on button: NSStatusBarButton, grid: Honeycomb, name: String?) throws {
        icon.apply(to: button)
        let path = CommandLine.arguments.dropFirst().first ?? ""
        for dark in [false, true] {
            button.window?.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            button.layoutSubtreeIfNeeded()
            let bmp = button.bitmapImageRepForCachingDisplay(in: button.bounds)!
            button.cacheDisplay(in: button.bounds, to: bmp)
            let sx = CGFloat(bmp.pixelsWide) / button.bounds.width
            let sy = CGFloat(bmp.pixelsHigh) / button.bounds.height
            func red(_ x: CGFloat, _ y: CGFloat) -> Bool {
                let color = bmp.colorAt(x: Int(x*sx), y: Int(y*sy))!.usingColorSpace(.sRGB)!
                // AppKit dims an inactive window's monochrome template to half opacity.
                let minimumAlpha: CGFloat = button.image?.isTemplate == true ? 0.35 : 0.55
                precondition(color.alphaComponent > minimumAlpha, "Missing dot at \(x),\(y)")
                return color.redComponent > 0.65 && color.greenComponent < 0.55 && color.blueComponent < 0.55
            }
            let n = icon.cells.count
            if let name, [7,8,12,19].contains(n), !path.isEmpty {
                let filename = "menu-\(n)-\(name)-\(dark ? "dark":"light").png"
                try bmp.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path).appendingPathComponent(filename))
            }
            let unit = (n > 7 ? 4.0 : 6.0) / grid.spacing
            for (i, p) in grid.points.enumerated() {
                let active = red(13 + p.x*unit, 12 + p.y*unit)
                precondition(active == icon.cells[i], "Wrong color in \(n) slots at \(i)")
            }
            if icon.hasOther {
                precondition(red(23, 5))
            } else {
                let corner = bmp.colorAt(x: Int(23*sx), y: Int(5*sy))!
                precondition(corner.alphaComponent < 0.1)
            }
        }
    }
}
