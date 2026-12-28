import SwiftUI

enum MainTab: String, CaseIterable, Identifiable {
    case list
    case results
    case speedTest
    case hosts

    var id: String { rawValue }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .list: return L10n.text("测速列表", "Test List", lang: lang)
        case .results: return L10n.text("测速结果", "Results", lang: lang)
        case .speedTest: return L10n.text("宽带测速", "Speed Test", lang: lang)
        case .hosts: return L10n.text("Host 管理", "Hosts", lang: lang)
        }
    }

    var icon: String {
        switch self {
        case .list: return "list.bullet.rectangle.portrait"
        case .results: return "waveform.path.ecg"
        case .speedTest: return "gauge.with.dots.needle.67percent"
        case .hosts: return "doc.text.magnifyingglass"
        }
    }

    var accentColors: [Color] {
        switch self {
        case .list: return [Color(red: 0.25, green: 0.65, blue: 1.0), Color(red: 0.45, green: 0.40, blue: 0.98)]
        case .results: return [Color(red: 0.16, green: 0.82, blue: 0.68), Color(red: 0.20, green: 0.58, blue: 0.95)]
        case .speedTest: return [Color(red: 0.95, green: 0.55, blue: 0.25), Color(red: 0.95, green: 0.30, blue: 0.55)]
        case .hosts: return [Color(red: 0.62, green: 0.45, blue: 0.98), Color(red: 0.30, green: 0.72, blue: 0.98)]
        }
    }
}

struct ContentView: View {
    @StateObject private var manager = PingManager()
    @StateObject private var speedManager = SpeedTestManager()
    @StateObject private var hostsManager = HostsManager()

    @State private var selectedTab: MainTab = .list
    @State private var selectedRowIds = Set<PingResultRow.ID>()
    private let windowPresenter = AuxiliaryWindowPresenter()

    // Host 快速添加表单状态
    @State private var quickIP: String = ""
    @State private var quickDomain: String = ""
    @State private var quickNote: String = ""

    private var lang: AppLanguage { manager.language }

    var body: some View {
        ZStack {
            atmosphericBackground

            HStack(spacing: 0) {
                sidebarView

                VStack(spacing: 0) {
                    Group {
                        switch selectedTab {
                        case .list:
                            urlListView
                        case .results:
                            resultsTableView
                        case .speedTest:
                            speedTestView
                        case .hosts:
                            hostsView
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if selectedTab == .list || selectedTab == .results {
                        bottomBarView
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .ignoresSafeArea(.container, edges: .top)
        .frame(minWidth: 620, minHeight: 420)
    }

    // MARK: - 氛围渐变背景
    private var atmosphericBackground: some View {
        AtmosphericBackgroundView(theme: manager.theme, opacity: manager.glassOpacity)
    }

    // MARK: - 左侧极简毛玻璃边栏
    private var sidebarView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 32, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .shadow(color: Color.black.opacity(0.35), radius: 6, y: 2)

                VStack(alignment: .leading, spacing: 1) {
                    Text("LiteNetBox")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(L10n.text("轻量网络工具箱", "Lite Network Tool", lang: lang))
                        .font(.system(size: 10.5))
                        .foregroundColor(.white.opacity(0.55))
                }
            }
            .padding(.top, 36)
            .padding(.horizontal, 14)
            .padding(.bottom, 6)

            VStack(spacing: 6) {
                ForEach(MainTab.allCases) { tab in
                    let isSelected = selectedTab == tab
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 13.5, weight: .semibold))
                                .frame(width: 20)
                                .foregroundStyle(
                                    isSelected
                                    ? LinearGradient(colors: tab.accentColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                                    : LinearGradient(colors: [.white.opacity(0.65)], startPoint: .top, endPoint: .bottom)
                                )

                            Text(tab.title(lang))
                                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                                .foregroundColor(isSelected ? .white : .white.opacity(0.72))

                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSelected ? Color.white.opacity(0.13) : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(isSelected ? Color.white.opacity(0.18) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)

            Spacer()

            VStack(spacing: 6) {
                sidebarUtilityButton(
                    title: L10n.text("设置", "Settings", lang: lang),
                    icon: "slider.horizontal.3"
                ) {
                    windowPresenter.showSettings(manager: manager, speedManager: speedManager)
                }

                sidebarUtilityButton(
                    title: L10n.text("使用小贴士", "Quick Tips", lang: lang),
                    icon: "questionmark.circle"
                ) {
                    windowPresenter.showTips(manager: manager)
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 16)
        }
        .frame(width: 176)
        .background(.ultraThinMaterial.opacity(0.65))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)
        }
    }

    private func sidebarUtilityButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12.5))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 18)
                Text(title)
                    .font(.system(size: 12.5))
                    .foregroundColor(.white.opacity(0.82))
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 1. 网址列表
    private var urlListView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text(L10n.text("常用分组", "Groups", lang: lang))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.65))

                ForEach(manager.groups) { group in
                    let active = manager.selectedGroupId == group.id
                    Button {
                        manager.selectGroup(group.id)
                    } label: {
                        Text(group.localizedName(lang))
                            .font(.system(size: 12.5, weight: active ? .semibold : .regular))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(
                                Capsule()
                                    .fill(active ? Color(red: 0.24, green: 0.62, blue: 0.98).opacity(0.32) : Color.white.opacity(0.07))
                            )
                            .overlay(
                                Capsule()
                                    .stroke(active ? Color(red: 0.35, green: 0.72, blue: 1.0).opacity(0.65) : Color.white.opacity(0.10), lineWidth: 1)
                            )
                            .foregroundColor(active ? .white : .white.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button {
                    manager.cleanInputNow()
                } label: {
                    Label(L10n.text("一键清理格式", "Clean Format", lang: lang), systemImage: "sparkles")
                        .font(.system(size: 12))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                        .foregroundColor(.white.opacity(0.88))
                }
                .buttonStyle(.plain)
            }

            Text(L10n.text(
                "每行输入一个网址或 IP，支持用 # 加备注（例如：1.1.1.1 # Cloudflare），也支持 域名:端口。粘贴时会自动去掉多余的 https:// 和空格。",
                "Enter one host or IP per line. Supports # notes (e.g. 1.1.1.1 # Cloudflare) and host:port. Extra https:// and spaces are cleaned automatically.",
                lang: lang
            ))
            .font(.system(size: 11.5))
            .foregroundColor(.white.opacity(0.55))

            NoSpellCheckTextEditor(text: $manager.rawInputText) {
                manager.saveCurrentGroupText()
            }
            .padding(4)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.top, 14)
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }

    // MARK: - 2. 测速结果
    private var resultsTableView: some View {
        VStack(spacing: 12) {
            if !manager.rows.isEmpty {
                HStack(spacing: 12) {
                    summaryCard(
                        title: L10n.text("测试总数", "Total", lang: lang),
                        value: "\(manager.completedCount)/\(manager.rows.count)",
                        dotColor: Color(red: 0.35, green: 0.72, blue: 1.0)
                    )
                    summaryCard(
                        title: L10n.text("顺畅 (<100ms)", "Smooth", lang: lang),
                        value: "\(manager.smoothCount)",
                        dotColor: ResultStatus.smooth.color
                    )
                    summaryCard(
                        title: L10n.text("断线 / 卡顿", "Down / Bad", lang: lang),
                        value: "\(manager.badCount)",
                        dotColor: ResultStatus.bad.color
                    )
                }
                .padding(.top, 14)
                .padding(.horizontal, 20)
            }

            if manager.rows.isEmpty {
                VStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.07))
                            .frame(width: 68, height: 68)
                        Image(systemName: "waveform.path.ecg")
                            .font(.system(size: 30))
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color(red: 0.20, green: 0.84, blue: 0.72), Color(red: 0.28, green: 0.56, blue: 0.98)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                    Text(L10n.text("准备好开始测速了吗？", "Ready to Test?", lang: lang))
                        .font(.headline)
                        .foregroundColor(.white)
                    Text(L10n.text("点击下方“开始测试”按钮，立即检测所有节点速度", "Click 'Start' below to measure all targets", lang: lang))
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.58))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Table(sortedRows, selection: $selectedRowIds, sortOrder: $manager.sortOrder) {
                    TableColumn(L10n.text("网址/IP", "Host / IP", lang: lang)) { row in
                        Text(row.entry.displayAddress)
                            .font(.system(.body, design: .monospaced))
                            .textSelection(.enabled)
                    }
                    .width(min: 120, ideal: 160)

                    TableColumn(L10n.text("备注", "Note", lang: lang)) { row in
                        Text(row.entry.note.isEmpty ? "-" : row.entry.note)
                            .foregroundColor(row.entry.note.isEmpty ? .secondary : .primary)
                    }
                    .width(min: 75, ideal: 100)

                    TableColumn(L10n.text("连接地址(IP)", "Resolved IP", lang: lang)) { row in
                        HStack(spacing: 6) {
                            Text(row.resolvedIP)
                                .font(.system(.body, design: .monospaced))
                            if row.isProxyHijacked {
                                Text(L10n.text("代理接管(非真实直连)", "Proxy Hijacked", lang: lang))
                                    .font(.caption2)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 2)
                                    .background(Color.orange.opacity(0.22))
                                    .foregroundColor(.orange)
                                    .cornerRadius(4)
                            }
                        }
                    }
                    .width(min: 130, ideal: 200)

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
                    .width(min: 125, ideal: 148)

                    TableColumn(L10n.text("波动情况(迷你曲线)", "Jitter Trend", lang: lang)) { row in
                        SparklineView(values: row.historyMs, color: row.status.color)
                    }
                    .width(min: 85, ideal: 110)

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
                .scrollContentBackground(.hidden)
                .background(Color.white.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 1)
                )
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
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

    // MARK: - 3. 宽带下载测速（零硬盘缓存）
    private var speedTestView: some View {
        VStack(spacing: 20) {
            // 顶部测速节点选择
            HStack(spacing: 10) {
                Text(L10n.text("测速节点", "Test Server", lang: lang))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.65))

                Picker("", selection: $speedManager.selectedNodeId) {
                    ForEach(speedManager.nodes) { node in
                        Text(node.name(lang)).tag(node.id)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 260)
                .disabled(speedManager.isTesting)

                Spacer()

                Text(L10n.text("纯内存流式测速 · 零缓存文件", "In-memory stream · Zero disk cache", lang: lang))
                    .font(.system(size: 11.5))
                    .foregroundColor(.white.opacity(0.5))
            }
            .padding(.top, 14)
            .padding(.horizontal, 24)

            Spacer()

            // CleanMyMac 风格发光圆环仪表盘
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.08), lineWidth: 14)
                    .frame(width: 190, height: 190)

                Circle()
                    .trim(from: 0, to: speedManager.isTesting ? max(speedManager.progress, 0.04) : (speedManager.hasFinishedOnce ? 1.0 : 0.0))
                    .stroke(
                        AngularGradient(
                            colors: [
                                Color(red: 0.16, green: 0.82, blue: 0.68),
                                Color(red: 0.25, green: 0.60, blue: 1.0),
                                Color(red: 0.72, green: 0.42, blue: 0.98)
                            ],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 14, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 190, height: 190)
                    .shadow(color: Color(red: 0.22, green: 0.72, blue: 0.92).opacity(0.45), radius: 12)
                    .animation(.easeOut(duration: 0.2), value: speedManager.progress)

                VStack(spacing: 4) {
                    Text(String(format: "%.1f", speedManager.currentMBps))
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)
                    Text("MB/s")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color(red: 0.35, green: 0.82, blue: 0.92))
                    Text(String(format: "≈ %.0f Mbps", speedManager.currentMbps))
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundColor(.white.opacity(0.55))
                }
            }

            // 速度曲线与峰值卡片
            HStack(spacing: 14) {
                summaryCard(
                    title: L10n.text("峰值速度", "Peak Speed", lang: lang),
                    value: String(format: "%.1f MB/s (%.0fM)", speedManager.peakMBps, speedManager.peakMbps),
                    dotColor: Color(red: 0.95, green: 0.58, blue: 0.24)
                )
                summaryCard(
                    title: L10n.text("已传输流量（仅内存）", "Transferred (RAM only)", lang: lang),
                    value: String(format: "%.1f MB", speedManager.totalDownloadedMB),
                    dotColor: Color(red: 0.25, green: 0.75, blue: 0.98)
                )
            }
            .padding(.horizontal, 24)

            if let banner = speedManager.proxyCheckBanner {
                HStack(spacing: 6) {
                    Image(systemName: "network.badge.shield.half.filled")
                        .font(.caption)
                        .foregroundColor(Color(red: 0.35, green: 0.78, blue: 1.0))
                    Text(banner)
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.75))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.07)))
            }

            if let err = speedManager.errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundColor(.orange)
            } else {
                Text(speedManager.evaluationText(lang))
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.8))
            }

            Spacer()

            // 开始 / 停止按钮
            HStack(spacing: 14) {
                Button {
                    if speedManager.isTesting {
                        speedManager.stopTest()
                    } else {
                        speedManager.startTest(channel: manager.networkChannel, lang: lang)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: speedManager.isTesting ? "stop.fill" : "bolt.fill")
                            .font(.system(size: 12.5, weight: .bold))
                        Text(speedManager.isTesting
                             ? L10n.text("停止测速", "Stop", lang: lang)
                             : L10n.text("开始宽带测速", "Start Speed Test", lang: lang))
                            .font(.system(size: 13.5, weight: .semibold))
                    }
                    .padding(.horizontal, 26)
                    .padding(.vertical, 10)
                    .background(
                        Capsule().fill(
                            LinearGradient(
                                colors: speedManager.isTesting
                                ? [Color(red: 0.88, green: 0.30, blue: 0.35), Color(red: 0.75, green: 0.22, blue: 0.45)]
                                : [Color(red: 0.95, green: 0.55, blue: 0.25), Color(red: 0.92, green: 0.32, blue: 0.58)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                    )
                    .shadow(color: Color(red: 0.94, green: 0.42, blue: 0.44).opacity(0.38), radius: 10, y: 3)
                    .foregroundColor(.white)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 22)
        }
    }

    // MARK: - 4. 本地 Host 管理（多方案切换 + 快速添加）
    private var hostsView: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 顶部方案栏
            HStack(spacing: 8) {
                Text(L10n.text("Host 方案", "Profiles", lang: lang))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.white.opacity(0.65))

                Spacer()

                Button {
                    hostsManager.addNewProfile(lang: lang)
                } label: {
                    Label(L10n.text("新建方案", "New Profile", lang: lang), systemImage: "plus")
                        .font(.system(size: 12))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.white.opacity(0.08)))
                        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                        .foregroundColor(.white.opacity(0.9))
                }
                .buttonStyle(.plain)

                if let current = hostsManager.currentProfile, !current.isSystem {
                    Button {
                        hostsManager.deleteSelectedProfile()
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.red.opacity(0.16)))
                            .overlay(Capsule().stroke(Color.red.opacity(0.3), lineWidth: 1))
                            .foregroundColor(.red.opacity(0.9))
                    }
                    .buttonStyle(.plain)
                    .help(L10n.text("删除当前方案", "Delete Profile", lang: lang))
                }
            }
            .padding(.top, 14)

            // 方案标签与开关列表
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(hostsManager.profiles) { profile in
                        let isSelected = hostsManager.selectedProfileId == profile.id
                        HStack(spacing: 6) {
                            if !profile.isSystem {
                                Button {
                                    hostsManager.toggleProfile(profile.id)
                                } label: {
                                    Image(systemName: profile.isEnabled ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(profile.isEnabled ? Color(red: 0.20, green: 0.85, blue: 0.65) : .white.opacity(0.4))
                                        .font(.system(size: 13))
                                }
                                .buttonStyle(.plain)
                            } else {
                                Image(systemName: "lock.fill")
                                    .foregroundColor(.white.opacity(0.45))
                                    .font(.system(size: 11))
                            }

                            Button {
                                if profile.isSystem {
                                    hostsManager.refreshLiveSystemHostProfile()
                                }
                                hostsManager.selectedProfileId = profile.id
                            } label: {
                                Text(profile.name)
                                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                                    .foregroundColor(isSelected ? .white : .white.opacity(0.75))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(isSelected ? Color(red: 0.45, green: 0.42, blue: 0.96).opacity(0.32) : Color.white.opacity(0.06))
                        )
                        .overlay(
                            Capsule().stroke(isSelected ? Color(red: 0.58, green: 0.55, blue: 1.0).opacity(0.65) : Color.white.opacity(0.12), lineWidth: 1)
                        )
                    }
                }
            }

            // 快速添加一行表单（非系统方案时显示）
            if let current = hostsManager.currentProfile, !current.isSystem {
                HStack(spacing: 8) {
                    TextField(L10n.text("IP 地址 (如 127.0.0.1)", "IP (e.g. 127.0.0.1)", lang: lang), text: $quickIP)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 150)

                    TextField(L10n.text("域名 (如 test.local)", "Domain (e.g. test.local)", lang: lang), text: $quickDomain)
                        .textFieldStyle(.roundedBorder)
                        .frame(minWidth: 140)

                    TextField(L10n.text("备注 (可选)", "Note (optional)", lang: lang), text: $quickNote)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 110)

                    Button {
                        hostsManager.appendEntry(ip: quickIP, domain: quickDomain, note: quickNote)
                        quickIP = ""
                        quickDomain = ""
                        quickNote = ""
                    } label: {
                        Text(L10n.text("+ 添加", "+ Add", lang: lang))
                            .font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Color.white.opacity(0.12)))
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)
                    .disabled(quickIP.trimmingCharacters(in: .whitespaces).isEmpty || quickDomain.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }

            // Host 编辑区
            if let current = hostsManager.currentProfile {
                NoSpellCheckTextEditor(
                    text: Binding(
                        get: { current.content },
                        set: { hostsManager.updateSelectedContent($0) }
                    ),
                    isEditable: !current.isSystem
                )
                .padding(4)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 1)
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // 底部应用栏
            VStack(alignment: .leading, spacing: 6) {
                if hostsManager.hasPendingChanges {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundColor(.orange)
                            .font(.caption)
                        Text(L10n.text(
                            "您修改了 Host 内容或开关，请点击下方“应用到系统 Hosts”使其生效",
                            "You have unapplied changes. Click 'Apply to System' below to take effect.",
                            lang: lang
                        ))
                        .font(.caption)
                        .foregroundColor(.orange)
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        hostsManager.applyToSystem(lang: lang)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: 12))
                            Text(hostsManager.isApplying
                                 ? L10n.text("正在应用...", "Applying...", lang: lang)
                                 : L10n.text("应用到系统 Hosts", "Apply to System", lang: lang))
                                .font(.system(size: 13, weight: .semibold))
                            if hostsManager.hasPendingChanges {
                                Circle()
                                    .fill(Color.orange)
                                    .frame(width: 7, height: 7)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(
                            Capsule().fill(
                                LinearGradient(
                                    colors: hostsManager.hasPendingChanges
                                    ? [Color(red: 0.95, green: 0.55, blue: 0.25), Color(red: 0.92, green: 0.32, blue: 0.58)]
                                    : [Color(red: 0.45, green: 0.40, blue: 0.98), Color(red: 0.24, green: 0.65, blue: 0.98)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                        )
                        .shadow(
                            color: (hostsManager.hasPendingChanges ? Color.orange : Color(red: 0.38, green: 0.48, blue: 0.98)).opacity(0.42),
                            radius: 8,
                            y: 2
                        )
                        .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)
                    .disabled(hostsManager.isApplying)

                    Button {
                        hostsManager.restoreSystemDefault(lang: lang)
                    } label: {
                        Text(L10n.text("还原系统默认", "Restore Default", lang: lang))
                            .font(.system(size: 12))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                            .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                            .foregroundColor(.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)
                    .disabled(hostsManager.isApplying)

                    Spacer()

                    if let msg = hostsManager.statusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundColor(hostsManager.isSuccessMessage ? Color(red: 0.25, green: 0.85, blue: 0.55) : .orange)
                    }
                }
            }
            .padding(.bottom, 12)
        }
        .padding(.horizontal, 20)
    }

    private func summaryCard(title: String, value: String, dotColor: Color) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(dotColor)
                .frame(width: 9, height: 9)
                .shadow(color: dotColor.opacity(0.6), radius: 5)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.6))
                Text(value)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.13), lineWidth: 1)
        )
    }

    private var sortedRows: [PingResultRow] {
        if manager.sortOrder.isEmpty {
            return manager.rows
        }
        return manager.rows.sorted(using: manager.sortOrder)
    }

    // MARK: - 底部操作栏（网址列表 / 测速结果）
    private var bottomBarView: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let banner = manager.proxyCheckBanner {
                HStack(spacing: 6) {
                    Image(systemName: "network.badge.shield.half.filled")
                        .foregroundColor(Color(red: 0.35, green: 0.78, blue: 1.0))
                        .font(.caption)
                    Text(banner)
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.72))
                }
            }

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
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedTab = .results
                    }
                    manager.startTest(onlyFailed: false)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(L10n.text("开始测试", "Start Test", lang: lang))
                            .font(.system(size: 13.5, weight: .semibold))
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 9)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: manager.isRunning
                                    ? [Color.gray.opacity(0.4), Color.gray.opacity(0.3)]
                                    : [Color(red: 0.16, green: 0.80, blue: 0.68), Color(red: 0.22, green: 0.56, blue: 0.98)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
                    .shadow(
                        color: manager.isRunning ? .clear : Color(red: 0.20, green: 0.72, blue: 0.86).opacity(0.42),
                        radius: 10,
                        y: 3
                    )
                    .foregroundColor(.white)
                }
                .buttonStyle(.plain)
                .disabled(manager.isRunning)

                Button {
                    manager.stopTest()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 11))
                        Text(L10n.text("停止测试", "Stop", lang: lang))
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.white.opacity(manager.isRunning ? 0.12 : 0.05)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                    .foregroundColor(manager.isRunning ? .white : .white.opacity(0.4))
                }
                .buttonStyle(.plain)
                .disabled(!manager.isRunning)

                Button {
                    selectedTab = .results
                    manager.startTest(onlyFailed: true)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11.5))
                        Text(L10n.text("只重测失败项", "Retry Failed", lang: lang))
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.white.opacity((!manager.isRunning && manager.badCount > 0) ? 0.10 : 0.04)))
                    .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                    .foregroundColor((!manager.isRunning && manager.badCount > 0) ? .white.opacity(0.9) : .white.opacity(0.35))
                }
                .buttonStyle(.plain)
                .disabled(manager.isRunning || manager.badCount == 0)

                Spacer()

                if !manager.rows.isEmpty {
                    Text(L10n.text(
                        "已完成 \(manager.completedCount)/\(manager.rows.count) | 顺畅 \(manager.smoothCount) | 断线 \(manager.badCount)",
                        "Done \(manager.completedCount)/\(manager.rows.count) | Smooth \(manager.smoothCount) | Down \(manager.badCount)",
                        lang: lang
                    ))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundColor(.white.opacity(0.65))
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.18))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
        }
    }
}

private extension PingResultRow {
    var sortableAvgMs: Double {
        avgMs ?? 999_999.0
    }
}

@MainActor
private final class AuxiliaryWindowPresenter {
    private var settingsWindow: NSWindow?
    private var tipsWindow: NSWindow?

    func showSettings(manager: PingManager, speedManager: SpeedTestManager) {
        if let win = settingsWindow, win.isVisible {
            win.makeKeyAndOrderFront(nil)
            return
        }
        let win = makeFloatingWindow(size: NSSize(width: 495, height: 470))
        let rootView = SettingsSheetView(manager: manager, speedManager: speedManager) { [weak win] in
            win?.close()
        }
        win.contentView = NSHostingView(rootView: rootView)
        win.center()
        win.makeKeyAndOrderFront(nil)
        self.settingsWindow = win
    }

    func showTips(manager: PingManager) {
        if let win = tipsWindow, win.isVisible {
            win.makeKeyAndOrderFront(nil)
            return
        }
        let win = makeFloatingWindow(size: NSSize(width: 480, height: 430))
        let rootView = TipsSheetView(
            lang: manager.language,
            theme: manager.theme,
            opacity: manager.glassOpacity
        ) { [weak win] in
            win?.close()
        }
        win.contentView = NSHostingView(rootView: rootView)
        win.center()
        win.makeKeyAndOrderFront(nil)
        self.tipsWindow = win
    }

    private func makeFloatingWindow(size: NSSize) -> NSWindow {
        let win = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.titlebarAppearsTransparent = true
        win.titleVisibility = .hidden
        win.isMovableByWindowBackground = true
        win.isReleasedWhenClosed = false
        win.backgroundColor = .clear
        win.isOpaque = false
        return win
    }
}
