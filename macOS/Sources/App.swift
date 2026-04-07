import SwiftUI

@main
struct TokenLifeApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView()
                .environmentObject(state)
                .preferredColorScheme(.dark)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "hexagon.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(state.menuBarIconColor, state.menuBarIconColor)
                if !state.menuBarLabel.isEmpty {
                    Text(state.menuBarLabel)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        // 使用系統色，自動適應亮/暗模式
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
