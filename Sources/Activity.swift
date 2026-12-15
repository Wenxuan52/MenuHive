import Foundation

struct DockEntry: Sendable {
    let id: String
    let url: URL
    let badge: Badge
}

enum DockScan: Sendable {
    case locked, unavailable, ready([DockEntry])
}

extension Badge {
    // Rank using the real value, before abbreviation for display. A dot has
    // no numerical count. Ties are broken by localized app name by the caller.
    var priority: (Int, Int, Int) {
        switch self {
        case .count(let label):
            return (2, Int(label.prefix(while: \.isNumber)) ?? 0, label.hasSuffix("+") ? 1 : 0)
        case .dot: return (1, 0, 0)
        case .clear, .unknown: return (0, 0, 0)
        }
    }
}

enum ApplicationFolders {
    // Explicit bundle IDs matter: T3 Code also registers as an HTTPS handler.
    private static let browsers: Set<String> = [
        "com.apple.Safari", "com.apple.SafariTechnologyPreview", "com.google.Chrome",
        "com.google.Chrome.beta", "com.google.Chrome.canary", "com.microsoft.edgemac",
        "org.mozilla.firefox", "com.brave.Browser", "company.thebrowser.Browser",
        "company.thebrowser.dia", "com.operasoftware.Opera", "com.vivaldi.Vivaldi"
    ]

    static func includes(_ id: String) -> Bool {
        id != "local.recordtool.MenuHive" && id != Bundle.main.bundleIdentifier && !browsers.contains(id)
    }

    static func entries() -> [DockEntry] {
        var results = [DockEntry]()
        let manager = FileManager.default
        let roots = manager.urls(for:.applicationDirectory, in:[.systemDomainMask, .localDomainMask, .userDomainMask])
        for directory in roots {
            let options: FileManager.DirectoryEnumerationOptions = [.skipsHiddenFiles, .skipsPackageDescendants]
            guard let paths = manager.enumerator(at:directory, includingPropertiesForKeys:nil, options:options) else { continue }
            for case let url as URL in paths {
                if Task.isCancelled { return [] }
                guard url.pathExtension.lowercased() == "app" else { continue }
                paths.skipDescendants()
                guard let bundle = Bundle(url:url), let id = bundle.bundleIdentifier,
                      includes(id),
                      bundle.object(forInfoDictionaryKey: "LSBackgroundOnly") as? Bool != true else { continue }
                results.append(DockEntry(id:id, url:url, badge:.unknown))
            }
        }
        return results
    }
}
