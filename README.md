# TokenLife

macOS 選單列 App，一眼掌握 AI 服務用量。目前支援 **Claude.ai** 與 **OpenAI**。

## 功能

- 原生 SwiftUI 選單列小工具
- 顯示 Claude Session Key 用量
- 顯示 OpenAI 月度費用、Token 用量、請求次數
- 依用量等級顯示彩色狀態圖示
- 內建設定頁面管理 API Key

## 安裝與編譯

需求：macOS 13+、已安裝 Xcode（或 Xcode Command Line Tools）

```bash
cd macOS
chmod +x build.command
./build.command
```

編譯完成後 `TokenLife.app` 會出現在 `macOS/TokenLife.app`，並自動啟動。

也可以直接雙擊 `build.command` 來編譯。

## 專案結構

```
TokenLife/
└── macOS/
    ├── Sources/
    │   ├── App.swift              # App 進入點
    │   ├── AppState.swift         # 應用狀態管理
    │   ├── ClaudeService.swift    # Claude 用量取得
    │   ├── OpenAIService.swift    # OpenAI API 用量取得
    │   ├── DataModels.swift       # 資料模型
    │   ├── MenuBarContentView.swift # 選單列 UI
    │   ├── SettingsStore.swift    # 設定儲存
    │   └── SettingsView.swift     # 設定頁面 UI
    ├── Info.plist
    ├── build.command              # 編譯腳本
    └── TokenLife.app              # 編譯產出
```

## 支援的服務

| 服務 | 方式 | 資料 |
|------|------|------|
| Claude.ai | Session Key | 用量百分比 |
| OpenAI | Admin API | 月度費用（USD）、Token 用量、請求次數 |

## 授權

[MIT](LICENSE) - Copyright (c) 2026 Williams Liu and contributors
