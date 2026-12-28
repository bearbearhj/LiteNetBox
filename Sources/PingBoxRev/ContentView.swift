import SwiftUI

enum MainTab: String, CaseIterable, Identifiable {
    case list
    case results

    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .list: return lang == .zh ? "网址列表" : "URL List"
        case .results: return lang == .zh ? "测速结果" : "Results"
        }
    }
}

struct ContentView: View {
    @StateObject private var manager = PingManager()
    @State private var selectedTab: MainTab = .list
    @State private var showTips = false
    @State private var showSettings = false
    @State private var selectedRowIds = Set<PingResultRow.ID>()

    private var lang: AppLanguage { manager.language }

    var body: some View {
        VStack(spacing: 0) {
            // 顶部切换标签栏
            HStack {
                Picker("", selection: $selectedTab) {
                    ForEach(MainTab.allCases) { tab in
                        Text(tab.title(lang)).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 260)

                Spacer()

                Button {
                    showSettings = true
                } label: {
                    Text(L10n.text("设置", "Settings", lang: lang))
                }
                .buttonStyle(.bordered)

                Button {
                    showTips = true
                } label: {
                    Label(L10n.text("使用小贴士", "Quick Tips", lang: lang), systemImage: "questionmark.circle")
                }
                .buttonStyle(.bordered)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            // 主内容区
            Group {
                switch selectedTab {
                case .list:
                    urlListView
                case .results:
                    resultsTableView
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            // 底部固定操作栏
            bottomBarView
        }
        .frame(minWidth: 520, minHeight: 360)
        .sheet(isPresented: $showTips) {
            TipsSheetView(lang: lang)
        }
        .sheet(isPresented: $showSettings) {
            SettingsSheetView(manager: manager)
        }
    }

    // MARK: - 1. 网址列表
    private var urlListView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(L10n.text("常用分组：", "Groups:", lang: lang))
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                ForEach(manager.groups) { group in
                    Button(group.localizedName(lang)) {
                        manager.selectGroup(group.id)
                    }
                    .buttonStyle(.bordered)
                    .tint(manager.selectedGroupId == group.id ? .accentColor : .secondary)
                }

                Spacer()

                Button(L10n.text("一键清理格式", "Clean Format", lang: lang)) {
                    manager.cleanInputNow()
                }
                .buttonStyle(.bordered)
            }

            Text(L10n.text(
                "每行输入一个网址或 IP，支持用 # 加备注（例如：1.1.1.1 # Cloudflare），也支持 域名:端口。粘贴时会自动去掉多余的 https:// 和空格。",
                "Enter one host or IP per line. Supports # notes (e.g. 1.1.1.1 # Cloudflare) and host:port. Extra https:// and spaces are cleaned automatically.",
                lang: lang
            ))
            .font(.caption)
            .foregroundColor(.secondary)

            NoSpellCheckTextEditor(text: $manager.rawInputText) {
                manager.saveCurrentGroupText()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(16)
    }

    // MARK: - 2. 测速结果表格
    private var resultsTableView: some View {
        VStack(spacing: 0) {
            if manager.rows.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 40))
                        .foregroundColor(.secondary)
                    Text(L10n.text("还没有测速结果", "No Results Yet", lang: lang))
                        .font(.headline)
                    Text(L10n.text("请点击左下角的“开始测试”按钮", "Click 'Start' at the bottom left to begin", lang: lang))
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(sortedRows, selection: $selectedRowIds, sortOrder: $manager.sortOrder) {
                    TableColumn(L10n.text("网址/IP", "Host / IP", lang: lang)) { row in
                        Text(row.entry.displayAddress)
                            .font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                    }
                    .width(min: 120, ideal: 165)

                    TableColumn(L10n.text("备注", "Note", lang: lang)) { row in
                        Text(row.entry.note.isEmpty ? "-" : row.entry.note)
                            .foregroundColor(row.entry.note.isEmpty ? .secondary : .primary)
                    }
                    .width(min: 75, ideal: 105)

                    TableColumn(L10n.text("连接地址(IP)", "Resolved IP", lang: lang)) { row in
                        HStack(spacing: 6) {
                            Text(row.resolvedIP)
                                .font(.system(.body, design: .monospaced))
                            if row.isProxyHijacked {
                                Text(L10n.text("代理接管(非真实直连)", "Proxy Hijacked", lang: lang))
                                    .font(.caption2)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.2))
                                    .foregroundColor(.orange)
                                    .cornerRadius(4)
                            }
                        }
                    }
                    .width(min: 130, ideal: 205)

                    TableColumn(L10n.text("成功/总数", "Pass/Total", lang: lang)) { row in
                        Text("\(row.successCount)/\(row.totalCount)")
                            .monospacedDigit()
                    }
                    .width(min: 70, ideal: 80)

                    TableColumn(L10n.text("丢包率", "Loss", lang: lang), value: \.lossRate) { row in
                        Text(String(format: "%.0f%%", row.lossRate))
                            .monospacedDigit()
                            .foregroundColor(row.lossRate > 0 ? .red : .secondary)
                    }
                    .width(min: 55, ideal: 68)

                    TableColumn(L10n.text("最快/最慢/平均(ms)", "Min/Max/Avg(ms)", lang: lang), value: \.sortableAvgMs) { row in
                        if let minV = row.minMs, let maxV = row.maxMs, let avgV = row.avgMs {
                            Text(String(format: "%.0f / %.0f / %.1f", minV, maxV, avgV))
                                .monospacedDigit()
                                .foregroundColor(row.status.color)
                        } else {
                            Text("-")
                                .foregroundColor(.secondary)
                        }
                    }
                    .width(min: 125, ideal: 150)

                    TableColumn(L10n.text("波动情况(迷你曲线)", "Jitter Trend", lang: lang)) { row in
                        SparklineView(values: row.historyMs, color: row.status.color)
                    }
                    .width(min: 85, ideal: 115)

                    TableColumn(L10n.text("状态", "Status", lang: lang)) { row in
                        HStack(spacing: 6) {
                            Circle()
                                .fill(row.status.color)
                                .frame(width: 8, height: 8)
                            Text(row.status.label(lang))
                                .foregroundColor(row.status.color)
                                .fontWeight(.medium)
                        }
                    }
                    .width(min: 80, ideal: 95)
                }
                .contextMenu(forSelectionType: PingResultRow.ID.self) { items in
                    if let firstId = items.first,
                       let row = manager.rows.first(where: { $0.id == firstId }) {
                        Button(L10n.text("单独重测这一行", "Retest This Row", lang: lang)) {
                            manager.retestSingleRow(row.id)
                        }
                        Button(L10n.text("复制这一行结果", "Copy Row Result", lang: lang)) {
                            manager.copyRow(row)
                        }
                        Divider()
                    }
                    Button(L10n.text("导出为表格文件(CSV)", "Export as CSV", lang: lang)) {
                        manager.exportCSV()
                    }
                }
            }
        }
    }

    private var sortedRows: [PingResultRow] {
        if manager.sortOrder.isEmpty {
            return manager.rows
        }
        return manager.rows.sorted(using: manager.sortOrder)
    }

    // MARK: - 3. 简单设置（宽敞疏朗排版 + 中英文切换）
    private var settingsView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(L10n.text("核心测速设置（选择后自动保存）", "Core Settings (Auto-saved)", lang: lang))
                    .font(.headline)

                VStack(spacing: 0) {
                    settingRow(title: L10n.text("每项测试次数", "Tests per Target", lang: lang)) {
                        HStack(spacing: 16) {
                            Stepper(value: $manager.testCount, in: 1...50) {
                                Text("\(manager.testCount) \(L10n.text("次", "times", lang: lang))")
                                    .monospacedDigit()
                                    .frame(minWidth: 54, alignment: .leading)
                            }
                            .disabled(manager.isContinuous)

                            Toggle(L10n.text("持续监测", "Continuous", lang: lang), isOn: $manager.isContinuous)
                        }
                    }

                    Divider().padding(.horizontal, 14)

                    settingRow(title: L10n.text("每次等待时间（超时）", "Timeout per Test", lang: lang)) {
                        Picker("", selection: $manager.timeoutMs) {
                            Text(L10n.text("1.0 秒 (1000ms)", "1.0s (1000ms)", lang: lang)).tag(1000)
                            Text(L10n.text("1.5 秒 (1500ms，默认)", "1.5s (1500ms, Default)", lang: lang)).tag(1500)
                            Text(L10n.text("2.0 秒 (2000ms)", "2.0s (2000ms)", lang: lang)).tag(2000)
                            Text(L10n.text("3.0 秒 (3000ms)", "3.0s (3000ms)", lang: lang)).tag(3000)
                        }
                        .labelsHidden()
                        .frame(maxWidth: 300, alignment: .leading)
                    }

                    Divider().padding(.horizontal, 14)

                    settingRow(title: L10n.text("测速方式", "Test Mode", lang: lang)) {
                        Picker("", selection: $manager.pingMode) {
                            ForEach(PingMode.allCases) { mode in
                                Text(mode.title(lang)).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 300, alignment: .leading)
                    }

                    Divider().padding(.horizontal, 14)

                    settingRow(title: L10n.text("网络通道选择", "Network Channel", lang: lang)) {
                        Picker("", selection: $manager.networkChannel) {
                            ForEach(NetworkChannel.allCases) { ch in
                                Text(ch.title(lang)).tag(ch)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: 300, alignment: .leading)
                    }

                    Divider().padding(.horizontal, 14)

                    settingRow(title: L10n.text("界面语言 / Language", "Language / 界面语言", lang: lang)) {
                        Picker("", selection: $manager.language) {
                            ForEach(AppLanguage.allCases) { item in
                                Text(item.displayName).tag(item)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 200)
                    }
                }
                .background(Color(nsColor: .controlBackgroundColor))
                .cornerRadius(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.secondary.opacity(0.18), lineWidth: 1)
                )
            }
            .padding(24)
            .frame(maxWidth: 680, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func settingRow<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 16) {
            Text(title)
                .font(.body)
                .frame(width: 170, alignment: .leading)
            content()
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    // MARK: - 底部固定操作栏
    private var bottomBarView: some View {
        VStack(alignment: .leading, spacing: 6) {
            if manager.hasAnyProxyHijacked {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                        .font(.caption)
                    Text(L10n.text(
                        "检测到代理虚拟网卡正在工作，当前部分数值可能受代理节点影响；如需测本地真实网速，请在设置里切换为‘物理网卡直连’或暂时关闭代理软件",
                        "Proxy virtual adapter detected. Some results may reflect proxy nodes; switch to 'Physical NIC Direct' in Settings or pause your proxy to test local speed.",
                        lang: lang
                    ))
                    .font(.caption)
                    .foregroundColor(.orange)
                }
            }

            HStack(spacing: 12) {
                Button {
                    selectedTab = .results
                    manager.startTest(onlyFailed: false)
                } label: {
                    Label(L10n.text("开始测试", "Start", lang: lang), systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(manager.isRunning)

                Button {
                    manager.stopTest()
                } label: {
                    Label(L10n.text("停止测试", "Stop", lang: lang), systemImage: "stop.fill")
                }
                .buttonStyle(.bordered)
                .disabled(!manager.isRunning)

                Button {
                    selectedTab = .results
                    manager.startTest(onlyFailed: true)
                } label: {
                    Label(L10n.text("只重测失败项", "Retry Failed", lang: lang), systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .disabled(manager.isRunning || manager.badCount == 0)

                Spacer()

                if !manager.rows.isEmpty {
                    Text(L10n.text(
                        "已完成 \(manager.completedCount)/\(manager.rows.count) | 顺畅 \(manager.smoothCount) | 断线 \(manager.badCount)",
                        "Done \(manager.completedCount)/\(manager.rows.count) | Smooth \(manager.smoothCount) | Down \(manager.badCount)",
                        lang: lang
                    ))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundColor(.secondary)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private extension PingResultRow {
    var sortableAvgMs: Double {
        avgMs ?? 999_999.0
    }
}
