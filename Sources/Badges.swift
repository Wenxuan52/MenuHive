import Foundation
import ApplicationServices

enum Badge: Equatable, Sendable {
    case unknown, clear, dot, count(String)

    init(label: String?) {
        guard let label else { self = .clear; return }
        let compact = label.precomposedStringWithCompatibilityMapping.filter { !$0.isWhitespace }
        guard !compact.isEmpty else { self = .clear; return }
        let plus = compact.hasSuffix("+")
        let body = plus ? String(compact.dropLast()) : compact
        // Preserve exact counts and lower bounds. A non-numeric marker is not one message.
        let parts = body.components(separatedBy: ",")
        let grouped = parts.count == 1 || ((1...3).contains(parts[0].count) && parts.dropFirst().allSatisfy { $0.count == 3 })
        let digits = parts.joined()
        if grouped && !digits.isEmpty && digits.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(digits) {
            if n == 0 { self = plus ? .dot : .clear }
            else { self = .count(String(n) + (plus ? "+" : "")) }
        } else {
            self = .dot
        }
    }

    var active: Bool {
        switch self { case .count, .dot: return true; default: return false }
    }

    var detail: String {
        switch self {
        case .unknown: return "未读到程序坞状态"
        case .clear: return "没有角标"
        case .dot: return "有新动态"
        case .count(let label): return "角标为 \(label)"
        }
    }

    var short: String? {
        guard case .count(let text) = self else { return nil }
        return text.count > 4 || (Int(text) ?? 0) > 999 ? "999+" : text
    }
}

enum DockResult: Equatable, Sendable {
    case locked, waiting, unavailable, ready([String: Badge])
    var badges: [String: Badge] {
        if case .ready(let badges) = self { return badges }
        return [:]
    }
}

enum DockReader {
    private static func attribute(_ node: AXUIElement, _ key: String) -> CFTypeRef? {
        var output: CFTypeRef?
        guard AXUIElementCopyAttributeValue(node, key as CFString, &output) == .success else { return nil }
        return output
    }

    static func read(pid: pid_t) -> DockScan {
        guard AXIsProcessTrusted() else { return .locked }
        guard pid > 0 else { return .unavailable }
        let dock = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(dock, 0.25)
        guard let roots = attribute(dock, kAXChildrenAttribute) as? [AXUIElement] else { return .unavailable }
        let lists = roots.filter { attribute($0, kAXRoleAttribute) as? String == kAXListRole }
        let entries = lists.flatMap { attribute($0, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
        guard !entries.isEmpty else { return .unavailable }
        var values: [DockEntry] = []
        for entry in entries {
            if Task.isCancelled { return .unavailable }
            guard attribute(entry, kAXSubroleAttribute) as? String == kAXApplicationDockItemSubrole,
                  let url = attribute(entry, kAXURLAttribute) as? URL, url.isFileURL,
                  let id = Bundle(url: url)?.bundleIdentifier, ApplicationFolders.includes(id) else { continue }
            var badge = Badge.unknown
            // Dock exposes this attribute on current macOS versions. It isn't a stable SDK contract.
            var output: CFTypeRef?
            switch AXUIElementCopyAttributeValue(entry, "AXStatusLabel" as CFString, &output) {
            case .success:
                if let label = output as? String { badge = Badge(label: label) }
                else { badge = .unknown }
            case .noValue: badge = .clear
            default: break
            }
            values.append(DockEntry(id:id, url:url, badge:badge))
        }
        return values.isEmpty ? .unavailable : .ready(values)
    }
}
