import Foundation
import AppKit

class SettingsStore: ObservableObject {
    static let shared = SettingsStore()

    // ── Session Cookie ────────────────────────────────────
    @Published var claudeSessionKey: String? {
        didSet { UserDefaults.standard.set(claudeSessionKey, forKey: "tw_claude_key") }
    }

    var hasAnyKey: Bool { claudeSessionKey?.isEmpty == false }

    // 固定暗色模式
    func applyAppearance() {
        NSApp.appearance = NSAppearance(named: .darkAqua)
    }

    // ── Notifications ─────────────────────────────────────
    @Published var notifyAt80: Bool {
        didSet { UserDefaults.standard.set(notifyAt80, forKey: "tw_notify_80") }
    }
    @Published var notifyAt90: Bool {
        didSet { UserDefaults.standard.set(notifyAt90, forKey: "tw_notify_90") }
    }
    @Published var notifyAt95: Bool {
        didSet { UserDefaults.standard.set(notifyAt95, forKey: "tw_notify_95") }
    }
    @Published var notifyCustom: Bool {
        didSet { UserDefaults.standard.set(notifyCustom, forKey: "tw_notify_custom") }
    }
    @Published var notifyCustomPct: Int {
        didSet { UserDefaults.standard.set(notifyCustomPct, forKey: "tw_notify_custom_pct") }
    }
    @Published var notifySessionExpired: Bool {
        didSet { UserDefaults.standard.set(notifySessionExpired, forKey: "tw_notify_session") }
    }

    /// 已啟用的閾值列表（升冪排列），供通知邏輯使用
    var activeThresholds: [Int] {
        var t: [Int] = []
        if notifyAt80   { t.append(80) }
        if notifyAt90   { t.append(90) }
        if notifyAt95   { t.append(95) }
        if notifyCustom { t.append(max(1, min(99, notifyCustomPct))) }
        return t.sorted()
    }

    private init() {
        claudeSessionKey = UserDefaults.standard.string(forKey: "tw_claude_key")

        notifyAt80          = UserDefaults.standard.object(forKey: "tw_notify_80")      as? Bool ?? true
        notifyAt90          = UserDefaults.standard.object(forKey: "tw_notify_90")      as? Bool ?? true
        notifyAt95          = UserDefaults.standard.object(forKey: "tw_notify_95")      as? Bool ?? true
        notifyCustom        = UserDefaults.standard.object(forKey: "tw_notify_custom")  as? Bool ?? false
        notifyCustomPct     = UserDefaults.standard.object(forKey: "tw_notify_custom_pct") as? Int ?? 75
        notifySessionExpired = UserDefaults.standard.object(forKey: "tw_notify_session") as? Bool ?? true

        applyAppearance()
    }
}
