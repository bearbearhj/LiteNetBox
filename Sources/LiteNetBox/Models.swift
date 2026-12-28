import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case zh = "zh"
    case en = "en"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .zh: return "简体中文"
        case .en: return "English"
        }
    }
}

enum L10n {
    static func text(_ zh: String, _ en: String, lang: AppLanguage) -> String {
        lang == .zh ? zh : en
    }
}

enum PingMode: String, CaseIterable, Identifiable, Codable {
    case tcp = "tcp"
    case icmp = "icmp"

    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .tcp:
            return lang == .zh
                ? "模拟网页连接 (默认，防禁Ping)"
                : "Web Connection (Default, TCP)"
        case .icmp:
            return lang == .zh
                ? "常规测速 (基础网络/路由器)"
                : "Standard Ping (ICMP)"
        }
    }
}

enum NetworkChannel: String, CaseIterable, Identifiable, Codable {
    case auto = "auto"
    case physicalDirect = "physicalDirect"
    case currentEnv = "currentEnv"

    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .auto:
            return lang == .zh ? "自动选择" : "Auto"
        case .physicalDirect:
            return lang == .zh ? "物理网卡直连 (如 Wi-Fi)" : "Physical NIC Direct (e.g. Wi-Fi)"
        case .currentEnv:
            return lang == .zh ? "当前网络环境 (含代理虚拟网卡)" : "Current Network (incl. Proxy TUN)"
        }
    }
}

enum ResultStatus: String, Codable {
    case waiting
    case testing
    case smooth
    case slow
    case bad

    func label(_ lang: AppLanguage) -> String {
        switch self {
        case .waiting: return lang == .zh ? "等待中" : "Waiting"
        case .testing: return lang == .zh ? "测速中..." : "Testing..."
        case .smooth: return lang == .zh ? "顺畅" : "Smooth"
        case .slow: return lang == .zh ? "偏慢" : "Slow"
        case .bad: return lang == .zh ? "断线/卡顿" : "Bad / Down"
        }
    }

    var color: Color {
        switch self {
        case .waiting: return .secondary
        case .testing: return .blue
        case .smooth: return Color(red: 0.13, green: 0.70, blue: 0.30)
        case .slow: return Color(red: 0.90, green: 0.62, blue: 0.05)
        case .bad: return Color(red: 0.88, green: 0.22, blue: 0.22)
        }
    }
}

struct TargetGroup: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var rawText: String

    func localizedName(_ lang: AppLanguage) -> String {
        if lang == .en {
            switch id {
            case "cn": return "China Common"
            case "global": return "Global Nodes"
            case "custom": return "Custom List"
            default: return name
            }
        }
        return name
    }
}

struct TargetEntry: Identifiable, Hashable {
    let id: String
    let host: String
    let port: UInt16?
    let note: String

    var displayAddress: String {
        if let port = port {
            return "\(host):\(port)"
        }
        return host
    }
}

struct PingResultRow: Identifiable {
    let id: String
    let entry: TargetEntry
    var resolvedIP: String = "-"
    var isProxyHijacked: Bool = false
    var successCount: Int = 0
    var totalCount: Int = 0
    var historyMs: [Double] = []
    var isTesting: Bool = false

    var lossRate: Double {
        guard totalCount > 0 else { return 0 }
        let failed = totalCount - successCount
        return (Double(failed) / Double(totalCount)) * 100.0
    }

    var minMs: Double? {
        historyMs.min()
    }

    var maxMs: Double? {
        historyMs.max()
    }

    var avgMs: Double? {
        guard !historyMs.isEmpty else { return nil }
        return historyMs.reduce(0, +) / Double(historyMs.count)
    }

    var status: ResultStatus {
        if isTesting && totalCount == 0 {
            return .testing
        }
        if totalCount == 0 {
            return .waiting
        }
        guard let avg = avgMs, successCount > 0 else {
            return .bad
        }
        // 丢包率 >= 50% 直接判为严重卡顿/断线
        if lossRate >= 50.0 {
            return .bad
        }
        // 有部分丢包 (1% ~ 49%) 时，最高只能判为偏慢
        if lossRate > 0 {
            return avg > 250 ? .bad : .slow
        }
        if avg < 100 {
            return .smooth
        } else if avg <= 250 {
            return .slow
        } else {
            return .bad
        }
    }
}

enum URLCleaner {
    static func cleanAndParse(_ input: String) -> (cleanedText: String, entries: [TargetEntry]) {
        let lines = input.components(separatedBy: .newlines)
        var seen = Set<String>()
        var cleanedLines: [String] = []
        var entries: [TargetEntry] = []

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }

            let parts = trimmed.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
            var addrPart = String(parts[0]).trimmingCharacters(in: .whitespacesAndNewlines)
            let notePart = parts.count > 1 ? String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines) : ""

            if addrPart.lowercased().hasPrefix("https://") {
                addrPart = String(addrPart.dropFirst(8))
            } else if addrPart.lowercased().hasPrefix("http://") {
                addrPart = String(addrPart.dropFirst(7))
            }

            if let slashIdx = addrPart.firstIndex(of: "/") {
                addrPart = String(addrPart[..<slashIdx])
            }
            if let queryIdx = addrPart.firstIndex(of: "?") {
                addrPart = String(addrPart[..<queryIdx])
            }
            addrPart = addrPart.trimmingCharacters(in: .whitespacesAndNewlines)
            if addrPart.isEmpty { continue }

            var host = addrPart
            var port: UInt16? = nil
            if let colonIdx = addrPart.lastIndex(of: ":"),
               !addrPart.contains("]") {
                let potentialPort = String(addrPart[addrPart.index(after: colonIdx)...])
                if let p = UInt16(potentialPort) {
                    port = p
                    host = String(addrPart[..<colonIdx])
                }
            }

            let dedupKey = "\(host.lowercased()):\(port ?? 0)"
            if seen.contains(dedupKey) { continue }
            seen.insert(dedupKey)

            let rebuiltHost = port != nil ? "\(host):\(port!)" : host
            let rebuiltLine = notePart.isEmpty ? rebuiltHost : "\(rebuiltHost) # \(notePart)"
            cleanedLines.append(rebuiltLine)
            entries.append(TargetEntry(id: dedupKey, host: host, port: port, note: notePart))
        }

        return (cleanedLines.joined(separator: "\n"), entries)
    }
}
