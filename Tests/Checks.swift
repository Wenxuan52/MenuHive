import SwiftUI

@main @MainActor struct Checks {
    static func main() throws {
        _ = NSApplication.shared
        let samples: [(String?,Badge)] = [
            (nil,.clear),("",.clear),("   ",.clear),("0",.clear),(" 3 ",.count("3")),
            ("０２",.count("2")),("99+",.count("99+")),("1,234",.count("1234")),
            ("•",.dot),("●",.dot),("!",.dot),("1.2K",.dot),("strange label",.dot),("0+",.dot)
        ]
        for (label,want) in samples { precondition(Badge(label:label) == want) }
        precondition(Badge.count("1234").short == "999+")
        precondition(Badge.unknown != Badge.clear && !Badge.unknown.active)
        Movement.layoutTests()
        let suite = "local.MenuHive.tests." + UUID().uuidString
        let prefs = UserDefaults(suiteName:suite)!
        defer { prefs.removePersistentDomain(forName:suite) }
        let model = HiveModel(preferences:prefs)
        precondition(model.layout == .honeycomb)
        let catalog = ApplicationFolders.entries()
        precondition(model.favorites.map(\.id) == TargetApp.suggested.filter { NSWorkspace.shared.urlForApplication(withBundleIdentifier:$0) != nil })
        // Keep these tests runnable on a clean Mac without the suggested apps.
        for entry in catalog where model.favorites.count < Honeycomb.baseCount {
            let app = TargetApp(id: entry.id, url: entry.url)
            if !model.isInHive(app) { model.addFavorite(app) }
        }
        precondition(model.apps.count == Honeycomb.baseCount)
        precondition(model.listStarIDs.isEmpty)
        for app in model.favorites { model.toggleListStar(app) }
        let cases: [Badge] = [.count("3"),.count("12"),.dot,.clear,.clear,.clear,.clear]
        var mock: [String: Badge] = [:]
        for (i,a) in model.apps.enumerated() { mock[a.id] = cases[i] }
        try StatusTests.run(catalog: catalog)
        // Multiple copies of the same app can be installed on one Mac.
        try migrationChecks(catalog.flatMap { [$0, $0] })
        let ids = Set(catalog.map(\.id))
        precondition(ids.contains("com.apple.mail"))
        precondition(ids.isDisjoint(with: ["com.apple.Safari", "com.microsoft.edgemac", "com.google.Chrome"]))
        precondition(ApplicationFolders.includes("com.t3tools.t3code"))
        print("Local application folders: \(ids.count) unique launchable bundles.")
        let originals = model.favorites.map(\.id)
        let entries = model.favorites.map { DockEntry(id:$0.id,url:$0.url,badge:mock[$0.id]!) }
        model.receive(.ready(entries),running:catalog)
        precondition(model.state.badges.values.filter(\.active).count == min(model.apps.count,3))
        precondition(HivePanel.size.height == Honeycomb.viewport.height + 49)
        precondition(NSImage(systemSymbolName:"circle.hexagongrid.fill", accessibilityDescription:nil) != nil)
        precondition(NSImage(systemSymbolName:"list.bullet", accessibilityDescription:nil) != nil)
        for symbol in ["magnifyingglass", "arrow.up.left.and.arrow.down.right", "arrow.down.right.and.arrow.up.left"] {
            precondition(NSImage(systemSymbolName:symbol, accessibilityDescription:nil) != nil)
        }
        try snapshot(model, name:"ready")
        model.state = .ready(Dictionary(uniqueKeysWithValues: originals.map { ($0, Badge.clear) }))
        let clear = try snapshot(model, name:"clear")
        model.state = .ready([:])
        let unknown = try snapshot(model, name:"unknown")
        model.state = .locked
        let locked = try snapshot(model, name:"locked")
        precondition(clear == unknown && clear == locked,
                     "Missing badges must not dim icons, add labels or resize the panel.")
        model.layout = .ordered
        precondition(HiveModel(preferences:prefs).layout == .ordered)
        model.receive(.locked,running:catalog)
        precondition(model.allApps.count >= ids.count)
        precondition(Set(model.apps.prefix(originals.count).map(\.id)) == Set(originals),
                     "Stars must stay on top without Accessibility access")
        try snapshot(model, name:"list")
        try searchChecks(model)
        model.receive(.ready(entries),running:catalog)
        if originals.count >= 3 {
            precondition(Array(model.apps.prefix(3).map(\.id)) == [originals[1], originals[0], originals[2]])
        }
        try snapshot(model, name:"list-ready")
        guard let outsider = catalog.first(where:{ !originals.contains($0.id) }) else { fatalError("Need a test app outside favorites") }
        let before = model.apps.prefix(originals.count).map(\.id)
        let many = DockEntry(id: outsider.id, url: outsider.url, badge:.count("1002"))
        let few = DockEntry(id:"test.few",url:URL(fileURLWithPath:"/Applications/Demo B.app"),badge:.count("7"))
        let dot = DockEntry(id:"test.dot",url:URL(fileURLWithPath:"/Applications/Demo A.app"),badge:.dot)
        model.receive(.ready(entries + [dot, few, many, outsider, many]), running:catalog)
        precondition(model.apps.prefix(originals.count).map(\.id) == before)
        precondition(model.apps.dropFirst(originals.count).prefix(3).map(\.id) == [outsider.id, few.id, dot.id])
        precondition(model.apps.filter { $0.id == outsider.id }.count == 1)
        precondition(model.favorites.map(\.id) == originals)
        let extra = model.apps[originals.count]
        let status = model.statusIcon
        model.toggleListStar(extra)
        precondition(model.isStarred(extra) && model.apps.first?.id == extra.id)
        precondition(!model.isInHive(extra) && model.statusIcon == status)
        model.toggleListStar(extra)
        precondition(!model.isStarred(extra) && model.apps[originals.count].id == extra.id)
        model.receive(.ready(entries + [outsider, few, dot]), running:catalog)
        precondition(model.apps.dropFirst(originals.count).prefix(2).map(\.id) == [few.id, dot.id])
        model.layout = .honeycomb
        precondition(model.apps.map(\.id) == originals)
        precondition(Badge.count("9").priority < Badge.count("12").priority)
        precondition(Badge.count("1").priority > Badge.dot.priority && Badge.dot.priority > Badge.unknown.priority)
        precondition(Badge.count("999+").priority < Badge.count("1001").priority)
        print("Passed: starred apps first, badge ranking per group, duplicates, star changes, clearing and fixed honeycomb.")

        model.hide()
        precondition(model.state == .waiting)
        print("Passed: \(samples.count) badge labels, 51 grid sizes, layout persistence, native click and pan, mixed/unknown/locked states, close cleanup. Loaded \(model.apps.count) local app icons. No Dock access.")
    }

    static func migrationChecks(_ catalog: [DockEntry]) throws {
        let suite = "local.MenuHive.upgrade." + UUID().uuidString
        let prefs = UserDefaults(suiteName: suite)!
        defer { prefs.removePersistentDomain(forName: suite) }
        // Pick seven distinct hive members and one independent list shortcut.
        var seen = Set<String>()
        let distinct = catalog.filter { seen.insert($0.id).inserted }
        let installed = Array(distinct.lazy.compactMap { TargetApp($0.id) }.prefix(8))
        precondition(installed.count == 8, "Migration requires eight distinct registered apps")
        let oldHive = installed.prefix(7).map(\.id)
        prefs.set(oldHive, forKey: "selectedBundleIDs")
        prefs.set(PanelLayout.ordered.rawValue, forKey: "panelLayout")

        let upgraded = HiveModel(preferences: prefs)
        precondition(upgraded.favorites.map(\.id) == oldHive, "Migration must preserve all seven hive positions")
        precondition(upgraded.listStarIDs == Set(oldHive))
        for app in upgraded.favorites { upgraded.toggleListStar(app) }
        precondition(upgraded.favorites.map(\.id) == oldHive && upgraded.failure == nil)
        let next = HiveModel(preferences: prefs)
        precondition(next.listStarIDs.isEmpty && next.favorites.map(\.id) == oldHive)

        let shortcut = installed[7]
        next.receive(.locked, running: catalog)
        next.toggleListStar(shortcut)
        precondition(next.apps.first?.id == shortcut.id && !next.isInHive(shortcut))
        let relaunched = HiveModel(preferences: prefs)
        relaunched.receive(.locked, running: [])
        precondition(relaunched.apps.first?.id == shortcut.id)
        precondition(relaunched.listStarIDs == [shortcut.id] && relaunched.favorites.map(\.id) == oldHive)
        try snapshot(relaunched, name:"list-only-star")
        relaunched.addFavorite(shortcut)
        relaunched.remove(shortcut)
        relaunched.restore()
        precondition(relaunched.listStarIDs == [shortcut.id])
        precondition(HiveModel(preferences: prefs).listStarIDs == [shortcut.id])
        print("Passed: star migration with duplicate catalog entries, independent zero stars, relaunch, shortcut access and hive restore.")
    }

    static func searchChecks(_ model: HiveModel) throws {
        let initial = model.allApps.map(\.id)
        let pins = model.favorites.map(\.id)
        model.searchText = ""
        precondition(model.apps.map(\.id) == initial)
        try snapshot(model, name: "search-empty")
        model.searchText = "　 "
        precondition(model.apps.map(\.id) == initial)
        model.searchText = "MaIl"
        precondition(model.apps.contains { $0.id == "com.apple.mail" })
        try snapshot(model, name: "search-mail")
        model.searchText = "unlikely-to-match-any-app-\(UUID())"
        precondition(model.apps.isEmpty && model.allApps.map(\.id) == initial)
        precondition(model.expandedApps.map(\.id).prefix(pins.count) == pins[...])
        precondition(Set(model.expandedApps.map(\.id)) == Set(initial) && model.expandedApps.count == initial.count)
        try snapshot(model, name: "search-none")

        let chat = TargetApp(id: "com.tencent.xinWeChat", url: URL(fileURLWithPath: "/Applications/WeChat.app"))
        let code = TargetApp(id: "com.t3tools.t3code", url: URL(fileURLWithPath: "/Applications/T3 Code (Beta).app"))
        for query in ["微信", "信", "We cHat", "ｗｅｃｈａｔ", "weixin"] {
            precondition(TargetApp.matching(query, in: [code,chat]).map(\.id) == [chat.id])
        }
        precondition(TargetApp.matching("t3code", in: [chat,code]).map(\.id) == [code.id])
        let a = DockEntry(id: "test.alpha", url: URL(fileURLWithPath: "/Applications/SearchDemo A.app"), badge: .count("3"))
        let b = DockEntry(id: "test.beta", url: URL(fileURLWithPath: "/Applications/SearchDemo B.app"), badge: .count("12"))
        model.searchText = "SearchDemo"
        model.receive(.ready([a,b]), running: [])
        precondition(model.apps.map(\.id) == [b.id,a.id])
        let stable = model.expandedApps.map(\.id)
        model.receive(.ready([DockEntry(id:a.id, url:a.url, badge:.count("27")),b]), running: [])
        precondition(model.apps.map(\.id) == [a.id,b.id] && model.searchText == "SearchDemo")
        precondition(model.expandedApps.map(\.id) == stable)
        let second = model.apps[1]
        model.toggleListStar(second)
        precondition(model.apps.map(\.id) == [b.id,a.id] && model.searchText == "SearchDemo")
        precondition(model.favorites.map(\.id) == pins && model.expandedApps.map(\.id) == stable)
        model.toggleListStar(second)
        precondition(model.apps.map(\.id) == [a.id,b.id] && model.expandedApps.map(\.id) == stable)
        model.layout = .honeycomb
        precondition(model.searchText == nil && model.apps.map(\.id) == pins)
        model.layout = .ordered
        model.searchText = "test"
        model.hide()
        precondition(model.searchText == nil && model.favorites.map(\.id) == pins)
        print("Passed: localized search without permissions, filtering, live rank, clearing on switch and close.")
    }

    @discardableResult static func snapshot(_ model: HiveModel, name: String) throws -> Data {
        let arg = CommandLine.arguments.dropFirst().first ?? ""
        let view = NSHostingView(rootView: HivePanel(model:model).background(Color(nsColor:.windowBackgroundColor)))
        view.frame = NSRect(origin:.zero,size:HivePanel.size)
        let window = NSWindow(contentRect:view.frame,styleMask:[.borderless],backing:.buffered,defer:false)
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        precondition((Movement.canvas(in:window) != nil) == (model.layout == .honeycomb || model.favoriteEdit != nil))
        func render(_ filename:String) throws -> Data {
            let image = view.bitmapImageRepForCachingDisplay(in:view.bounds)!
            view.cacheDisplay(in:view.bounds, to:image)
            let data = image.representation(using:.png,properties:[:])!
            if !arg.isEmpty {
                try data.write(to:URL(fileURLWithPath:arg).appendingPathComponent(filename + ".png"))
            }
            return data
        }
        let initial = try render(name)
        if name == "search-mail" {
            // Keep the same hosting view alive through dismissal. The animated
            // text field can still read its binding after searchText becomes nil.
            model.searchText = nil
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.20))
            view.layoutSubtreeIfNeeded()
            precondition(model.apps.count == model.allApps.count)
            _ = try render("search-closed")
        }
        if name == "ready" && model.apps.count==7 {
            Movement.nativeEvents(in:window)
            RunLoop.main.run(until:Date(timeIntervalSinceNow:0.15))
            view.layoutSubtreeIfNeeded()
            _ = try render("pan")
        }
        return initial
    }
}
