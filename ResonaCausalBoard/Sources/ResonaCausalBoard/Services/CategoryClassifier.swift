import Foundation

enum CategoryClassifier {
    static func classify(text: String) -> NewsCategory {
        let t = text.lowercased()
        for (category, words) in keywordMap {
            if words.contains(where: { t.contains($0) }) {
                return category
            }
        }
        return .consumer
    }

    static func impactTargets(for category: NewsCategory) -> [MarketKind] {
        switch category {
        case .ai: return [.sp500, .nikkei]
        case .semiconductor: return [.nikkei, .sp500]
        case .finance: return [.topix, .usdjpy]
        case .geopolitics: return [.usdjpy, .sp500]
        case .energy: return [.usdjpy, .nikkei]
        case .consumer: return [.topix, .nikkei]
        case .realEstate: return [.topix]
        case .pharma: return [.sp500, .nikkei]
        case .ev: return [.nikkei, .sp500]
        case .spaceDefense: return [.sp500, .usdjpy]
        }
    }

    private static let keywordMap: [(NewsCategory, [String])] = [
        (.spaceDefense, ["防衛", "ミサイル", "自衛隊", "軍", "security", "defense", "attack", "制裁", "戦争", "緊張"]),
        (.ai, ["ai", "人工知能", "生成ai", "openai", "llm", "gpu"]),
        (.semiconductor, ["半導体", "chip", "tsmc", "nvidia", "fab"]),
        (.finance, ["金融", "日銀", "frb", "利上げ", "利下げ", "金利", "インフレ", "円安", "円高", "金融政策"]),
        (.energy, ["原油", "天然ガス", "opec", "エネルギー", "電力", "燃料"]),
        (.ev, ["ev", "電気自動車", "バッテリー", "テスラ"]),
        (.realEstate, ["不動産", "住宅", "地価", "家賃", "マンション"]),
        (.pharma, ["医薬", "薬", "治験", "ワクチン", "ヘルスケア"]),
        (.geopolitics, ["国際", "外交", "首脳", "nato", "台湾", "中東", "ロシア", "中国"]),
        (.consumer, ["消費", "小売", "賃金", "雇用", "景気", "物価", "社会", "スポーツ"])
    ]
}
