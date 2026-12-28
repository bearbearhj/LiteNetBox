import SwiftUI
import AppKit

/// 彻底关闭拼写检查与自动纠错的多行文本框（无红波浪线）
struct NoSpellCheckTextEditor: NSViewRepresentable {
    @Binding var text: String
    var isEditable: Bool = true
    var onTextChange: (() -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        guard let textView = scrollView.documentView as? NSTextView else {
            return scrollView
        }

        textView.delegate = context.coordinator
        textView.font = NSFont.monospacedSystemFont(ofSize: 13.5, weight: .regular)
        textView.isRichText = false
        textView.isEditable = isEditable
        textView.drawsBackground = false
        textView.textColor = NSColor.white.withAlphaComponent(isEditable ? 0.92 : 0.6)
        textView.insertionPointColor = NSColor.systemTeal
        textView.allowsUndo = true
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.textContainerInset = NSSize(width: 12, height: 12)
        textView.string = text

        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        guard let textView = nsView.documentView as? NSTextView else { return }
        textView.isEditable = isEditable
        textView.textColor = NSColor.white.withAlphaComponent(isEditable ? 0.92 : 0.6)
        // 避免打断中文输入法组字状态
        if !textView.hasMarkedText() && textView.string != text {
            textView.string = text
        }
    }

    class Coordinator: NSObject, NSTextViewDelegate {
        var parent: NoSpellCheckTextEditor

        init(_ parent: NoSpellCheckTextEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
            parent.onTextChange?()
        }
    }
}

/// 波动情况（迷你曲线）
struct SparklineView: View {
    let values: [Double]
    let color: Color

    var body: some View {
        GeometryReader { geo in
            if values.count < 2 {
                Path { path in
                    let y = geo.size.height / 2
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: geo.size.width, y: y))
                }
                .stroke(Color.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            } else {
                let minVal = values.min() ?? 0
                let maxVal = max((values.max() ?? 1), minVal + 1)
                let stepX = geo.size.width / CGFloat(values.count - 1)

                Path { path in
                    for (index, val) in values.enumerated() {
                        let x = CGFloat(index) * stepX
                        let normalized = (val - minVal) / (maxVal - minVal)
                        let y = geo.size.height - CGFloat(normalized) * (geo.size.height - 4) - 2
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(color, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(height: 18)
    }
}

/// 弹窗统一的深邃渐变背景
private struct SheetAtmosphericBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.09, green: 0.10, blue: 0.16),
                    Color(red: 0.12, green: 0.11, blue: 0.21),
                    Color(red: 0.08, green: 0.13, blue: 0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color(red: 0.30, green: 0.26, blue: 0.85).opacity(0.24), .clear],
                center: .topLeading,
                startRadius: 10,
                endRadius: 360
            )
            RadialGradient(
                colors: [Color(red: 0.14, green: 0.74, blue: 0.68).opacity(0.18), .clear],
                center: .bottomTrailing,
                startRadius: 10,
                endRadius: 360
            )
        }
        .ignoresSafeArea()
    }
}

/// 极简“? 使用小贴士”弹窗（CleanMyMac 玻璃风格）
struct TipsSheetView: View {
    let lang: AppLanguage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            SheetAtmosphericBackground()

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(L10n.text("使用小贴士", "Quick Tips", lang: lang))
                        .font(.title3.bold())
                        .foregroundColor(.white)
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Text(L10n.text("关闭", "Close", lang: lang))
                            .font(.system(size: 12.5, weight: .medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.white.opacity(0.10)))
                            .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1))
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                }

                Rectangle()
                    .fill(Color.white.opacity(0.10))
                    .frame(height: 1)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        tipCard(
                            title: L10n.text(
                                "1. 遇到“代理接管(非真实直连)”怎么办？",
                                "1. What does 'Proxy Hijacked' mean?",
                                lang: lang
                            ),
                            content: L10n.text(
                                "如果您开启了代理软件（如 FlClash 的 TUN 模式），软件测到的其实是代理虚拟网卡的本地响应速度，而不是您家宽带的真实速度。\n排查方法：请到“设置”里，把网络通道切换为“物理网卡直连（如 Wi-Fi）”，或者暂时关闭代理软件后再测。",
                                "When a proxy (e.g., FlClash TUN mode) is enabled, tests may hit the virtual adapter instead of your real broadband.\nSolution: Switch 'Network Channel' to 'Physical NIC Direct' in Settings, or temporarily turn off your proxy.",
                                lang: lang
                            )
                        )

                        tipCard(
                            title: L10n.text(
                                "2. 为什么全部显示红字（断线/卡顿）？",
                                "2. Why is everything showing Red (Bad/Down)?",
                                lang: lang
                            ),
                            content: L10n.text(
                                "国内很多网站为了安全，默认禁止了常规的 Ping 探测，或者当前网络没有联网。\n排查方法：\n① 在“设置”中确认测速方式为“模拟网页连接（默认）”；\n② 检查电脑是否正常连上 Wi-Fi 或网线；\n③ 如果只测特定端口，可以在网址后面加上冒号和端口，例如 example.com:8443。",
                                "Many servers block standard ICMP Ping for security.\nTroubleshooting:\n1. Ensure Test Mode is set to 'Web Connection (Default, TCP)' in Settings;\n2. Check your Wi-Fi or Ethernet connection;\n3. You can specify a custom port like example.com:8443.",
                                lang: lang
                            )
                        )

                        tipCard(
                            title: L10n.text(
                                "3. 怎么看懂红、黄、绿颜色？",
                                "3. What do Green, Yellow, and Red mean?",
                                lang: lang
                            ),
                            content: L10n.text(
                                "• 绿色（顺畅）：平均响应小于 100 毫秒且无丢包，打开网页非常快。\n• 黄色（偏慢）：100 ~ 250 毫秒，或存在少量丢包，可能会有一点卡顿。\n• 红色（严重卡顿/断线）：大于 250 毫秒、严重丢包(≥50%)或直接超时连不上。",
                                "• Green (Smooth): Avg < 100ms with 0% packet loss.\n• Yellow (Slow): 100–250ms or minor packet loss.\n• Red (Bad/Down): > 250ms, heavy packet loss (≥50%), or timeout.",
                                lang: lang
                            )
                        )

                        tipCard(
                            title: L10n.text(
                                "4. 宽带测速会占硬盘空间吗？",
                                "4. Does Speed Test create temp files?",
                                lang: lang
                            ),
                            content: L10n.text(
                                "不会！宽带测速全程在内存中统计数据，不会向硬盘写入任何临时文件，关闭即净。您也可以在“设置”里填入自定义的测速文件网址。",
                                "No! Speed Test streams purely in memory with zero disk cache. You can also add a custom test file URL in Settings.",
                                lang: lang
                            )
                        )

                        tipCard(
                            title: L10n.text(
                                "5. 修改 Host 后为什么还要点“应用”并输密码？",
                                "5. Why does Host Manager ask for password on Apply?",
                                lang: lang
                            ),
                            content: L10n.text(
                                "为了安全，macOS 不允许普通软件悄悄修改系统 /etc/hosts 文件。平时在软件里编辑草稿无需密码；改完后记得点击左下角的“应用到系统 Hosts”并验证一次指纹或密码，才会真正生效并刷新网络缓存。",
                                "macOS protects /etc/hosts for security. Editing drafts requires no password; click 'Apply to System' and authorize once to make changes live and flush DNS.",
                                lang: lang
                            )
                        )
                    }
                }
            }
            .padding(22)
        }
        .preferredColorScheme(.dark)
        .frame(width: 520, height: 470)
    }

    private func tipCard(title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundColor(.white)
            Text(content)
                .font(.system(size: 12.5))
                .foregroundColor(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 1)
        )
    }
}

/// 简单设置弹窗（CleanMyMac 玻璃风格 + 版本号与 GitHub 地址 + 自定义测速节点）
struct SettingsSheetView: View {
    @ObservedObject var manager: PingManager
    @ObservedObject var speedManager: SpeedTestManager
    @Environment(\.dismiss) private var dismiss

    private var lang: AppLanguage { manager.language }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    var body: some View {
        ZStack {
            SheetAtmosphericBackground()

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(L10n.text("简单设置", "Settings", lang: lang))
                        .font(.title3.bold())
                        .foregroundColor(.white)
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Text(L10n.text("完成", "Done", lang: lang))
                            .font(.system(size: 12.5, weight: .semibold))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 6)
                            .background(
                                Capsule().fill(
                                    LinearGradient(
                                        colors: [Color(red: 0.16, green: 0.80, blue: 0.68), Color(red: 0.22, green: 0.56, blue: 0.98)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                            )
                            .foregroundColor(.white)
                    }
                    .buttonStyle(.plain)
                    .keyboardShortcut(.cancelAction)
                }

                Rectangle()
                    .fill(Color.white.opacity(0.10))
                    .frame(height: 1)

                VStack(spacing: 0) {
                    settingRow(title: L10n.text("每项测试次数", "Tests per Target", lang: lang)) {
                        HStack(spacing: 16) {
                            Stepper(value: $manager.testCount, in: 1...50) {
                                Text("\(manager.testCount) \(L10n.text("次", "times", lang: lang))")
                                    .monospacedDigit()
                                    .foregroundColor(.white)
                                    .frame(minWidth: 50, alignment: .leading)
                            }
                            .disabled(manager.isContinuous)

                            Toggle(L10n.text("持续监测", "Continuous", lang: lang), isOn: $manager.isContinuous)
                                .foregroundColor(.white.opacity(0.88))
                        }
                    }

                    glassDivider

                    settingRow(title: L10n.text("每次等待时间（超时）", "Timeout per Test", lang: lang)) {
                        Picker("", selection: $manager.timeoutMs) {
                            Text(L10n.text("1.0 秒 (1000ms)", "1.0s (1000ms)", lang: lang)).tag(1000)
                            Text(L10n.text("1.5 秒 (1500ms，默认)", "1.5s (1500ms, Default)", lang: lang)).tag(1500)
                            Text(L10n.text("2.0 秒 (2000ms)", "2.0s (2000ms)", lang: lang)).tag(2000)
                            Text(L10n.text("3.0 秒 (3000ms)", "3.0s (3000ms)", lang: lang)).tag(3000)
                        }
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    glassDivider

                    settingRow(title: L10n.text("测速方式", "Test Mode", lang: lang)) {
                        Picker("", selection: $manager.pingMode) {
                            ForEach(PingMode.allCases) { mode in
                                Text(mode.title(lang)).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    glassDivider

                    settingRow(title: L10n.text("网络通道选择", "Network Channel", lang: lang)) {
                        Picker("", selection: $manager.networkChannel) {
                            ForEach(NetworkChannel.allCases) { ch in
                                Text(ch.title(lang)).tag(ch)
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    glassDivider

                    settingRow(title: L10n.text("自定义宽带测速地址", "Custom Speed Test URL", lang: lang)) {
                        TextField(
                            L10n.text("选填，如 https://.../file.bin", "Optional, e.g. https://.../file.bin", lang: lang),
                            text: $speedManager.customNodeURL
                        )
                        .textFieldStyle(.roundedBorder)
                    }

                    glassDivider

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
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.14), lineWidth: 1)
                )

                // 底部关于信息卡片：版本号、本项目主页、姊妹项目 LiteMark
                VStack(spacing: 0) {
                    settingRow(title: L10n.text("当前版本", "Version", lang: lang)) {
                        Text("v\(appVersion)")
                            .font(.system(size: 12.5, design: .monospaced))
                            .foregroundColor(.white.opacity(0.82))
                    }

                    glassDivider

                    settingRow(title: L10n.text("本项目 GitHub 主页", "Project GitHub", lang: lang)) {
                        Link("https://github.com/bearbearhj/LiteNetBox",
                             destination: URL(string: "https://github.com/bearbearhj/LiteNetBox")!)
                        .font(.system(size: 12.5))
                        .foregroundColor(Color(red: 0.35, green: 0.78, blue: 1.0))
                    }

                    glassDivider

                    settingRow(title: L10n.text("简约 Markdown 和文本编辑器", "Markdown & Text Editor", lang: lang)) {
                        Link("https://github.com/bearbearhj/LiteMark",
                             destination: URL(string: "https://github.com/bearbearhj/LiteMark")!)
                        .font(.system(size: 12.5))
                        .foregroundColor(Color(red: 0.35, green: 0.78, blue: 1.0))
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )

                Text(L10n.text(
                    "所有设置选择后会自动保存，下次打开软件依然有效。",
                    "All settings are saved automatically.",
                    lang: lang
                ))
                .font(.caption)
                .foregroundColor(.white.opacity(0.55))
            }
            .padding(22)
        }
        .preferredColorScheme(.dark)
        .frame(width: 570, height: 555)
    }

    private var glassDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(height: 1)
            .padding(.horizontal, 14)
    }

    private func settingRow<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(.white.opacity(0.88))
                .frame(width: 165, alignment: .leading)
            content()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
