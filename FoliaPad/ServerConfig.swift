import Foundation

/// 记录用户使用的 Folia 服务器地址。首次启动默认指向社区演示站，
/// 可在 App 内（首启弹窗、加载失败页、摇一摇或三指长按）修改。
enum ServerConfig {

    static let defaultsKey = "folia.serverURL"
    static let fallbackURLString = "https://folia-ce.cn"

    static var hasSavedURL: Bool {
        guard let raw = UserDefaults.standard.string(forKey: defaultsKey) else { return false }
        return normalize(raw) != nil
    }

    static var currentURL: URL {
        if let raw = UserDefaults.standard.string(forKey: defaultsKey),
           let url = normalize(raw) {
            return url
        }
        return URL(string: fallbackURLString)!
    }

    @discardableResult
    static func save(_ raw: String) -> URL? {
        guard let url = normalize(raw) else { return nil }
        UserDefaults.standard.set(url.absoluteString, forKey: defaultsKey)
        return url
    }

    static func reset() {
        UserDefaults.standard.removeObject(forKey: defaultsKey)
    }

    /// 允许输入 `example.com` 这样的裸域名，自动补全 https://。
    static func normalize(_ raw: String) -> URL? {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if !text.contains("://") {
            text = "https://" + text
        }
        guard let components = URLComponents(string: text),
              let scheme = components.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              let host = components.host,
              !host.isEmpty else {
            return nil
        }
        return components.url
    }
}
