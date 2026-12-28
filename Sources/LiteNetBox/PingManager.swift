import Foundation
import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
final class PingManager: ObservableObject {
    @Published var groups: [TargetGroup] = []
    @Published var selectedGroupId: String = "cn"
    @Published var rawInputText: String = ""

    // 4 个核心设置项 + 界面语言 + 氛围色（自动保存）
    @Published var language: AppLanguage = .system {
        didSet { defaults.set(language.rawValue, forKey: "PingBoxRev.language") }
    }
    @Published var theme: AppTheme = .twilightPurple {
        didSet { defaults.set(theme.rawValue, forKey: "LiteNetBox.theme") }
    }
    @Published var glassOpacity: Double = 0.85 {
        didSet { defaults.set(glassOpacity, forKey: "LiteNetBox.glassOpacity") }
    }
    @Published var testCount: Int = 5 {
        didSet { defaults.set(testCount, forKey: "PingBoxRev.testCount") }
    }
    @Published var isContinuous: Bool = false {
        didSet { defaults.set(isContinuous, forKey: "PingBoxRev.isContinuous") }
    }
    @Published var timeoutMs: Int = 1500 {
        didSet { defaults.set(timeoutMs, forKey: "PingBoxRev.timeoutMs") }
    }
    @Published var pingMode: PingMode = .tcp {
        didSet { defaults.set(pingMode.rawValue, forKey: "PingBoxRev.pingMode") }
    }
    @Published var networkChannel: NetworkChannel = .auto {
        didSet { defaults.set(networkChannel.rawValue, forKey: "PingBoxRev.networkChannel") }
    }

    // 测速结果与状态
    @Published var rows: [PingResultRow] = []
    @Published var isRunning: Bool = false
    @Published var sortOrder: [KeyPathComparator<PingResultRow>] = []
    @Published var proxyCheckBanner: String? = nil

    private var currentTask: Task<Void, Never>?
    private var singleTasks: [String: Task<Void, Never>] = [:]

    private let defaults = UserDefaults.standard
    private let groupsKey = "PingBoxRev.groups.v1"
    private let selectedGroupKey = "PingBoxRev.selectedGroup.v1"

    init() {
        if let langRaw = defaults.string(forKey: "PingBoxRev.language"),
           let lang = AppLanguage(rawValue: langRaw) {
            language = lang
        }
        if let themeRaw = defaults.string(forKey: "LiteNetBox.theme"),
           let t = AppTheme(rawValue: themeRaw) {
            theme = t
        }
        if defaults.object(forKey: "LiteNetBox.glassOpacity") != nil {
            let val = defaults.double(forKey: "LiteNetBox.glassOpacity")
            glassOpacity = min(max(val, 0.10), 1.00)
        }
        if defaults.object(forKey: "PingBoxRev.testCount") != nil {
            testCount = defaults.integer(forKey: "PingBoxRev.testCount")
        }
        isContinuous = defaults.bool(forKey: "PingBoxRev.isContinuous")
        if defaults.object(forKey: "PingBoxRev.timeoutMs") != nil {
            timeoutMs = defaults.integer(forKey: "PingBoxRev.timeoutMs")
        }
        if let modeRaw = defaults.string(forKey: "PingBoxRev.pingMode"),
           let mode = PingMode(rawValue: modeRaw) {
            pingMode = mode
        }
        if let chRaw = defaults.string(forKey: "PingBoxRev.networkChannel"),
           let ch = NetworkChannel(rawValue: chRaw) {
            networkChannel = ch
        }
        loadSavedData()
    }

    var currentGroupName: String {
        groups.first(where: { $0.id == selectedGroupId })?.name ?? "自定义"
    }

    var hasAnyProxyHijacked: Bool {
        rows.contains(where: { $0.isProxyHijacked })
    }

    var completedCount: Int {
        if isContinuous {
            return rows.filter { $0.totalCount > 0 }.count
        }
        return rows.filter { $0.totalCount > 0 && !$0.isTesting }.count
    }

    var smoothCount: Int {
        rows.filter { $0.status == .smooth }.count
    }

    var badCount: Int {
        rows.filter { $0.status == .bad }.count
    }

    func loadSavedData() {
        if let data = defaults.data(forKey: groupsKey),
           let decoded = try? JSONDecoder().decode([TargetGroup].self, from: data),
           !decoded.isEmpty {
            groups = decoded
        } else {
            groups = [
                TargetGroup(
                    id: "cn",
                    name: "国内常用",
                    rawText: """
                    223.5.5.5 # 阿里 DNS
                    119.29.29.29 # 腾讯 DNS
                    114.114.114.114 # 114 DNS
                    www.baidu.com # 百度
                    www.taobao.com # 淘宝
                    """
                ),
                TargetGroup(
                    id: "global",
                    name: "海外节点",
                    rawText: """
                    1.1.1.1 # Cloudflare
                    8.8.8.8 # Google DNS
                    github.com # GitHub
                    www.apple.com # Apple
                    """
                ),
                TargetGroup(
                    id: "custom",
                    name: "自定义列表",
                    rawText: ""
                )
            ]
        }

        if let savedId = defaults.string(forKey: selectedGroupKey),
           groups.contains(where: { $0.id == savedId }) {
            selectedGroupId = savedId
        } else {
            selectedGroupId = groups.first?.id ?? "cn"
        }

        rawInputText = groups.first(where: { $0.id == selectedGroupId })?.rawText ?? ""
    }

    func selectGroup(_ id: String) {
        saveCurrentGroupText()
        selectedGroupId = id
        defaults.set(id, forKey: selectedGroupKey)
        rawInputText = groups.first(where: { $0.id == id })?.rawText ?? ""
    }

    func saveCurrentGroupText() {
        if let idx = groups.firstIndex(where: { $0.id == selectedGroupId }) {
            groups[idx].rawText = rawInputText
        }
        if let encoded = try? JSONEncoder().encode(groups) {
            defaults.set(encoded, forKey: groupsKey)
        }
    }

    func cleanInputNow() {
        let result = URLCleaner.cleanAndParse(rawInputText)
        rawInputText = result.cleanedText
        saveCurrentGroupText()
    }

    func startTest(onlyFailed: Bool = false) {
        stopTest()
        cleanInputNow()
        let parsed = URLCleaner.cleanAndParse(rawInputText).entries
        guard !parsed.isEmpty else { return }

        let targetEntries: [TargetEntry]
        if onlyFailed {
            let failedIds = Set(rows.filter { $0.status == .bad }.map { $0.id })
            targetEntries = parsed.filter { failedIds.contains($0.id) }
            if targetEntries.isEmpty { return }
            for i in rows.indices {
                if failedIds.contains(rows[i].id) {
                    rows[i].successCount = 0
                    rows[i].totalCount = 0
                    rows[i].historyMs = []
                    rows[i].isTesting = true
                }
            }
        } else {
            rows = parsed.map { PingResultRow(id: $0.id, entry: $0, isTesting: true) }
            targetEntries = parsed
        }

        isRunning = true
        let mode = pingMode
        let check = NetworkTester.detectSystemProxyStatus()
        let channel: NetworkChannel = check.hasProxy ? .auto : .physicalDirect
        proxyCheckBanner = check.hasProxy
            ? L10n.text("当前经过代理测速", "目前經過代理測速", "Testing via System Proxy", lang: language)
            : L10n.text("当前为直连测速", "目前為直連測速", "Testing via Direct Connection", lang: language)
        let timeout = timeoutMs
        let count = testCount
        let continuous = isContinuous

        currentTask = Task {
            let maxConcurrency = 12
            await withTaskGroup(of: Void.self) { group in
                var iterator = targetEntries.makeIterator()
                var active = 0

                while active < maxConcurrency, let entry = iterator.next() {
                    active += 1
                    group.addTask { [weak self] in
                        await self?.runSingleTarget(
                            entry: entry,
                            mode: mode,
                            channel: channel,
                            timeoutMs: timeout,
                            count: count,
                            continuous: continuous
                        )
                    }
                }

                while await group.next() != nil {
                    if Task.isCancelled { break }
                    if let nextEntry = iterator.next() {
                        group.addTask { [weak self] in
                            await self?.runSingleTarget(
                                entry: nextEntry,
                                mode: mode,
                                channel: channel,
                                timeoutMs: timeout,
                                count: count,
                                continuous: continuous
                            )
                        }
                    }
                }
            }

            await MainActor.run {
                self.isRunning = false
                for i in self.rows.indices {
                    self.rows[i].isTesting = false
                }
            }
        }
    }

    func stopTest() {
        currentTask?.cancel()
        currentTask = nil
        for (_, task) in singleTasks {
            task.cancel()
        }
        singleTasks.removeAll()
        isRunning = false
        for i in rows.indices {
            rows[i].isTesting = false
        }
    }

    func retestSingleRow(_ rowId: String) {
        guard let idx = rows.firstIndex(where: { $0.id == rowId }) else { return }
        singleTasks[rowId]?.cancel()
        let entry = rows[idx].entry
        rows[idx].successCount = 0
        rows[idx].totalCount = 0
        rows[idx].historyMs = []
        rows[idx].isTesting = true

        let mode = pingMode
        let channel = networkChannel
        let timeout = timeoutMs
        let count = testCount

        singleTasks[rowId] = Task {
            await runSingleTarget(
                entry: entry,
                mode: mode,
                channel: channel,
                timeoutMs: timeout,
                count: count,
                continuous: false
            )
            await MainActor.run {
                self.singleTasks.removeValue(forKey: rowId)
            }
        }
    }

    private func runSingleTarget(
        entry: TargetEntry,
        mode: PingMode,
        channel: NetworkChannel,
        timeoutMs: Int,
        count: Int,
        continuous: Bool
    ) async {
        var cachedIP = await NetworkTester.resolveTargetIP(host: entry.host, channel: channel)
        var round = 0
        while !Task.isCancelled && (continuous || round < count) {
            round += 1
            if round % 10 == 0 {
                cachedIP = await NetworkTester.resolveTargetIP(host: entry.host, channel: channel)
            }
            let result = await NetworkTester.measureOnce(
                host: entry.host,
                port: entry.port,
                preResolvedIP: cachedIP,
                mode: mode,
                channel: channel,
                timeoutMs: timeoutMs
            )

            await MainActor.run {
                guard let idx = self.rows.firstIndex(where: { $0.id == entry.id }) else { return }
                if let ip = result.resolvedIP {
                    self.rows[idx].resolvedIP = ip
                    self.rows[idx].isProxyHijacked = NetworkTester.isProxyFakeIP(ip)
                }
                self.rows[idx].totalCount += 1
                if let ms = result.latencyMs {
                    self.rows[idx].successCount += 1
                    self.rows[idx].historyMs.append(ms)
                    if self.rows[idx].historyMs.count > 30 {
                        self.rows[idx].historyMs.removeFirst()
                    }
                }
            }

            if !Task.isCancelled && (continuous || round < count) {
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
        }

        await MainActor.run {
            if let idx = self.rows.firstIndex(where: { $0.id == entry.id }) {
                self.rows[idx].isTesting = false
            }
        }
    }

    func copyRow(_ row: PingResultRow) {
        let minStr = row.minMs.map { String(format: "%.1f", $0) } ?? "-"
        let maxStr = row.maxMs.map { String(format: "%.1f", $0) } ?? "-"
        let avgStr = row.avgMs.map { String(format: "%.1f", $0) } ?? "-"
        let text = "\(row.entry.displayAddress)\t\(row.entry.note)\t\(row.resolvedIP)\t\(row.successCount)/\(row.totalCount)\t\(String(format: "%.0f%%", row.lossRate))\t\(minStr)/\(maxStr)/\(avgStr) ms\t\(row.status.label(language))"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func exportCSV() {
        let lang = language
        let isEn = lang.resolved == .en
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType.commaSeparatedText]
        panel.nameFieldStringValue = isEn ? "LiteNetBox_Results.csv" : "LiteNetBox_测速结果.csv"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            var csv = isEn
                ? "Host/IP,Note,Resolved IP,Proxy Hijacked,Success/Total,Loss Rate,Min(ms),Max(ms),Avg(ms),Status\n"
                : "网址/IP,备注,连接地址(IP),代理接管,成功/总数,丢包率,最快(ms),最慢(ms),平均(ms),状态\n"
            for row in self.rows {
                let minStr = row.minMs.map { String(format: "%.1f", $0) } ?? "-"
                let maxStr = row.maxMs.map { String(format: "%.1f", $0) } ?? "-"
                let avgStr = row.avgMs.map { String(format: "%.1f", $0) } ?? "-"
                let proxyStr = row.isProxyHijacked ? (isEn ? "Yes" : "是") : (isEn ? "No" : "否")
                let line = "\"\(row.entry.displayAddress)\",\"\(row.entry.note)\",\"\(row.resolvedIP)\",\"\(proxyStr)\",\"\(row.successCount)/\(row.totalCount)\",\"\(String(format: "%.0f%%", row.lossRate))\",\"\(minStr)\",\"\(maxStr)\",\"\(avgStr)\",\"\(row.status.label(lang))\"\n"
                csv.append(line)
            }
            try? csv.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}
