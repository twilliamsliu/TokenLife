import SwiftUI

// ── 主視窗（含內嵌設定頁切換）────────────────────────────

struct MenuBarContentView: View {
    @EnvironmentObject var state: AppState
    @State private var showSettings = false

    var body: some View {
        Group {
            // 沒有 session key 時固定停在設定頁
            if showSettings || !state.settings.hasAnyKey {
                InlineSettingsView(dismiss: { showSettings = false })
                    .environmentObject(state)
            } else {
                mainView
            }
        }
        .frame(width: 300)
        .background(TWColor.bg)
    }

    // ── Main ─────────────────────────────────────────────

    private var mainView: some View {
        VStack(spacing: 0) {
            headerBar
            TWDivider()
            scrollContent
            TWDivider()
            footerBar
        }
        .onAppear {
            Task { await state.refreshIfStale(threshold: 30) }
        }
    }

    // ── Header ───────────────────────────────────────────

    private var headerBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "hexagon.fill")
                .foregroundColor(Color(red: 0.85, green: 0.47, blue: 0.34)) // Claude orange
                .font(.system(size: 13))
            Text("TokenLife")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.primary)
            Spacer()
            Button { showSettings = true } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 12))
                    .foregroundColor(TWColor.muted)
            }
            .buttonStyle(.plain)
            .help("設定")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    // ── Content ──────────────────────────────────────────

    private var scrollContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                if !state.settings.hasAnyKey {
                    emptyState
                } else {
                    ClaudeSectionView(
                        data: state.claudeData,
                        error: state.claudeError,
                        onGoSettings: { showSettings = true }
                    )
                }
            }
        }
        .frame(maxHeight: 460)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "hexagon.dashed")
                .font(.system(size: 36))
                .foregroundColor(TWColor.muted)
            Text("尚未設定 Session Cookie")
                .font(.subheadline)
                .foregroundColor(TWColor.muted)
            Button("前往設定") { showSettings = true }
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0.85, green: 0.47, blue: 0.34))
                .controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
    }

    // ── Footer ───────────────────────────────────────────

    private var footerBar: some View {
        HStack {
            if let d = state.lastRefreshed {
                Text(formatRelativeTime(d) + "更新")
                    .font(.system(size: 10))
                    .foregroundColor(TWColor.muted)
            } else {
                Text("—").font(.system(size: 10)).foregroundColor(TWColor.muted)
            }
            Spacer()
            Button {
                Task { await state.refresh() }
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11))
                        .rotationEffect(.degrees(state.isRefreshing ? 360 : 0))
                        .animation(
                            state.isRefreshing
                                ? .linear(duration: 0.8).repeatForever(autoreverses: false)
                                : .default,
                            value: state.isRefreshing
                        )
                    Text("重新整理").font(.system(size: 11))
                }
                .foregroundColor(state.isRefreshing ? TWColor.muted : .primary)
            }
            .buttonStyle(.plain)
            .disabled(state.isRefreshing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

// ── Claude Section ────────────────────────────────────────

struct ClaudeSectionView: View {
    let data: ClaudeUsageData?
    let error: String?
    var onGoSettings: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Claude.ai Usage")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Color(red: 0.85, green: 0.47, blue: 0.34))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 12).padding(.bottom, 8)

            if let err = error {
                if err == "SESSION_EXPIRED" {
                    SessionExpiredRow(onGoSettings: onGoSettings)
                        .padding(.horizontal, 14).padding(.bottom, 12)
                } else {
                    ErrorRow(message: err).padding(.horizontal, 14).padding(.bottom, 12)
                }
            } else if let d = data {
                VStack(spacing: 10) {
                    ForEach(Array(d.bars.enumerated()), id: \.offset) { _, bar in
                        UsageBarRow(label: bar.label, entry: bar.entry)
                    }
                }
                .padding(.horizontal, 14)

                if let updated = d.lastUpdated {
                    Text(updated)
                        .font(.system(size: 10)).foregroundColor(TWColor.muted)
                        .padding(.horizontal, 14).padding(.top, 6)
                }
                Spacer().frame(height: 14)
            } else {
                PlaceholderRow()
            }
        }
    }
}

// ── Sub-components ────────────────────────────────────────

struct UsageBarRow: View {
    let label: String
    let entry: UsageEntry

    private var barColor: Color {
        // < 50% 綠、50–70% 黃、≥ 70% 紅
        if entry.percentage >= 70 { return Color(red: 0.97, green: 0.40, blue: 0.40) }
        if entry.percentage >= 50 { return Color(red: 0.97, green: 0.65, blue: 0.25) }
        return Color(red: 0.25, green: 0.88, blue: 0.50)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label).font(.system(size: 10)).foregroundColor(TWColor.sub)
                Spacer()
                Text(entry.pctText)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(.primary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(TWColor.trackBg)
                        .frame(height: 5)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(barColor)
                        .frame(width: max(0, geo.size.width * CGFloat(entry.percentage) / 100), height: 5)
                }
            }
            .frame(height: 5)
            if !entry.resetText.isEmpty {
                Text(entry.resetText).font(.system(size: 9)).foregroundColor(TWColor.muted)
            }
        }
    }
}

struct SectionLabel: View {
    let text: String; let badge: String?
    var body: some View {
        HStack(spacing: 6) {
            Text(text).font(.system(size: 9, weight: .bold)).foregroundColor(TWColor.accent).tracking(1.5)
            if let b = badge { Text(b).font(.system(size: 9)).foregroundColor(TWColor.muted).tracking(0.5) }
        }
    }
}

struct ErrorRow: View {
    let message: String
    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange).font(.system(size: 11)).padding(.top, 1)
            Text(message).font(.system(size: 11)).foregroundColor(TWColor.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct SessionExpiredRow: View {
    var onGoSettings: (() -> Void)?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "key.slash.fill")
                    .foregroundColor(.red).font(.system(size: 11)).padding(.top, 1)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Session 已過期")
                        .font(.system(size: 11, weight: .semibold)).foregroundColor(.red)
                    Text("請到 claude.ai 重新登入，再複製最新的 sessionKey 貼上。")
                        .font(.system(size: 10)).foregroundColor(TWColor.sub)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button("前往更新 Cookie") { onGoSettings?() }
                .buttonStyle(.borderedProminent)
                .tint(.red.opacity(0.8))
                .controlSize(.mini)
        }
        .padding(10)
        .background(Color.red.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct PlaceholderRow: View {
    var body: some View {
        Text("點「刷新」取得資料").font(.system(size: 11)).foregroundColor(TWColor.muted)
            .padding(.horizontal, 14).padding(.bottom, 12)
    }
}

// ── Design Tokens ─────────────────────────────────────────
// Color.primary 在 SwiftUI 中自動適應亮/暗模式（暗=白，亮=黑）

struct TWDivider: View {
    var body: some View { Rectangle().fill(TWColor.divider).frame(height: 1) }
}

enum TWColor {
    static let accent  = Color(red: 0.78, green: 0.52, blue: 1.00)
    static let sub     = Color.primary.opacity(0.55)
    static let muted   = Color.primary.opacity(0.30)
    static let cardBg  = Color.primary.opacity(0.05)
    static let divider = Color.primary.opacity(0.07)
    static let trackBg = Color.primary.opacity(0.10)

    static let bg = Color(red: 0.09, green: 0.09, blue: 0.16)
}
