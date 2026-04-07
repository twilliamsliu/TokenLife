import SwiftUI

private let claudeOrange    = Color(red: 0.85, green: 0.47, blue: 0.34)
private let claudeOrangeDim = Color(red: 0.62, green: 0.30, blue: 0.16)

// ── 內嵌設定頁 ──────────────────────────────────────────────

struct InlineSettingsView: View {
    @EnvironmentObject var state: AppState
    let dismiss: () -> Void

    @State private var claudeKey     = ""
    @State private var claudeTest: TestResult?
    @State private var isTesting     = false
    @State private var customPctText = ""

    @ObservedObject private var settings = SettingsStore.shared

    enum TestResult { case ok(String), fail(String) }

    var body: some View {
        VStack(spacing: 0) {

            // ── Header ──────────────────────────────────
            ZStack {
                Text("設定")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity, alignment: .center)
                HStack {
                    Button { dismiss() } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 11, weight: .semibold))
                            Text("返回").font(.system(size: 12))
                        }
                        .foregroundColor(TWColor.muted)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Button { NSApp.terminate(nil) } label: {
                        Text("結束").font(.system(size: 11)).foregroundColor(TWColor.muted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            TWDivider()

            // ── Cards ────────────────────────────────────
            VStack(alignment: .leading, spacing: 10) {

                // ── 設定 Claude（測試連線在右上角）──────────
                SettingsCard(
                    icon: "c.circle.fill", iconColor: claudeOrange,
                    title: "設定 Claude", subtitle: "Session Cookie",
                    trailing: {
                        Button(isTesting ? "測試中…" : "測試連線") {
                            Task { await runClaudeTest() }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(claudeOrangeDim)
                        .controlSize(.small)
                        .disabled(claudeKey.trimmingCharacters(in: .whitespaces).isEmpty || isTesting)
                    }
                ) {
                    VStack(alignment: .leading, spacing: 8) {
                        SecureField("sessionKey 的值", text: $claudeKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.caption, design: .monospaced))

                        VStack(alignment: .leading, spacing: 1) {
                            Text("1. 開啟 claude.ai → F12 → Application")
                            Text("2. Cookies → claude.ai → sessionKey")
                            Text("3. 複製 Value 欄的值貼到上方")
                        }
                        .font(.system(size: 10))
                        .foregroundColor(TWColor.muted)

                        // 刷新規則
                        VStack(alignment: .leading, spacing: 3) {
                            Text("刷新規則")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(TWColor.accent)
                            Text("• App 啟動時自動刷新")
                            Text("• 每 10 分鐘背景自動刷新")
                            Text("• 點開小窗時刷新（距上次 > 30 秒）")
                        }
                        .font(.system(size: 10))
                        .foregroundColor(TWColor.muted)

                        // 進度條顏色（bar 模擬 + 說明同一行）
                        VStack(alignment: .leading, spacing: 3) {
                            Text("進度條顏色")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(TWColor.accent)
                            ColorLegendRow(pct: 25, color: Color(red: 0.25, green: 0.88, blue: 0.50), label: "< 50%  使用量低")
                            ColorLegendRow(pct: 60, color: Color(red: 0.97, green: 0.65, blue: 0.25), label: "50–70%  建議留意")
                            ColorLegendRow(pct: 80, color: Color(red: 0.97, green: 0.40, blue: 0.40), label: "≥ 70%  接近上限")
                        }

                        if let r = claudeTest { TestBadge(result: r) }
                    }
                }

                // ── 用量通知 ─────────────────────────────
                SettingsCard(icon: "bell.fill", iconColor: .purple,
                             title: "用量通知", subtitle: "首次觸及閾值時通知（不重複，異動即生效）") {
                    VStack(spacing: 5) {
                        NotifToggleRow(label: "80%  · 建議留意",        isOn: $settings.notifyAt80)
                        NotifToggleRow(label: "90%  · 接近上限",        isOn: $settings.notifyAt90)
                        NotifToggleRow(label: "95%  · 非常緊迫",        isOn: $settings.notifyAt95)

                        HStack(spacing: 8) {
                            Text("自訂").font(.system(size: 11)).foregroundColor(.primary)
                            TextField("75", text: $customPctText)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 11, design: .monospaced))
                                .frame(width: 44)
                                .disabled(!settings.notifyCustom)
                                .onChange(of: customPctText) { v in
                                    if let n = Int(v) { settings.notifyCustomPct = max(1, min(99, n)) }
                                }
                            Text("%").font(.system(size: 11)).foregroundColor(TWColor.muted)
                            Spacer()
                            Toggle("", isOn: $settings.notifyCustom)
                                .toggleStyle(.switch).labelsHidden().controlSize(.small)
                        }

                        TWDivider().padding(.vertical, 2)

                        NotifToggleRow(label: "Session Cookie 過期提醒", isOn: $settings.notifySessionExpired)
                    }
                }

                // ── 相容方案 ─────────────────────────────
                SettingsCard(icon: "checkmark.shield.fill", iconColor: .green,
                             title: "相容方案", subtitle: "支援 Claude Pro、Max 5x、Max 20x 等") {
                    Text("用量列數依帳號方案自動顯示，不需手動設定。")
                        .font(.system(size: 10))
                        .foregroundColor(TWColor.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                // ── Credits ──────────────────────────────
                Link("Created by Williams",
                     destination: URL(string: "https://github.com/twilliamsliu")!)
                    .font(.system(size: 10))
                    .foregroundColor(TWColor.accent)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(12)
        }
        .background(TWColor.bg)
        .onAppear {
            claudeKey     = settings.claudeSessionKey ?? ""
            customPctText = "\(settings.notifyCustomPct)"
        }
    }

    // ── 測試連線 → 成功自動儲存；失敗留在頁面 ──────────────

    private func runClaudeTest() async {
        isTesting = true
        claudeTest = nil
        do {
            let d = try await ClaudeService().fetchUsage(sessionKey: claudeKey)
            let summary = d.bars.map { "\($0.label) \($0.entry.percentage)%" }.joined(separator: "　")
            claudeTest = .ok("✓ \(summary)  · 已儲存")
            settings.claudeSessionKey = claudeKey.trimmingCharacters(in: .whitespaces)
            Task { await state.refresh() }
        } catch {
            claudeTest = .fail(error.localizedDescription)
        }
        isTesting = false
    }
}

// ── 進度條顏色說明行 ──────────────────────────────────────

struct ColorLegendRow: View {
    let pct: Int
    let color: Color
    let label: String
    private let barWidth: CGFloat = 58
    private let barHeight: CGFloat = 4

    var body: some View {
        HStack(spacing: 8) {
            // 模擬進度條
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(TWColor.trackBg)
                    .frame(width: barWidth, height: barHeight)
                RoundedRectangle(cornerRadius: 2)
                    .fill(color)
                    .frame(width: barWidth * CGFloat(pct) / 100, height: barHeight)
            }
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(TWColor.muted)
            Spacer()
        }
    }
}

// ── Notification Toggle Row ───────────────────────────────

struct NotifToggleRow: View {
    let label: String
    @Binding var isOn: Bool
    var body: some View {
        HStack {
            Text(label).font(.system(size: 11)).foregroundColor(.primary)
            Spacer()
            Toggle("", isOn: $isOn)
                .toggleStyle(.switch).labelsHidden().controlSize(.small)
        }
    }
}

// ── Settings Card（支援可選的右側按鈕）───────────────────

struct SettingsCard<Trailing: View, Content: View>: View {
    let icon: String; let iconColor: Color
    let title: String; let subtitle: String
    @ViewBuilder var trailing: () -> Trailing
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Icon + Title + 右側按鈕（同一行）
            HStack(alignment: .center, spacing: 6) {
                Image(systemName: icon).foregroundColor(iconColor).font(.system(size: 14))
                Text(title).font(.system(size: 12, weight: .semibold)).foregroundColor(.primary)
                Spacer()
                trailing()
            }
            // Subtitle 獨立一行
            Text(subtitle)
                .font(.system(size: 10))
                .foregroundColor(TWColor.muted)
                .padding(.leading, 20)
                .padding(.top, -4)
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

// 無右側按鈕的便利 init
extension SettingsCard where Trailing == EmptyView {
    init(icon: String, iconColor: Color, title: String, subtitle: String,
         @ViewBuilder content: @escaping () -> Content) {
        self.init(icon: icon, iconColor: iconColor, title: title, subtitle: subtitle,
                  trailing: { EmptyView() }, content: content)
    }
}

// ── Test Badge ────────────────────────────────────────────

struct TestBadge: View {
    let result: InlineSettingsView.TestResult
    var body: some View {
        HStack(spacing: 4) {
            switch result {
            case .ok(let msg):
                Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                Text(msg).foregroundColor(.green)
            case .fail(let msg):
                Image(systemName: "xmark.circle.fill").foregroundColor(.red)
                Text(msg).foregroundColor(.red)
            }
        }
        .font(.system(size: 10))
        .fixedSize(horizontal: false, vertical: true)
    }
}
