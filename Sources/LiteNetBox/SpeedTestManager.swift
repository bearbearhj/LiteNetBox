import Foundation
import SwiftUI

struct SpeedTestNode: Identifiable, Hashable {
    let id: String
    let zhName: String
    let enName: String
    let url: String

    func name(_ lang: AppLanguage) -> String {
        L10n.text(zhName, enName, lang: lang)
    }
}

@MainActor
final class SpeedTestManager: NSObject, ObservableObject {
    @Published var selectedNodeId: String = "aliyun"
    @Published var customNodeURL: String = "" {
        didSet {
            UserDefaults.standard.set(customNodeURL, forKey: "LiteNetBox.customSpeedURL")
        }
    }
    @Published var isTesting: Bool = false
    @Published var progress: Double = 0.0
    @Published var currentMBps: Double = 0.0
    @Published var peakMBps: Double = 0.0
    @Published var totalDownloadedMB: Double = 0.0
    @Published var speedHistory: [Double] = []
    @Published var errorMessage: String? = nil
    @Published var hasFinishedOnce: Bool = false
    @Published var proxyCheckBanner: String? = nil

    private let builtInNodes: [SpeedTestNode] = [
        SpeedTestNode(
            id: "aliyun",
            zhName: "国内高速 · 阿里云镜像",
            enName: "China · Aliyun Mirror",
            url: "https://mirrors.aliyun.com/ubuntu/ls-lR.gz"
        ),
        SpeedTestNode(
            id: "tencent",
            zhName: "国内高速 · 腾讯云镜像",
            enName: "China · Tencent Mirror",
            url: "https://mirrors.cloud.tencent.com/ubuntu/ls-lR.gz"
        ),
        SpeedTestNode(
            id: "cloudflare",
            zhName: "海外/跨境 · Cloudflare",
            enName: "Global · Cloudflare",
            url: "https://speed.cloudflare.com/__down?bytes=200000000"
        )
    ]

    var nodes: [SpeedTestNode] {
        let trimmedCustom = customNodeURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedCustom.isEmpty {
            return builtInNodes + [
                SpeedTestNode(
                    id: "custom",
                    zhName: "自定义测速节点",
                    enName: "Custom Server",
                    url: trimmedCustom
                )
            ]
        }
        return builtInNodes
    }

    private let durationSec: Double = 10.0
    private var session: URLSession?
    private var dataTask: URLSessionDataTask?
    private var sampleTimer: Timer?
    private var startTime: Date?
    private var lastSampleTime: Date?
    private let counter = ByteCounter()
    private var currentActiveURL: URL?

    override init() {
        super.init()
        customNodeURL = UserDefaults.standard.string(forKey: "LiteNetBox.customSpeedURL") ?? ""
    }

    var currentMbps: Double { currentMBps * 8.0 }
    var peakMbps: Double { peakMBps * 8.0 }

    func evaluationText(_ lang: AppLanguage) -> String {
        let mbps = peakMbps
        if mbps <= 0 {
            return L10n.text("点击下方按钮开始测试真实下载速度", "Click Start to test your download speed", lang: lang)
        } else if mbps >= 300 {
            return L10n.text(
                "极速宽带（约 \(Int(mbps))M），看 4K 视频、下载大文件飞快",
                "極速寬頻（約 \(Int(mbps))M），看 4K 影片、下載大檔案飛快",
                "Ultra-fast (~\(Int(mbps)) Mbps), great for 4K streaming & large downloads",
                lang: lang
            )
        } else if mbps >= 80 {
            return L10n.text(
                "高速流畅（约 \(Int(mbps))M），高清视频与日常下载毫无压力",
                "高速流暢（約 \(Int(mbps))M），高畫質影片與日常下載毫無壓力",
                "Fast (~\(Int(mbps)) Mbps), smooth HD streaming & everyday downloads",
                lang: lang
            )
        } else if mbps >= 20 {
            return L10n.text(
                "速度一般（约 \(Int(mbps))M），刷网页没问题，大文件下载偏慢",
                "速度一般（約 \(Int(mbps))M），瀏覽網頁沒問題，大檔案下載偏慢",
                "Moderate (~\(Int(mbps)) Mbps), fine for browsing, slower for large files",
                lang: lang
            )
        } else {
            return L10n.text(
                "当前网速较慢（约 \(String(format: "%.1f", mbps))M），建议检查 Wi-Fi 或切换节点",
                "目前網速較慢（約 \(String(format: "%.1f", mbps))M），建議檢查 Wi-Fi 或切換節點",
                "Slow (~\(String(format: "%.1f", mbps)) Mbps), check Wi-Fi or switch node",
                lang: lang
            )
        }
    }

    func startTest(channel: NetworkChannel = .auto, lang: AppLanguage = .system) {
        stopTest()
        let activeNode = nodes.first(where: { $0.id == selectedNodeId }) ?? nodes.first
        guard let node = activeNode,
              let url = URL(string: node.url),
              url.scheme == "http" || url.scheme == "https" else {
            errorMessage = L10n.text("测速地址格式无效，请检查设置中的自定义地址", "Invalid test URL, please check Settings", lang: lang)
            return
        }

        // 自动检验代理状态：有代理走系统代理，无代理走直连
        let check = NetworkTester.detectSystemProxyStatus()
        let useProxy = check.hasProxy
        proxyCheckBanner = useProxy
            ? L10n.text("当前经过代理测速", "目前經過代理測速", "Testing via System Proxy", lang: lang)
            : L10n.text("当前为直连测速", "目前為直連測速", "Testing via Direct Connection", lang: lang)

        currentActiveURL = url
        errorMessage = nil
        hasFinishedOnce = false
        isTesting = true
        progress = 0
        currentMBps = 0
        peakMBps = 0
        totalDownloadedMB = 0
        speedHistory = []
        counter.reset()

        let config = useProxy ? URLSessionConfiguration.default : URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = durationSec + 5
        if !useProxy {
            config.connectionProxyDictionary = [:]
        }

        let delegateProxy = StreamDelegateProxy(
            onBytes: { [counter] bytesCount in
                counter.add(bytesCount)
            },
            onChunkFinished: { [weak self] in
                Task { @MainActor in
                    self?.continueStreamIfNeeded()
                }
            },
            onFailure: { [weak self] errMsg in
                Task { @MainActor in
                    guard let self = self, self.isTesting else { return }
                    self.errorMessage = errMsg
                    self.stopTest()
                }
            }
        )

        let newSession = URLSession(configuration: config, delegate: delegateProxy, delegateQueue: nil)
        self.session = newSession

        let now = Date()
        startTime = now
        lastSampleTime = now

        sampleTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.sampleTick()
            }
        }

        launchRequest(on: newSession, url: url)
    }

    private func launchRequest(on session: URLSession, url: URL) {
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36", forHTTPHeaderField: "User-Agent")
        let task = session.dataTask(with: request)
        self.dataTask = task
        task.resume()
    }

    private func continueStreamIfNeeded() {
        guard isTesting, let session = session, let url = currentActiveURL,
              let start = startTime, Date().timeIntervalSince(start) < durationSec else {
            return
        }
        launchRequest(on: session, url: url)
    }

    func stopTest() {
        sampleTimer?.invalidate()
        sampleTimer = nil
        dataTask?.cancel()
        dataTask = nil
        session?.invalidateAndCancel()
        session = nil
        if isTesting {
            isTesting = false
            hasFinishedOnce = true
        }
    }

    private func sampleTick() {
        guard isTesting, let start = startTime, let last = lastSampleTime else { return }
        let now = Date()
        let elapsed = now.timeIntervalSince(start)
        let dt = max(now.timeIntervalSince(last), 0.05)
        lastSampleTime = now

        let (bytesInTick, allBytes) = counter.snapshotAndResetInterval()

        let mbps = (Double(bytesInTick) / (1024.0 * 1024.0)) / dt
        if speedHistory.isEmpty {
            currentMBps = mbps
        } else {
            currentMBps = currentMBps * 0.4 + mbps * 0.6
        }
        if currentMBps > peakMBps {
            peakMBps = currentMBps
        }
        totalDownloadedMB = Double(allBytes) / (1024.0 * 1024.0)
        speedHistory.append(currentMBps)
        if speedHistory.count > 50 {
            speedHistory.removeFirst()
        }

        progress = min(elapsed / durationSec, 1.0)
        if elapsed >= durationSec {
            progress = 1.0
            stopTest()
        }
    }
}

private final class StreamDelegateProxy: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let onBytes: @Sendable (Int64) -> Void
    private let onChunkFinished: @Sendable () -> Void
    private let onFailure: @Sendable (String) -> Void

    init(onBytes: @escaping @Sendable (Int64) -> Void,
         onChunkFinished: @escaping @Sendable () -> Void,
         onFailure: @escaping @Sendable (String) -> Void) {
        self.onBytes = onBytes
        self.onChunkFinished = onChunkFinished
        self.onFailure = onFailure
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask,
                    didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
            completionHandler(.cancel)
            onFailure("测速节点返回异常状态 (HTTP \(http.statusCode))，请切换其他节点")
            return
        }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        onBytes(Int64(data.count))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let err = error as NSError? {
            if err.code != NSURLErrorCancelled {
                onFailure(err.localizedDescription)
            }
        } else {
            onChunkFinished()
        }
    }
}

private final class ByteCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var totalBytes: Int64 = 0
    private var intervalBytes: Int64 = 0

    func reset() {
        lock.lock()
        totalBytes = 0
        intervalBytes = 0
        lock.unlock()
    }

    func add(_ count: Int64) {
        lock.lock()
        totalBytes += count
        intervalBytes += count
        lock.unlock()
    }

    func snapshotAndResetInterval() -> (interval: Int64, total: Int64) {
        lock.lock()
        let i = intervalBytes
        let t = totalBytes
        intervalBytes = 0
        lock.unlock()
        return (i, t)
    }
}
