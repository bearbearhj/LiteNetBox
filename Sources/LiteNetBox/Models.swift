import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case system = "system"
    case en = "en"
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .system: return "跟随系统"
        case .en: return "EN"
        case .zhHans: return "简中"
        case .zhHant: return "繁中"
        }
    }

    func displayLabel(_ resolved: ResolvedLanguage) -> String {
        switch self {
        case .system:
            switch resolved {
            case .en: return "System"
            case .zhHans: return "跟随系统"
            case .zhHant: return "跟隨系統"
            }
        case .en: return "EN"
        case .zhHans: return "简中"
        case .zhHant: return "繁中"
        }
    }

    var resolved: ResolvedLanguage {
        switch self {
        case .en: return .en
        case .zhHans: return .zhHans
        case .zhHant: return .zhHant
        case .system:
            let pref = Locale.preferredLanguages.first ?? "en"
            if pref.contains("Hant") || pref.contains("TW") || pref.contains("HK") || pref.contains("MO") {
                return .zhHant
            } else if pref.hasPrefix("zh") {
                return .zhHans
            } else {
                return .en
            }
        }
    }
}

enum ResolvedLanguage {
    case zhHans
    case zhHant
    case en
}

enum L10n {
    static func text(_ zhHans: String, _ en: String, lang: AppLanguage) -> String {
        switch lang.resolved {
        case .zhHans: return zhHans
        case .zhHant: return toTraditional(zhHans)
        case .en: return en
        }
    }

    static func text(_ zhHans: String, _ zhHant: String, _ en: String, lang: AppLanguage) -> String {
        switch lang.resolved {
        case .zhHans: return zhHans
        case .zhHant: return zhHant
        case .en: return en
        }
    }

    /// 常用界面简体转繁体映射（保障繁中地道自然）
    private static func toTraditional(_ s: String) -> String {
        let map: [(String, String)] = [
            ("测速列表", "測速列表"), ("测速结果", "測速結果"), ("宽带测速", "寬頻測速"),
            ("Host 管理", "Host 管理"), ("轻量网络工具箱", "輕量網路工具箱"),
            ("简单设置", "簡單設定"), ("设置", "設定"), ("使用小贴士", "使用小貼士"),
            ("常用分组", "常用分組"), ("国内常用", "國內常用"), ("海外节点", "海外節點"), ("自定义列表", "自訂列表"),
            ("一键清理格式", "一鍵清理格式"), ("开始测试", "開始測試"), ("停止测试", "停止測試"),
            ("只重测失败项", "只重測失敗項"), ("已完成", "已完成"), ("顺畅", "順暢"), ("断线", "斷線"),
            ("网址/IP", "網址/IP"), ("备注", "備註"), ("连接地址(IP)", "連線位址(IP)"),
            ("代理接管(非真实直连)", "代理接管(非真實直連)"), ("成功/总数", "成功/總數"),
            ("丢包率", "封包遺失率"), ("最快/最慢/平均(ms)", "最快/最慢/平均(ms)"),
            ("波动情况(迷你曲线)", "波動情況(迷你曲線)"), ("状态", "狀態"),
            ("单独重测这一行", "單獨重測這一行"), ("复制这一行结果", "複製這一行結果"), ("导出为表格文件(CSV)", "匯出為表格檔案(CSV)"),
            ("等待中", "等待中"), ("测速中...", "測速中..."), ("偏慢", "偏慢"), ("断线/卡顿", "斷線/卡頓"),
            ("测试总数", "測試總數"), ("断线 / 卡顿", "斷線 / 卡頓"),
            ("测速节点", "測速節點"), ("纯内存流式测速 · 零缓存文件", "純記憶體串流測速 · 零快取檔案"),
            ("峰值速度", "峰值速度"), ("已传输流量（仅内存）", "已傳輸流量（僅記憶體）"),
            ("开始宽带测速", "開始寬頻測速"), ("停止测速", "停止測速"),
            ("Host 方案", "Host 方案"), ("新建方案", "新增方案"), ("删除当前方案", "刪除目前方案"),
            ("当前系统 Hosts (只读)", "目前系統 Hosts (唯讀)"), ("常用加速示例", "常用加速範例"), ("自定义方案", "自訂方案"),
            ("应用到系统 Hosts", "套用到系統 Hosts"), ("正在应用...", "正在套用..."), ("还原系统默认", "還原系統預設"),
            ("每项测试次数", "每項測試次數"), ("次", "次"), ("持续监测", "持續監測"),
            ("每次等待时间（超时）", "每次等待時間（逾時）"), ("秒", "秒"), ("默认", "預設"),
            ("测速方式", "測速方式"), ("模拟网页连接 (默认，防禁Ping)", "模擬網頁連線 (預設，防禁Ping)"), ("常规测速 (基础网络/路由器)", "常規測速 (基礎網路/路由器)"),
            ("网络通道选择", "網路通道選擇"), ("自动选择", "自動選擇"), ("物理网卡直连 (如 Wi-Fi)", "實體網卡直連 (如 Wi-Fi)"), ("当前网络环境 (含代理虚拟网卡)", "目前網路環境 (含代理虛擬網卡)"),
            ("自定义宽带测速地址", "自訂寬頻測速位址"), ("界面语言", "介面語言"), ("界面氛围色", "介面氛圍色"),
            ("经典灰", "經典灰"), ("深海蓝", "深海藍"), ("松林青", "松林青"), ("微光紫", "微光紫"),
            ("当前版本", "目前版本"), ("本项目 GitHub 主页", "本專案 GitHub 主頁"), ("LiteMark 编辑器", "LiteMark 編輯器"),
            ("完成", "完成"), ("关闭", "關閉"), ("添加", "新增"),
            ("所有设置选择后会自动保存，下次打开软件依然有效。", "所有設定選擇後會自動儲存，下次開啟軟體依然有效。"),
            ("检测到代理虚拟网卡正在工作", "偵測到代理虛擬網卡正在運作"),
            ("您修改了 Host 内容或开关，请点击下方“应用到系统 Hosts”使其生效", "您修改了 Host 內容或開關，請點擊下方「套用到系統 Hosts」使其生效"),
            ("已成功应用到系统 Hosts 并刷新 DNS 缓存！", "已成功套用到系統 Hosts 並重新整理 DNS 快取！"),
            ("国内高速 · 阿里云镜像", "國內高速 · 阿里雲鏡像"), ("国内高速 · 腾讯云镜像", "國內高速 · 騰訊雲鏡像"),
            ("海外/跨境 · Cloudflare", "海外/跨境 · Cloudflare"), ("自定义测速节点", "自訂測速節點")
        ]
        var res = s
        for (zh, tw) in map {
            res = res.replacingOccurrences(of: zh, with: tw)
        }
        return res
    }
}

enum AppTheme: String, CaseIterable, Identifiable, Codable {
    case classicGray = "classicGray"
    case oceanBlue = "oceanBlue"
    case pineTeal = "pineTeal"
    case twilightPurple = "twilightPurple"

    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .classicGray: return L10n.text("经典灰", "Classic Gray", lang: lang)
        case .oceanBlue: return L10n.text("深海蓝", "Ocean Blue", lang: lang)
        case .pineTeal: return L10n.text("松林青", "Pine Teal", lang: lang)
        case .twilightPurple: return L10n.text("微光紫", "Twilight Purple", lang: lang)
        }
    }

    var baseColors: [Color] {
        switch self {
        case .classicGray:
            return [
                Color(red: 0.11, green: 0.115, blue: 0.13),
                Color(red: 0.135, green: 0.14, blue: 0.16),
                Color(red: 0.10, green: 0.105, blue: 0.12)
            ]
        case .oceanBlue:
            return [
                Color(red: 0.055, green: 0.085, blue: 0.145),
                Color(red: 0.075, green: 0.115, blue: 0.205),
                Color(red: 0.05, green: 0.10, blue: 0.165)
            ]
        case .pineTeal:
            return [
                Color(red: 0.055, green: 0.105, blue: 0.105),
                Color(red: 0.075, green: 0.145, blue: 0.140),
                Color(red: 0.05, green: 0.095, blue: 0.115)
            ]
        case .twilightPurple:
            return [
                Color(red: 0.08, green: 0.09, blue: 0.15),
                Color(red: 0.11, green: 0.10, blue: 0.20),
                Color(red: 0.07, green: 0.13, blue: 0.18)
            ]
        }
    }

    var topGlow: Color {
        switch self {
        case .classicGray: return Color.white.opacity(0.08)
        case .oceanBlue: return Color(red: 0.18, green: 0.48, blue: 0.92).opacity(0.24)
        case .pineTeal: return Color(red: 0.14, green: 0.65, blue: 0.56).opacity(0.22)
        case .twilightPurple: return Color(red: 0.35, green: 0.25, blue: 0.85).opacity(0.28)
        }
    }

    var bottomGlow: Color {
        switch self {
        case .classicGray: return Color(red: 0.55, green: 0.60, blue: 0.68).opacity(0.08)
        case .oceanBlue: return Color(red: 0.12, green: 0.70, blue: 0.82).opacity(0.18)
        case .pineTeal: return Color(red: 0.22, green: 0.78, blue: 0.68).opacity(0.16)
        case .twilightPurple: return Color(red: 0.12, green: 0.72, blue: 0.68).opacity(0.20)
        }
    }

    var swatchColor: Color {
        switch self {
        case .classicGray: return Color(red: 0.45, green: 0.47, blue: 0.52)
        case .oceanBlue: return Color(red: 0.20, green: 0.52, blue: 0.95)
        case .pineTeal: return Color(red: 0.16, green: 0.72, blue: 0.62)
        case .twilightPurple: return Color(red: 0.48, green: 0.36, blue: 0.92)
        }
    }
}

enum PingMode: String, CaseIterable, Identifiable, Codable {
    case tcp = "tcp"
    case icmp = "icmp"

    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .tcp:
            return L10n.text("模拟网页连接 (默认，防禁Ping)", "Web Connection (Default, TCP)", lang: lang)
        case .icmp:
            return L10n.text("常规测速 (基础网络/路由器)", "Standard Ping (ICMP)", lang: lang)
        }
    }
}

enum NetworkChannel: String, CaseIterable, Identifiable, Codable {
    case auto = "auto"
    case physicalDirect = "physicalDirect"

    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .auto:
            return L10n.text("自动检验", "自動檢驗", "Auto", lang: lang)
        case .physicalDirect:
            return L10n.text("强制直连", "強制直連", "Direct Only", lang: lang)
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
        case .waiting: return L10n.text("等待中", "Waiting", lang: lang)
        case .testing: return L10n.text("测速中...", "Testing...", lang: lang)
        case .smooth: return L10n.text("顺畅", "Smooth", lang: lang)
        case .slow: return L10n.text("偏慢", "Slow", lang: lang)
        case .bad: return L10n.text("断线/卡顿", "Bad / Down", lang: lang)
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
        switch lang.resolved {
        case .en:
            switch id {
            case "cn": return "China Common"
            case "global": return "Global Nodes"
            case "custom": return "Custom List"
            default: return name
            }
        case .zhHant:
            return L10n.text(name, name, lang: lang)
        case .zhHans:
            return name
        }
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

    var minMs: Double? { historyMs.min() }
    var maxMs: Double? { historyMs.max() }
    var avgMs: Double? {
        guard !historyMs.isEmpty else { return nil }
        return historyMs.reduce(0, +) / Double(historyMs.count)
    }

    var status: ResultStatus {
        if isTesting && totalCount == 0 { return .testing }
        if totalCount == 0 { return .waiting }
        guard let avg = avgMs, successCount > 0 else { return .bad }
        if lossRate >= 50.0 { return .bad }
        if lossRate > 0 { return avg > 250 ? .bad : .slow }
        if avg < 100 { return .smooth }
        else if avg <= 250 { return .slow }
        else { return .bad }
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
            if let colonIdx = addrPart.lastIndex(of: ":"), !addrPart.contains("]") {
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
