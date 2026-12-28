import Foundation
import AppKit

struct HostProfile: Identifiable, Hashable, Codable {
    let id: String
    var name: String
    var content: String
    var isEnabled: Bool
    var isSystem: Bool
}

@MainActor
final class HostsManager: ObservableObject {
    @Published var profiles: [HostProfile] = []
    @Published var selectedProfileId: String = "custom1"
    @Published var statusMessage: String? = nil
    @Published var isSuccessMessage: Bool = true
    @Published var isApplying: Bool = false
    @Published var hasPendingChanges: Bool = false

    private let defaults = UserDefaults.standard
    private let profilesKey = "LiteNetBox.hosts.profiles.v1"
    private let backupKey = "LiteNetBox.hosts.systemBackup.v1"

    private let startMarker = "# --- LiteNetBox Start ---"
    private let endMarker = "# --- LiteNetBox End ---"

    init() {
        loadProfiles()
    }

    var selectedProfileIndex: Int? {
        profiles.firstIndex(where: { $0.id == selectedProfileId })
    }

    var currentProfile: HostProfile? {
        guard let idx = selectedProfileIndex else { return nil }
        return profiles[idx]
    }

    func loadProfiles() {
        _ = readCleanSystemHosts()
        let liveSystemHosts = readLiveSystemHosts()

        if let data = defaults.data(forKey: profilesKey),
           var decoded = try? JSONDecoder().decode([HostProfile].self, from: data),
           !decoded.isEmpty {
            if let sysIdx = decoded.firstIndex(where: { $0.isSystem }) {
                decoded[sysIdx].name = "当前系统 Hosts (只读)"
                decoded[sysIdx].content = liveSystemHosts
            }
            profiles = decoded
        } else {
            profiles = [
                HostProfile(
                    id: "system",
                    name: "当前系统 Hosts (只读)",
                    content: liveSystemHosts,
                    isEnabled: true,
                    isSystem: true
                ),
                HostProfile(
                    id: "github",
                    name: "常用加速示例",
                    content: """
                    # 开启开关并点击“应用到系统”即可生效
                    # 140.82.113.4    github.com
                    # 185.199.108.133 raw.githubusercontent.com
                    """,
                    isEnabled: false,
                    isSystem: false
                ),
                HostProfile(
                    id: "custom1",
                    name: "自定义方案 1",
                    content: """
                    # 每行格式：IP地址  域名  # 可选备注
                    # 例如：127.0.0.1  mytest.local  # 本地测试
                    """,
                    isEnabled: false,
                    isSystem: false
                )
            ]
        }

        if !profiles.contains(where: { $0.id == selectedProfileId }) {
            selectedProfileId = profiles.last?.id ?? "system"
        }
    }

    private func readLiveSystemHosts() -> String {
        (try? String(contentsOfFile: "/etc/hosts", encoding: .utf8)) ?? "127.0.0.1\tlocalhost\n"
    }

    func refreshLiveSystemHostProfile() {
        if let sysIdx = profiles.firstIndex(where: { $0.isSystem }) {
            profiles[sysIdx].content = readLiveSystemHosts()
        }
    }

    private func readCleanSystemHosts() -> String {
        if let saved = defaults.string(forKey: backupKey), !saved.isEmpty {
            return saved
        }
        let raw = (try? String(contentsOfFile: "/etc/hosts", encoding: .utf8)) ?? "127.0.0.1\tlocalhost\n255.255.255.255\tbroadcasthost\n::1\tlocalhost\n"
        let cleaned = stripLiteNetBoxBlock(from: raw)
        defaults.set(cleaned, forKey: backupKey)
        return cleaned
    }

    private func stripLiteNetBoxBlock(from raw: String) -> String {
        var lines = raw.components(separatedBy: .newlines)
        if let startIdx = lines.firstIndex(where: { $0.contains(startMarker) }),
           let endIdx = lines.firstIndex(where: { $0.contains(endMarker) }),
           startIdx <= endIdx {
            lines.removeSubrange(startIdx...endIdx)
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .newlines)
    }

    func saveProfiles() {
        if let encoded = try? JSONEncoder().encode(profiles) {
            defaults.set(encoded, forKey: profilesKey)
        }
    }

    func updateSelectedContent(_ newText: String) {
        guard let idx = selectedProfileIndex, !profiles[idx].isSystem else { return }
        if profiles[idx].content != newText {
            profiles[idx].content = newText
            hasPendingChanges = true
            saveProfiles()
        }
    }

    func toggleProfile(_ id: String) {
        guard let idx = profiles.firstIndex(where: { $0.id == id }),
              !profiles[idx].isSystem else { return }
        profiles[idx].isEnabled.toggle()
        hasPendingChanges = true
        saveProfiles()
    }

    func addNewProfile(lang: AppLanguage) {
        let count = profiles.filter { !$0.isSystem }.count + 1
        let newId = UUID().uuidString
        let name = L10n.text("自定义方案 \(count)", "自訂方案 \(count)", "Custom \(count)", lang: lang)
        let profile = HostProfile(id: newId, name: name, content: "", isEnabled: true, isSystem: false)
        profiles.append(profile)
        selectedProfileId = newId
        hasPendingChanges = true
        saveProfiles()
    }

    func deleteSelectedProfile() {
        guard let idx = selectedProfileIndex, !profiles[idx].isSystem else { return }
        profiles.remove(at: idx)
        selectedProfileId = profiles.last?.id ?? "system"
        hasPendingChanges = true
        saveProfiles()
    }

    func appendEntry(ip: String, domain: String, note: String) {
        guard let idx = selectedProfileIndex, !profiles[idx].isSystem else { return }
        let cleanIP = ip.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDomain = domain.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanIP.isEmpty, !cleanDomain.isEmpty else { return }

        let line = cleanNote.isEmpty ? "\(cleanIP) \(cleanDomain)" : "\(cleanIP) \(cleanDomain) # \(cleanNote)"

        var current = profiles[idx].content
        if !current.isEmpty && !current.hasSuffix("\n") {
            current.append("\n")
        }
        current.append(line)
        profiles[idx].content = current
        hasPendingChanges = true
        saveProfiles()
    }

    func buildMergedHostsContent() -> String {
        let sysBase = readCleanSystemHosts()
        let activeBlocks = profiles
            .filter { !$0.isSystem && $0.isEnabled }
            .map { profile -> String in
                let trimmed = profile.content.trimmingCharacters(in: .whitespacesAndNewlines)
                return "# [\(profile.name)]\n\(trimmed)"
            }
            .filter { !$0.isEmpty }

        if activeBlocks.isEmpty {
            return sysBase + "\n"
        }

        return """
        \(sysBase)

        \(startMarker)
        \(activeBlocks.joined(separator: "\n\n"))
        \(endMarker)
        """
    }

    func applyToSystem(lang: AppLanguage) {
        isApplying = true
        statusMessage = nil

        let merged = buildMergedHostsContent()
        let tmpPath = "/tmp/litenetbox_hosts_\(UUID().uuidString).tmp"

        do {
            try merged.write(toFile: tmpPath, atomically: true, encoding: .utf8)
        } catch {
            isApplying = false
            isSuccessMessage = false
            statusMessage = L10n.text("准备临时文件失败：\(error.localizedDescription)", "Failed to prepare file: \(error.localizedDescription)", lang: lang)
            return
        }

        let shellCmd = "cp '\(tmpPath)' /etc/hosts && chmod 644 /etc/hosts && rm -f '\(tmpPath)' && dscacheutil -flushcache && killall -HUP mDNSResponder 2>/dev/null || true"
        let appleScriptSource = "do shell script \"\(shellCmd)\" with administrator privileges"

        DispatchQueue.global(qos: .userInitiated).async {
            var errorDict: NSDictionary?
            let script = NSAppleScript(source: appleScriptSource)
            script?.executeAndReturnError(&errorDict)
            let errMessage = errorDict?[NSAppleScript.errorMessage] as? String

            try? FileManager.default.removeItem(atPath: tmpPath)

            Task { @MainActor [weak self] in
                guard let self = self else { return }
                self.isApplying = false
                if let msg = errMessage {
                    self.isSuccessMessage = false
                    self.statusMessage = L10n.text("未应用：\(msg)", "未套用：\(msg)", "Not applied: \(msg)", lang: lang)
                } else {
                    self.hasPendingChanges = false
                    self.refreshLiveSystemHostProfile()
                    self.isSuccessMessage = true
                    self.statusMessage = L10n.text("已成功应用到系统 Hosts 并刷新 DNS 缓存！", "Applied to /etc/hosts and flushed DNS cache!", lang: lang)
                }
            }
        }
    }

    func restoreSystemDefault(lang: AppLanguage) {
        for i in profiles.indices where !profiles[i].isSystem {
            profiles[i].isEnabled = false
        }
        saveProfiles()
        applyToSystem(lang: lang)
    }
}
