import WebKit

/// 用系统原生的 WKContentRuleList 做广告拦截，不依赖任何第三方库。
/// 规则文件放在 App 包里：ContentBlocker.json
final class AdBlocker {

    static let shared = AdBlocker()

    private static let identifier = "JavGuruAdBlockRules"

    private(set) var ruleList: WKContentRuleList?

    private init() { }

    /// 读取（或首次编译）规则。回调一定在主线程执行。
    func prepare(completion: @escaping (WKContentRuleList?) -> Void) {
        if let cached = ruleList {
            completion(cached)
            return
        }

        guard let store = WKContentRuleListStore.default() else {
            completion(nil)
            return
        }

        store.lookUpContentRuleList(forIdentifier: AdBlocker.identifier) { list, _ in
            if let list = list {
                DispatchQueue.main.async {
                    self.ruleList = list
                    completion(list)
                }
                return
            }
            self.compile(store: store, completion: completion)
        }
    }

    private func compile(store: WKContentRuleListStore, completion: @escaping (WKContentRuleList?) -> Void) {
        guard let url = Bundle.main.url(forResource: "ContentBlocker", withExtension: "json"),
              let json = try? String(contentsOf: url, encoding: .utf8),
              !json.isEmpty else {
            DispatchQueue.main.async { completion(nil) }
            return
        }

        store.compileContentRuleList(forIdentifier: AdBlocker.identifier, encodedContentRuleList: json) { list, error in
            DispatchQueue.main.async {
                if let error = error {
                    NSLog("[AdBlocker] 规则编译失败: %@", error.localizedDescription)
                }
                self.ruleList = list
                completion(list)
            }
        }
    }
}
