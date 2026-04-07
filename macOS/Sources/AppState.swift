import SwiftUI
import UserNotifications

@MainActor
class AppState: ObservableObject {
    @Published var claudeData: ClaudeUsageData?
    @Published var isRefreshing = false
    @Published var claudeError: String?
    @Published var lastRefreshed: Date?

    let settings = SettingsStore.shared
    private let claudeService = ClaudeService()


    // 通知狀態：key = "\(barLabel)_\(resetText)"，value = 已通知的最高閾值
    // 運行期記憶體即可；App 重啟後重置（低頻事件，可接受）
    private var notifiedLevels: [String: Int] = [:]
    private var sessionExpiredNotified = false

    // ── Menu Bar Label ────────────────────────────────────
    var menuBarLabel: String {
        if let first = claudeData?.bars.first {
            return "\(first.entry.percentage)%"
        }
        return ""
    }

    // ── Menu Bar Icon Color ───────────────────────────────
    var menuBarIconColor: Color {
        let maxPct = claudeData?.bars.map(\.entry.percentage).max() ?? -1
        if maxPct < 0  { return Color(red: 0.85, green: 0.47, blue: 0.34) } // Claude orange (no data)
        if maxPct >= 70 { return Color(red: 0.97, green: 0.40, blue: 0.40) } // Red
        if maxPct >= 50 { return Color(red: 0.97, green: 0.65, blue: 0.25) } // Yellow
        return Color(red: 0.25, green: 0.88, blue: 0.50)                      // Green
    }

    init() {
        requestNotificationPermission()
        Task { await refresh() }
        startAutoRefresh()
    }

    // ── 手動 / 自動刷新 ───────────────────────────────────
    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        if let cookie = settings.claudeSessionKey, !cookie.isEmpty {
            await refreshClaude(cookie: cookie)
        }
        lastRefreshed = Date()
        isRefreshing = false
    }

    // ── Popover 開啟：debounce 30 秒────────────────────────
    func refreshIfStale(threshold: TimeInterval = 30) async {
        if let last = lastRefreshed, Date().timeIntervalSince(last) < threshold { return }
        await refresh()
    }

    // ── 每 10 分鐘自動背景刷新 ────────────────────────────
    private func startAutoRefresh() {
        Task { [weak self] in
            while true {
                try? await Task.sleep(nanoseconds: 10 * 60 * 1_000_000_000)
                await self?.refresh()
            }
        }
    }

    private func refreshClaude(cookie: String) async {
        do {
            claudeError = nil
            let data = try await claudeService.fetchUsage(sessionKey: cookie)
            claudeData = data
            sessionExpiredNotified = false   // 成功載入，清除過期旗標
            checkAndNotify(bars: data.bars)
        } catch {
            let msg = error.localizedDescription
            claudeError = msg
            if msg == "SESSION_EXPIRED", settings.notifySessionExpired, !sessionExpiredNotified {
                sessionExpiredNotified = true
                sendNotification(
                    subtitle: "Session 已過期",
                    body: "請更新 Claude.ai Session Cookie",
                    id: "session_expired"
                )
            }
        }
    }

    // ── 閾值通知邏輯 ──────────────────────────────────────
    private func checkAndNotify(bars: [UsageBar]) {
        let thresholds = settings.activeThresholds
        guard !thresholds.isEmpty else { return }

        for bar in bars {
            let key = "\(bar.label)_\(bar.entry.resetText)"
            let pct = bar.entry.percentage
            let alreadyNotified = notifiedLevels[key] ?? 0

            // 找出「已超過」且「尚未通知」的最高閾值
            let candidates = thresholds.filter { $0 <= pct && $0 > alreadyNotified }
            guard let highest = candidates.max() else { continue }

            notifiedLevels[key] = highest
            sendNotification(
                subtitle: bar.label,
                body: "用量已達 \(highest)%（目前 \(pct)%）",
                id: "threshold_\(bar.label)_\(highest)"
            )
        }
    }

    // ── 發送通知 ──────────────────────────────────────────
    private func sendNotification(subtitle: String, body: String, id: String) {
        let content = UNMutableNotificationContent()
        content.title = "TokenLife"
        content.subtitle = subtitle
        content.body = body
        content.sound = .default
        let req = UNNotificationRequest(identifier: id, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req) { _ in }
    }

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
}
