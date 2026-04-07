import Foundation

// ── Claude ───────────────────────────────────────────────

struct ClaudeUsageData {
    let bars: [UsageBar]        // 動態陣列，Pro / Max 20x 皆相容
    let lastUpdated: String?
    let fetchedAt: Date
}

struct UsageBar {
    let label: String           // 從頁面 heading 自動抓取
    let entry: UsageEntry
}

struct UsageEntry {
    let percentage: Int
    let pctText: String
    let resetText: String
}

// ── Helpers ──────────────────────────────────────────────

func formatRelativeTime(_ date: Date) -> String {
    let s = Int(-date.timeIntervalSinceNow)
    if s < 5    { return "剛剛" }
    if s < 60   { return "\(s) 秒前" }
    if s < 3600 { return "\(s / 60) 分鐘前" }
    return "\(s / 3600) 小時前"
}
