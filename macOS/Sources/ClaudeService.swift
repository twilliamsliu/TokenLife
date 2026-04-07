import WebKit
import Foundation

// 使用 WKWebView 載入頁面，等 React 渲染完成後執行 JS 抓取資料

@MainActor
class ClaudeService: NSObject {

    enum Err: LocalizedError {
        case sessionExpired, timeout, parseFailed, navFailed(String)
        var errorDescription: String? {
            switch self {
            case .sessionExpired:      return "SESSION_EXPIRED"   // 由 UI 特別處理
            case .timeout:             return "頁面載入逾時，請稍後再試"
            case .parseFailed:         return "找不到用量資料，請稍後再試"
            case .navFailed(let msg):  return "頁面載入失敗：\(msg)"
            }
        }
    }

    private var webView: WKWebView?
    private var navContinuation: CheckedContinuation<Void, Error>?

    func fetchUsage(sessionKey: String) async throws -> ClaudeUsageData {
        // ── 建立 WKWebView ─────────────────────────────
        let config = WKWebViewConfiguration()
        let wv = WKWebView(
            frame: CGRect(x: 0, y: 0, width: 1280, height: 800),
            configuration: config
        )
        wv.navigationDelegate = self
        self.webView = wv

        // ── 設定 Session Cookie ────────────────────────
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            guard let cookie = HTTPCookie(properties: [
                .domain:  ".claude.ai",
                .path:    "/",
                .name:    "sessionKey",
                .value:   sessionKey,
                .secure:  "TRUE",
                .expires: Date(timeIntervalSinceNow: 86400 * 30)
            ]) else { cont.resume(throwing: Err.parseFailed); return }

            wv.configuration.websiteDataStore.httpCookieStore.setCookie(cookie) {
                cont.resume()
            }
        }

        // ── 載入頁面，等 didFinish ─────────────────────
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            self.navContinuation = cont
            wv.load(URLRequest(url: URL(string: "https://claude.ai/settings/usage")!))
        }

        // ── 等 React 渲染完畢（最多 10 秒，每秒確認一次）
        var found = false
        for _ in 0..<10 {
            try await Task.sleep(nanoseconds: 1_000_000_000)

            // 偵測是否被導向登入頁（Session 過期的典型特徵）
            let currentURL = try? await wv.evaluateJavaScript("window.location.href") as? String
            if let url = currentURL, url.contains("/login") || url.contains("/sign-in") {
                throw Err.sessionExpired
            }

            let check = try? await wv.evaluateJavaScript(
                "document.querySelectorAll('[role=\"progressbar\"][aria-label=\"Usage\"]').length"
            ) as? Int
            if (check ?? 0) > 0 { found = true; break }
        }
        guard found else { throw Err.parseFailed }

        // ── 執行 JS 抓取資料（相容 Pro / Max 20x）────────
        let js = """
        (() => {
            const bars = [...document.querySelectorAll('[role="progressbar"][aria-label="Usage"]')];
            if (!bars.length) return null;

            // 在 bar 的祖先容器中收集所有 <p>，依 class 特徵區分三種角色：
            //   名稱  = text-text-100，無 whitespace-nowrap、無 text-right
            //   時間  = 含 /reset/i 文字
            //   百分比 = 含 text-right（或 min-w-[5.5rem]）
            const findPs = bar => {
                let el = bar.parentElement;
                for (let i = 0; i < 6 && el; i++, el = el.parentElement) {
                    const ps = [...el.querySelectorAll('p')];
                    if (ps.length >= 2) return ps;
                }
                return [];
            };

            const parseBar = bar => {
                const pct   = parseInt(bar.getAttribute('aria-valuenow') || '0');
                const ps    = findPs(bar);

                // 名稱：text-text-100 但沒有 whitespace-nowrap 也沒有 text-right
                const labelEl = ps.find(p => {
                    const c = p.className || '';
                    return c.includes('text-text-100') &&
                           !c.includes('whitespace-nowrap') &&
                           !c.includes('text-right');
                });

                // 百分比文字：text-right 或 min-w-（顯示如 "27% used"）
                const pctEl = ps.find(p => {
                    const c = p.className || '';
                    return (c.includes('text-right') || c.includes('min-w-')) &&
                           /\\d+%/.test(p.innerText);
                });

                // 重置時間：含 reset 字樣
                const resetEl = ps.find(p => /reset/i.test(p.innerText));

                return {
                    label:      labelEl  ? labelEl.innerText.trim()  : '',
                    percentage: pct,
                    pctText:    pctEl    ? pctEl.innerText.trim()    : (pct + '% used'),
                    resetText:  resetEl  ? resetEl.innerText.trim()  : ''
                };
            };

            const lastUpdatedEl = [...document.querySelectorAll('p')]
                .find(p => /last updated/i.test(p.innerText));

            return JSON.stringify({
                bars: bars.map(parseBar),
                lastUpdated: lastUpdatedEl ? lastUpdatedEl.innerText.trim() : null
            });
        })()
        """

        guard let jsonStr = try await wv.evaluateJavaScript(js) as? String,
              let jsonData = jsonStr.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any]
        else { throw Err.parseFailed }

        let rawBars = json["bars"] as? [[String: Any]] ?? []
        let usageBars: [UsageBar] = rawBars.enumerated().map { idx, d in
            let label = (d["label"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            let entry = UsageEntry(
                percentage: d["percentage"] as? Int ?? 0,
                pctText:    (d["pctText"]   as? String ?? "").trimmingCharacters(in: .whitespaces),
                resetText:  (d["resetText"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            )
            return UsageBar(label: label.isEmpty ? "Usage \(idx + 1)" : label, entry: entry)
        }

        webView = nil   // 用完釋放
        return ClaudeUsageData(
            bars:        usageBars,
            lastUpdated: json["lastUpdated"] as? String,
            fetchedAt:   Date()
        )
    }
}

// ── WKNavigationDelegate ──────────────────────────────────

extension ClaudeService: WKNavigationDelegate {
    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        Task { @MainActor in
            self.navContinuation?.resume()
            self.navContinuation = nil
        }
    }

    nonisolated func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        Task { @MainActor in
            self.navContinuation?.resume(throwing: Err.navFailed(error.localizedDescription))
            self.navContinuation = nil
        }
    }

    nonisolated func webView(_ webView: WKWebView, didFailProvisionalNavigation _: WKNavigation!, withError error: Error) {
        Task { @MainActor in
            self.navContinuation?.resume(throwing: Err.navFailed(error.localizedDescription))
            self.navContinuation = nil
        }
    }
}
