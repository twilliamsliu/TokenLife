#!/bin/bash
# ──────────────────────────────────────────────
#  TokenLife — macOS Menu Bar App Builder
#  雙擊此檔案即可編譯並啟動
# ──────────────────────────────────────────────
cd "$(dirname "$0")"
clear

echo ""
echo "  ⬡  TokenLife  macOS Builder"
echo "  ─────────────────────────────"

# 檢查 Xcode Command Line Tools
if ! command -v swiftc &> /dev/null; then
    echo ""
    echo "  ❌ 找不到 swiftc"
    echo ""
    echo "  請先安裝 Xcode（免費）："
    echo "  App Store → 搜尋「Xcode」→ 安裝"
    echo ""
    echo "  安裝後重新雙擊此檔案"
    read -p "  按 Enter 結束..." dummy
    exit 1
fi

SWIFT_VER=$(swiftc --version 2>&1 | head -1)
echo "  Swift: $SWIFT_VER"
echo ""

APP="TokenLife.app"
SDK=$(xcrun --sdk macosx --show-sdk-path 2>/dev/null)
ARCH=$(uname -m)

if [[ "$ARCH" == "arm64" ]]; then
    TARGET="arm64-apple-macos13.0"
else
    TARGET="x86_64-apple-macos13.0"
fi

# 清除舊版本（含舊名稱）
rm -rf "$APP" TokenLife.app
mkdir -p "$APP/Contents/MacOS"

# 收集所有 Swift 檔案
SOURCES=$(find Sources -name "*.swift" | sort | tr '\n' ' ')

echo "  🔨 正在編譯..."
echo ""

if swiftc \
    -sdk "$SDK" \
    -target "$TARGET" \
    -parse-as-library \
    -O \
    -framework AppKit \
    -framework SwiftUI \
    -framework WebKit \
    -framework UserNotifications \
    $SOURCES \
    -o "$APP/Contents/MacOS/TokenLife" 2>&1; then

    cp Info.plist "$APP/Contents/Info.plist"

    echo "  ✅ 編譯成功！"
    echo ""
    echo "  🚀 啟動 TokenLife..."
    echo "  → 右上角選單列會出現 ⬡ 圖示"
    echo ""
    echo "  提示：第一次啟動 macOS 可能會詢問是否允許"
    echo "  請點「允許」或在「系統設定 → 隱私權與安全性」中開啟"
    echo ""

    open "$APP"
else
    echo ""
    echo "  ❌ 編譯失敗，請截圖上方錯誤訊息"
    read -p "  按 Enter 結束..." dummy
    exit 1
fi
