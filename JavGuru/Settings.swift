import Foundation

/// 全局常量：想换站点、换名字，改这里就够了。
enum AppConfig {
    /// 打包进 App 的网站首页地址。想换成别的站点，只改这一行。
    static let homeURLString = "https://jav.guru/"

    static var homeURL: URL {
        return URL(string: homeURLString) ?? URL(string: "about:blank")!
    }

    static var appVersion: String {
        return (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    static var buildNumber: String {
        return (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "1"
    }

    /// 电脑版 Safari UA（“电脑版页面”开关使用）
    static let desktopUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.4 Safari/605.1.15"
}

/// 轻量持久化设置。
final class Settings {

    static let shared = Settings()

    private enum Key {
        static let adBlock = "adBlockEnabled"
        static let popupGuard = "popupGuardEnabled"
        static let desktopUA = "desktopUserAgentEnabled"
        static let restoreLast = "restoreLastPageEnabled"
        static let lock = "appLockEnabled"
        static let lastURL = "lastVisitedURL"
    }

    private let defaults = UserDefaults.standard

    private init() {
        defaults.register(defaults: [
            Key.adBlock: true,
            Key.popupGuard: true,
            Key.desktopUA: false,
            Key.restoreLast: true,
            Key.lock: false
        ])
    }

    /// 广告拦截（原生 WKContentRuleList）
    var adBlockEnabled: Bool {
        get { return defaults.bool(forKey: Key.adBlock) }
        set { defaults.set(newValue, forKey: Key.adBlock) }
    }

    /// 弹窗 / 新窗口 / 强制跳转拦截
    var popupGuardEnabled: Bool {
        get { return defaults.bool(forKey: Key.popupGuard) }
        set { defaults.set(newValue, forKey: Key.popupGuard) }
    }

    /// 是否使用电脑版页面
    var desktopUAEnabled: Bool {
        get { return defaults.bool(forKey: Key.desktopUA) }
        set { defaults.set(newValue, forKey: Key.desktopUA) }
    }

    /// 启动时恢复上次浏览的页面
    var restoreLastPageEnabled: Bool {
        get { return defaults.bool(forKey: Key.restoreLast) }
        set { defaults.set(newValue, forKey: Key.restoreLast) }
    }

    /// 应用锁（面容 / 指纹 / 锁屏密码）
    var lockEnabled: Bool {
        get { return defaults.bool(forKey: Key.lock) }
        set { defaults.set(newValue, forKey: Key.lock) }
    }

    var lastURL: URL? {
        get {
            guard let raw = defaults.string(forKey: Key.lastURL) else { return nil }
            return URL(string: raw)
        }
        set { defaults.set(newValue?.absoluteString, forKey: Key.lastURL) }
    }

    /// 冷启动时应该打开哪个页面
    var startURL: URL {
        if restoreLastPageEnabled, let last = lastURL {
            let scheme = last.scheme?.lowercased() ?? ""
            if scheme == "http" || scheme == "https" {
                return last
            }
        }
        return AppConfig.homeURL
    }

    /// 自定义 User-Agent；返回 nil 表示使用系统默认（手机版）
    var customUserAgent: String? {
        return desktopUAEnabled ? AppConfig.desktopUserAgent : nil
    }
}
