import AppKit
import ApplicationServices
import SwiftUI
import UniformTypeIdentifiers

struct TargetApp: Identifiable {
    let id: String
    let url: URL
    let name: String
    let icon: NSImage
    private let searchNames: [String]

    static let suggested = [
        "com.tencent.xinWeChat", "com.microsoft.Outlook", "com.microsoft.teams2",
        "notion.id", "com.t3tools.t3code", "com.tinyspeck.slackmacgap", "com.tencent.meeting"
    ]

    @MainActor init?(_ id: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return nil }
        self.init(id:id, url:url)
    }

    @MainActor init(id: String, url: URL) {
        let aliases = ["com.microsoft.Outlook":"Outlook", "com.microsoft.teams2":"Teams", "com.tencent.xinWeChat":"微信",
                       "com.tencent.meeting":"腾讯会议", "com.t3tools.t3code":"T3 Code",
                       "com.electron.lark":"飞书", "com.apple.MobileSMS":"信息", "com.apple.mail":"邮件"]
        self.id = id
        self.url = url
        name = aliases[id] ?? FileManager.default.displayName(atPath: url.path)
        icon = NSWorkspace.shared.icon(forFile: url.path)

        // Keep the native filename as well as the localized label (e.g. WeChat / 微信).
        var names = Set([name, url.deletingPathExtension().lastPathComponent])
        if name.unicodeScalars.contains(where: { $0.properties.isIdeographic }),
           let pinyin = name.applyingTransform(.mandarinToLatin, reverse: false) {
            names.insert(pinyin)
        }
        searchNames = names.map(Self.searchKey)
    }

    private static func searchKey(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .filter { !$0.isWhitespace }
    }

    static func matching(_ query: String?, in apps: [TargetApp]) -> [TargetApp] {
        guard let query else { return apps }
        let key = searchKey(query)
        guard !key.isEmpty else { return apps }
        return apps.filter { app in app.searchNames.contains { $0.contains(key) } }
    }
}

@MainActor final class HiveModel: ObservableObject {
    enum FavoriteEdit {
        case arrange
        case replace(TargetApp)
    }

    @Published var favoriteEdit: FavoriteEdit?
    @Published private(set) var allApps: [TargetApp]
    // nil closes the field, while an empty string keeps it open with all apps visible.
    @Published var searchText: String?
    var apps: [TargetApp] {
        layout == .honeycomb || favoriteEdit != nil ? favorites : TargetApp.matching(searchText, in: allApps)
    }
    // Expanding always shows the whole catalog. Keep the center and the outer
    // slots stable when a badge changes or the small list is filtered.
    var expandedApps: [TargetApp] {
        let pins = Set(favorites.map(\.id))
        return favorites + allApps.filter { !pins.contains($0.id) }.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id < $1.id : order == .orderedAscending
        }
    }
    // Honeycomb membership and position are independent of list ranking.
    @Published private(set) var favorites: [TargetApp]
    @Published private(set) var listStarIDs: Set<String>
    @Published var layout: PanelLayout {
        didSet {
            if layout == .honeycomb { searchText = nil }
            preferences.set(layout.rawValue, forKey: "panelLayout")
        }
    }
    private let preferences: UserDefaults
    @Published var state = DockResult.waiting
    @Published var failure: String?
    var close: () -> Void = {}
    var reopen: () -> Void = {}
    var expand: () -> Void = {}
    var statusChanged: (StatusIcon) -> Void = { _ in }
    private var activeIDs = Set<String>()
    var statusIcon: StatusIcon { StatusIcon(favorites: favorites, active: activeIDs) }
    private var currentRead: Task<DockScan, Never>?
    private var visible = false
    var refreshInterval: TimeInterval { visible ? 2 : 15 }
    private var catalogRead: Task<[DockEntry], Never>?
    private var installed = [DockEntry]()
    private var discovered = [DockEntry]()
    private var catalogUpdated: TimeInterval = 0
    private static let hiveKey = "selectedBundleIDs"
    private static let starsKey = "listStarredBundleIDs"

    init(preferences: UserDefaults = .standard) {
        self.preferences = preferences
        let savedLayout = preferences.string(forKey: "panelLayout")
        layout = PanelLayout(rawValue: savedLayout ?? "") ?? .honeycomb
        let savedHive = preferences.stringArray(forKey: Self.hiveKey)
        let ids = savedHive ?? TargetApp.suggested
        var seen = Set<String>()
        let installedPins = ids.filter { ApplicationFolders.includes($0) && seen.insert($0).inserted }.compactMap(TargetApp.init)
        let pins = Array(installedPins.prefix(Honeycomb.favoriteLimit))
        favorites = pins
        allApps = pins
        if let savedStars = preferences.stringArray(forKey: Self.starsKey) {
            listStarIDs = Set(savedStars.filter(ApplicationFolders.includes))
        } else {
            // In 0.5.1 stars were aliases for hive membership. Import once.
            // A saved empty array is intentional and must survive relaunches.
            let upgrading = savedHive != nil || savedLayout != nil
            let initialStars = upgrading ? pins.map(\.id) : []
            listStarIDs = Set(initialStars)
            preferences.set(initialStars, forKey: Self.starsKey)
        }
    }

    func show() {
        guard !visible else { return }
        visible = true
        state = .waiting
        loadCatalog()
        refresh()
    }

    func hide() {
        visible = false
        favoriteEdit = nil
        searchText = nil
        state = .waiting
        discovered = []
        allApps = favorites
        failure = nil
    }

    func loadCatalog(force: Bool = false) {
        guard catalogRead == nil, force || installed.isEmpty || ProcessInfo.processInfo.systemUptime - catalogUpdated > 60 else {
            if visible { rebuildList() }
            return
        }
        let job = Task.detached(priority:.utility) { ApplicationFolders.entries() }
        catalogRead = job
        Task {
            installed = await job.value
            catalogUpdated = ProcessInfo.processInfo.systemUptime
            catalogRead = nil
            if visible { rebuildList() }
        }
    }

    // Standard, visible apps provide a useful launcher before AX access is granted.
    // No badge is inferred from an app simply being open.
    private func runningApps() -> [DockEntry] {
        NSWorkspace.shared.runningApplications.compactMap { app -> DockEntry? in
            guard app.activationPolicy == .regular, !app.isTerminated,
                  let id = app.bundleIdentifier, ApplicationFolders.includes(id),
                  let url = app.bundleURL else { return nil }
            return DockEntry(id:id, url:url, badge:.unknown)
        }.sorted { $0.id < $1.id }
    }

    func refresh() {
        guard currentRead == nil else { return }
        guard AXIsProcessTrusted() else {
            finishRead(.locked)
            return
        }
        let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first?.processIdentifier ?? 0
        let task = Task.detached(priority: visible ? .userInitiated : .utility) { DockReader.read(pid: pid) }
        currentRead = task
        Task {
            let result = await task.value
            currentRead = nil
            finishRead(result)
        }
    }

    // Reads can finish across a show/hide transition. Only the open panel
    // needs running applications, icons, names, or the complete sorted list.
    func finishRead(_ scan: DockScan) {
        receive(scan, running: visible ? runningApps() : nil)
    }

    func receive(_ scan: DockScan, running: [DockEntry]?) {
        var next: DockResult
        var current: [DockEntry] = []
        switch scan {
        case .ready(let entries):
            current = entries
            var badges = [String:Badge]()
            for entry in entries where ApplicationFolders.includes(entry.id) {
                // A recent item can duplicate the running application's Dock tile.
                let stored = badges[entry.id]
                if stored == nil || (stored == .unknown && entry.badge != .unknown) || entry.badge.priority > (stored ?? .unknown).priority {
                    badges[entry.id] = entry.badge
                }
            }
            next = .ready(badges)
        case .locked: next = .locked
        case .unavailable: next = .unavailable
        }
        let active = Set(next.badges.compactMap { $0.value.active ? $0.key : nil })
        if active != activeIDs {
            activeIDs = active
            statusChanged(statusIcon)
        }
        guard let running else { return }
        current += running
        let sameApps = current.elementsEqual(discovered) { $0.id == $1.id && $0.url == $1.url }
        guard next != state || !sameApps else { return }
        discovered = current
        if next != state { state = next }
        rebuildList()
    }

    func rebuildList() {
        let cache = Dictionary(uniqueKeysWithValues: allApps.map { ($0.id, $0) })
        var known = [String:TargetApp]()
        for entry in discovered + installed where known[entry.id] == nil && ApplicationFolders.includes(entry.id) {
            if let cached = cache[entry.id], cached.url == entry.url { known[entry.id] = cached }
            else { known[entry.id] = TargetApp(id:entry.id, url:entry.url) }
        }
        for pin in favorites where known[pin.id] == nil { known[pin.id] = pin }
        let stars = listStarIDs
        // Keep registered apps outside the standard folders accessible after they quit.
        for id in stars where known[id] == nil { known[id] = TargetApp(id) }
        let badges = state.badges
        let sorted = known.values.sorted { a,b in
            let aPinned = stars.contains(a.id)
            let bPinned = stars.contains(b.id)
            if aPinned != bPinned { return aPinned }
            let x = (badges[a.id] ?? .unknown).priority
            let y = (badges[b.id] ?? .unknown).priority
            if x != y { return x > y }
            let comparison = a.name.localizedStandardCompare(b.name)
            return comparison == .orderedSame ? a.id < b.id : comparison == .orderedAscending
        }
        if !sorted.elementsEqual(allApps, by: { $0.id == $1.id && $0.url == $1.url }) {
            allApps = sorted
        }
    }

    func requestAccess() {
        close()
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func open(_ app: TargetApp) {
        failure = nil
        let options = NSWorkspace.OpenConfiguration()
        options.activates = true
        options.createsNewApplicationInstance = false
        NSWorkspace.shared.openApplication(at: app.url, configuration: options) { [weak self] _, error in
            Task { @MainActor in
                if error == nil { self?.close() }
                else { self?.failure = "无法打开\(app.name)，请检查应用是否仍在。" }
            }
        }
    }

    func isStarred(_ app: TargetApp) -> Bool { listStarIDs.contains(app.id) }

    func toggleListStar(_ app: TargetApp) {
        guard ApplicationFolders.includes(app.id) else { return }
        if isStarred(app) { listStarIDs.remove(app.id) }
        else { listStarIDs.insert(app.id) }
        preferences.set(listStarIDs.sorted(), forKey: Self.starsKey)
        rebuildList()
    }

    private func update(_ next: [TargetApp]) {
        guard next.count <= Honeycomb.favoriteLimit, Set(next.map(\.id)).count == next.count else { return }
        favorites = next
        statusChanged(statusIcon)
        preferences.set(next.map(\.id), forKey: Self.hiveKey)
        failure = nil
        rebuildList()
    }

    func remove(_ app: TargetApp) {
        guard let index = favorites.firstIndex(where: { $0.id == app.id }) else { return }
        guard favorites.count > Honeycomb.baseCount else {
            failure = "内圈保留 7 个应用。右键点列表里要换入的应用，选择「替换蜂窝中的应用…」即可换掉「\(app.name)」。"
            return
        }
        // Only the last outer cell moves when an interior cell is removed.
        var next = favorites
        next.swapAt(index, next.count - 1)
        next.removeLast()
        update(next)
    }
    func isInHive(_ app: TargetApp) -> Bool { favorites.contains { $0.id == app.id } }

    func addFavorite(_ app: TargetApp, replacing: Bool = false) {
        guard ApplicationFolders.includes(app.id), !isInHive(app) else { return }
        if favorites.count == Honeycomb.favoriteLimit || (replacing && !favorites.isEmpty) {
            favoriteEdit = .replace(app)
        } else {
            update(favorites + [app])
        }
    }

    func replaceFavorite(at index: Int) {
        guard case let .replace(app) = favoriteEdit, favorites.indices.contains(index),
              !isInHive(app) else { return }
        var next = favorites
        next[index] = app
        favoriteEdit = nil
        update(next)
    }

    func swapFavorites(_ first: Int, _ second: Int) {
        guard case .arrange = favoriteEdit, first != second,
              favorites.indices.contains(first), favorites.indices.contains(second) else { return }
        var next = favorites
        next.swapAt(first, second)
        update(next)
    }

    func restore() { update(TargetApp.suggested.compactMap(TargetApp.init)) }

    func pickApp() {
        close()
        let dialog = NSOpenPanel()
        dialog.allowedContentTypes = [.application]
        dialog.directoryURL = URL(fileURLWithPath: "/Applications")
        dialog.prompt = "设为常用"
        dialog.message = "选择要固定在蜂窝中的应用。"
        NSApp.activate(ignoringOtherApps: true)
        dialog.begin { [weak self] result in
            guard let self else { return }
            self.reopen()
            guard result == .OK else { return }
            guard let url = dialog.url, let id = Bundle(url: url)?.bundleIdentifier,
                  ApplicationFolders.includes(id) else {
                self.failure = "这个应用暂时无法添加。"
                return
            }
            let app = TargetApp(id:id, url:url)
            guard !self.isInHive(app) else {
                self.failure = "\(app.name) 已在常用应用中。"
                return
            }
            self.addFavorite(app)
        }
    }
}
