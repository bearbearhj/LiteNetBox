import Foundation
import Network
import Darwin

enum NetworkTester {
    /// 判断 IPv4 是否落在 198.18.0.0/15（常见代理软件 TUN 虚拟网卡网段）
    static func isProxyFakeIP(_ ip: String) -> Bool {
        var addr = in_addr()
        guard inet_pton(AF_INET, ip, &addr) == 1 else { return false }
        let hostOrder = UInt32(bigEndian: addr.s_addr)
        // 198.18.0.0/15 -> 0xC6120000, mask 0xFFFE0000
        return (hostOrder & 0xFFFE0000) == 0xC6120000
    }

    /// 获取本机活跃物理网卡名称与 IPv4 地址（如 en0）
    static func getPhysicalInterfaceInfo() -> (name: String, ip: String)? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = ptr {
            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isRunning = (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            if isUp && isRunning && !isLoopback,
               let addr = current.pointee.ifa_addr,
               addr.pointee.sa_family == UInt8(AF_INET) {
                let name = String(cString: current.pointee.ifa_name)
                // 物理网卡通常是 en0, en1 等，排除 utun, awdl, llw, bridge
                if name.hasPrefix("en") {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    if getnameinfo(addr, socklen_t(addr.pointee.sa_len),
                                   &hostname, socklen_t(hostname.count),
                                   nil, 0, NI_NUMERICHOST) == 0 {
                        let ip = String(cString: hostname)
                        if !ip.hasPrefix("169.254.") {
                            return (name, ip)
                        }
                    }
                }
            }
            ptr = current.pointee.ifa_next
        }
        return nil
    }

    /// 异步解析域名到 IPv4 地址（避免阻塞并发线程池）
    static func resolveTargetIP(host: String, channel: NetworkChannel) async -> String? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var resolved = resolveIPv4Sync(host: host)
                if channel == .physicalDirect, let ip = resolved, isProxyFakeIP(ip) {
                    if let realIP = resolveIPv4ViaDirectDNS(host: host, dnsServer: "223.5.5.5")
                        ?? resolveIPv4ViaDirectDNS(host: host, dnsServer: "119.29.29.29") {
                        resolved = realIP
                    }
                }
                continuation.resume(returning: resolved)
            }
        }
    }

    /// 同步解析域名到 IPv4 地址
    private static func resolveIPv4Sync(host: String) -> String? {
        var addr = in_addr()
        if inet_pton(AF_INET, host, &addr) == 1 {
            return host
        }
        var hints = addrinfo()
        hints.ai_family = AF_INET
        hints.ai_socktype = SOCK_STREAM
        var result: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &result) == 0, let res = result else {
            return nil
        }
        defer { freeaddrinfo(res) }
        var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
        if getnameinfo(res.pointee.ai_addr, res.pointee.ai_addrlen,
                       &hostname, socklen_t(hostname.count),
                       nil, 0, NI_NUMERICHOST) == 0 {
            return String(decoding: hostname.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }, as: UTF8.self)
        }
        return nil
    }

    /// 单次测速入口
    static func measureOnce(
        host: String,
        port: UInt16?,
        preResolvedIP: String?,
        mode: PingMode,
        channel: NetworkChannel,
        timeoutMs: Int
    ) async -> (resolvedIP: String?, latencyMs: Double?) {
        let resolvedIP: String?
        if let cached = preResolvedIP {
            resolvedIP = cached
        } else {
            resolvedIP = await resolveTargetIP(host: host, channel: channel)
        }

        guard let targetIP = resolvedIP else {
            return (nil, nil)
        }

        switch mode {
        case .tcp:
            let targetPort = port ?? 443
            let ms = await measureTCP(host: targetIP, port: targetPort, channel: channel, timeoutMs: timeoutMs)
            return (resolvedIP, ms)
        case .icmp:
            let ms = await measureICMP(ip: targetIP, channel: channel, timeoutMs: timeoutMs)
            return (resolvedIP, ms)
        }
    }

    /// 通过指定物理网卡直接向公共 DNS 发送 UDP 查询，绕过代理 Fake-IP
    private static func resolveIPv4ViaDirectDNS(host: String, dnsServer: String) -> String? {
        var addr = in_addr()
        if inet_pton(AF_INET, host, &addr) == 1 {
            return host
        }

        let sock = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard sock >= 0 else { return nil }
        defer { close(sock) }

        if let phys = getPhysicalInterfaceInfo() {
            var localAddr = sockaddr_in()
            localAddr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            localAddr.sin_family = sa_family_t(AF_INET)
            inet_pton(AF_INET, phys.ip, &localAddr.sin_addr)
            withUnsafePointer(to: &localAddr) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                    _ = bind(sock, saPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }

        var tv = timeval(tv_sec: 1, tv_usec: 0)
        setsockopt(sock, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        var destAddr = sockaddr_in()
        destAddr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        destAddr.sin_family = sa_family_t(AF_INET)
        destAddr.sin_port = in_port_t(53).bigEndian
        inet_pton(AF_INET, dnsServer, &destAddr.sin_addr)

        // 构造简单 DNS A 记录查询包
        var query: [UInt8] = [
            0x12, 0x34, // Transaction ID
            0x01, 0x00, // Standard query, recursion desired
            0x00, 0x01, // Questions: 1
            0x00, 0x00, // Answer RRs: 0
            0x00, 0x00, // Authority RRs: 0
            0x00, 0x00  // Additional RRs: 0
        ]
        for label in host.split(separator: ".") {
            let bytes = Array(label.utf8)
            if bytes.count > 63 { return nil }
            query.append(UInt8(bytes.count))
            query.append(contentsOf: bytes)
        }
        query.append(0x00) // End of QNAME
        query.append(contentsOf: [0x00, 0x01]) // QTYPE = A
        query.append(contentsOf: [0x00, 0x01]) // QCLASS = IN

        let sent = withUnsafePointer(to: &destAddr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                sendto(sock, query, query.count, 0, saPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard sent > 0 else { return nil }

        var buf = [UInt8](repeating: 0, count: 512)
        let recvd = recv(sock, &buf, buf.count, 0)
        guard recvd > 12 else { return nil }
        let anCount = (UInt16(buf[6]) << 8) | UInt16(buf[7])
        guard anCount > 0 else { return nil }

        // 简单解析最后一个 A 记录 (type 0x0001, class 0x0001, rdlength 4)
        var i = query.count
        while i + 12 <= recvd {
            // 跳过压缩指针或标签
            if (buf[i] & 0xC0) == 0xC0 {
                i += 2
            } else {
                while i < recvd && buf[i] != 0 { i += 1 }
                i += 1
            }
            if i + 10 > recvd { break }
            let rtype = (UInt16(buf[i]) << 8) | UInt16(buf[i + 1])
            let rdlen = (UInt16(buf[i + 8]) << 8) | UInt16(buf[i + 9])
            i += 10
            if rtype == 1 && rdlen == 4 && i + 4 <= recvd {
                return "\(buf[i]).\(buf[i + 1]).\(buf[i + 2]).\(buf[i + 3])"
            }
            i += Int(rdlen)
        }
        return nil
    }

    /// TCP 连接测速（使用 NWConnection，支持绑定物理网卡）
    private static func measureTCP(
        host: String,
        port: UInt16,
        channel: NetworkChannel,
        timeoutMs: Int
    ) async -> Double? {
        let params = NWParameters.tcp
        if channel == .physicalDirect, let phys = getPhysicalInterfaceInfo() {
            // 绑定到物理网卡的本地端点，并禁止走虚拟隧道接口
            params.requiredLocalEndpoint = NWEndpoint.hostPort(
                host: NWEndpoint.Host(phys.ip),
                port: .any
            )
            params.prohibitedInterfaceTypes = [.other]
        }

        let endpoint = NWEndpoint.hostPort(
            host: NWEndpoint.Host(host),
            port: NWEndpoint.Port(rawValue: port) ?? .https
        )
        let connection = NWConnection(to: endpoint, using: params)
        let start = DispatchTime.now()

        return await withCheckedContinuation { continuation in
            let stateBox = ContinuationStateBox(continuation: continuation, connection: connection)

            let timeoutSec = Double(timeoutMs) / 1000.0
            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + timeoutSec) {
                stateBox.finish(nil)
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let end = DispatchTime.now()
                    let nano = end.uptimeNanoseconds - start.uptimeNanoseconds
                    let ms = Double(nano) / 1_000_000.0
                    stateBox.finish(ms)
                case .waiting(let error):
                    // 遇到明确的连接被拒绝或网络不可达，立即判定失败，不再傻等超时
                    if case .posix(let code) = error,
                       code == .ECONNREFUSED || code == .EHOSTUNREACH || code == .ENETUNREACH {
                        stateBox.finish(nil)
                    }
                case .failed, .cancelled:
                    stateBox.finish(nil)
                default:
                    break
                }
            }
            connection.start(queue: DispatchQueue.global(qos: .userInitiated))
        }
    }

    /// 非特权 ICMP Ping 测速（SOCK_DGRAM + IPPROTO_ICMP）
    private static func measureICMP(
        ip: String,
        channel: NetworkChannel,
        timeoutMs: Int
    ) async -> Double? {
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let sock = socket(AF_INET, SOCK_DGRAM, IPPROTO_ICMP)
                guard sock >= 0 else {
                    continuation.resume(returning: nil)
                    return
                }
                defer { close(sock) }

                if channel == .physicalDirect, let phys = getPhysicalInterfaceInfo() {
                    var localAddr = sockaddr_in()
                    localAddr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                    localAddr.sin_family = sa_family_t(AF_INET)
                    inet_pton(AF_INET, phys.ip, &localAddr.sin_addr)
                    withUnsafePointer(to: &localAddr) { ptr in
                        ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                            _ = bind(sock, saPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                        }
                    }
                }

                var tv = timeval(
                    tv_sec: timeoutMs / 1000,
                    tv_usec: Int32((timeoutMs % 1000) * 1000)
                )
                setsockopt(sock, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

                var destAddr = sockaddr_in()
                destAddr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                destAddr.sin_family = sa_family_t(AF_INET)
                guard inet_pton(AF_INET, ip, &destAddr.sin_addr) == 1 else {
                    continuation.resume(returning: nil)
                    return
                }

                // 构造 8 字节 ICMP Echo Request + 8 字节 payload
                var packet = [UInt8](repeating: 0, count: 16)
                packet[0] = 8 // Echo Request
                packet[1] = 0 // Code
                let pid = UInt16(ProcessInfo.processInfo.processIdentifier & 0xFFFF)
                let seq = UInt16.random(in: 1...60000)
                packet[4] = UInt8(pid >> 8)
                packet[5] = UInt8(pid & 0xFF)
                packet[6] = UInt8(seq >> 8)
                packet[7] = UInt8(seq & 0xFF)

                let cksum = icmpChecksum(packet)
                packet[2] = UInt8(cksum >> 8)
                packet[3] = UInt8(cksum & 0xFF)

                let start = DispatchTime.now()
                let sent = withUnsafePointer(to: &destAddr) { ptr in
                    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                        sendto(sock, packet, packet.count, 0, saPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                    }
                }
                guard sent > 0 else {
                    continuation.resume(returning: nil)
                    return
                }

                var recvBuf = [UInt8](repeating: 0, count: 1024)
                let recvd = recv(sock, &recvBuf, recvBuf.count, 0)
                if recvd > 0 {
                    // 校验 IPv4 头部与 ICMP Echo Reply (Type == 0)
                    let ipVersion = recvBuf[0] >> 4
                    let ihl = ipVersion == 4 ? Int(recvBuf[0] & 0x0F) * 4 : 0
                    if recvd >= ihl + 8 {
                        let icmpType = recvBuf[ihl]
                        let recvSeq = (UInt16(recvBuf[ihl + 6]) << 8) | UInt16(recvBuf[ihl + 7])
                        if icmpType == 0 && recvSeq == seq {
                            let end = DispatchTime.now()
                            let nano = end.uptimeNanoseconds - start.uptimeNanoseconds
                            continuation.resume(returning: Double(nano) / 1_000_000.0)
                            return
                        }
                    }
                }
                continuation.resume(returning: nil)
            }
        }
    }

    private static func icmpChecksum(_ data: [UInt8]) -> UInt16 {
        var sum: UInt32 = 0
        var i = 0
        while i < data.count - 1 {
            let word = (UInt32(data[i]) << 8) | UInt32(data[i + 1])
            sum += word
            i += 2
        }
        if i < data.count {
            sum += UInt32(data[i]) << 8
        }
        while (sum >> 16) != 0 {
            sum = (sum & 0xFFFF) + (sum >> 16)
        }
        return ~UInt16(sum & 0xFFFF)
    }
}

private final class ContinuationStateBox: @unchecked Sendable {
    private let lock = NSLock()
    private var finished = false
    private let continuation: CheckedContinuation<Double?, Never>
    private let connection: NWConnection

    init(continuation: CheckedContinuation<Double?, Never>, connection: NWConnection) {
        self.continuation = continuation
        self.connection = connection
    }

    func finish(_ value: Double?) {
        lock.lock()
        defer { lock.unlock() }
        guard !finished else { return }
        finished = true
        connection.cancel()
        continuation.resume(returning: value)
    }
}
