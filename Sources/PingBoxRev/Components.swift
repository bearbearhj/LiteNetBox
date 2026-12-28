import SwiftUI
import AppKit

/// 彻底关闭拼写检查与自动纠错的多行文本框（无红波浪线）
struct NoSpellCheckTextEditor: NSViewRepresentable {
    @Binding var text: String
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
        textView.font = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.textContainerInset = NSSize(width: 8, height: 8)
        textView.string = text

        scrollView.hasVerticalScroller = true
        scrollView.borderType = .bezelBorder
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        guard let textView = nsView.documentView as? NSTextView else { return }
        if textView.string != text {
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

/// 极简“? 使用小贴士”弹窗
struct TipsSheetView: View {
    let lang: AppLanguage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "questionmark.circle.fill")
                    .font(.title2)
                    .foregroundColor(.accentColor)
                Text(L10n.text("使用小贴士", "Quick Tips", lang: lang))
                    .font(.title2.bold())
                Spacer()
                Button(L10n.text("关闭", "Close", lang: lang)) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    tipCard(
                        title: L10n.text(
                            "1. 遇到“代理接管(非真实直连)”怎么办？",
                            "1. What does 'Proxy Hijacked' mean?",
                            lang: lang
                        ),
                        content: L10n.text(
                            "如果您开启了代理软件（如 FlClash 的 TUN 模式），软件测到的其实是代理虚拟网卡的本地响应速度，而不是您家宽带的真实速度。\n排查方法：请到“简单设置”里，把网络通道切换为“物理网卡直连（如 Wi-Fi）”，或者暂时关闭代理软件后再测。",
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
                            "国内很多网站为了安全，默认禁止了常规的 Ping 探测，或者当前网络没有联网。\n排查方法：\n① 在“简单设置”中确认测速方式为“模拟网页连接（默认）”；\n② 检查电脑是否正常连上 Wi-Fi 或网线；\n③ 如果只测特定端口，可以在网址后面加上冒号和端口，例如 example.com:8443。",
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
                }
            }
        }
        .padding(20)
        .frame(width: 480, height: 390)
    }

    private func tipCard(title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            Text(content)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(8)
    }
}

/// 简单设置弹窗（无复杂图标，疏朗合理排版）
struct SettingsSheetView: View {
    @ObservedObject var manager: PingManager
    @Environment(\.dismiss) private var dismiss

    private var lang: AppLanguage { manager.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(L10n.text("简单设置", "Settings", lang: lang))
                    .font(.title3.bold())
                Spacer()
                Button(L10n.text("完成", "Done", lang: lang)) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }

            Divider()

            VStack(spacing: 0) {
                settingRow(title: L10n.text("每项测试次数", "Tests per Target", lang: lang)) {
                    HStack(spacing: 16) {
                        Stepper(value: $manager.testCount, in: 1...50) {
                            Text("\(manager.testCount) \(L10n.text("次", "times", lang: lang))")
                                .monospacedDigit()
                                .frame(minWidth: 50, alignment: .leading)
                        }
                        .disabled(manager.isContinuous)

                        Toggle(L10n.text("持续监测", "Continuous", lang: lang), isOn: $manager.isContinuous)
                    }
                }

                Divider().padding(.horizontal, 12)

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

                Divider().padding(.horizontal, 12)

                settingRow(title: L10n.text("测速方式", "Test Mode", lang: lang)) {
                    Picker("", selection: $manager.pingMode) {
                        ForEach(PingMode.allCases) { mode in
                            Text(mode.title(lang)).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Divider().padding(.horizontal, 12)

                settingRow(title: L10n.text("网络通道选择", "Network Channel", lang: lang)) {
                    Picker("", selection: $manager.networkChannel) {
                        ForEach(NetworkChannel.allCases) { ch in
                            Text(ch.title(lang)).tag(ch)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Divider().padding(.horizontal, 12)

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

            Text(L10n.text(
                "所有设置选择后会自动保存，下次打开软件依然有效。",
                "All settings are saved automatically.",
                lang: lang
            ))
            .font(.caption)
            .foregroundColor(.secondary)
        }
        .padding(22)
        .frame(width: 540, height: 375)
    }

    private func settingRow<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Text(title)
                .font(.body)
                .frame(width: 165, alignment: .leading)
            content()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }
}
