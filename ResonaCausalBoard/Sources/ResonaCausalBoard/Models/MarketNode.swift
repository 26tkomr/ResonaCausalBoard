import Foundation

enum PulseLevel: String, Hashable {
    case quiet
    case active
    case elevated
    case surging

    var label: String {
        switch self {
        case .quiet: return "Quiet"
        case .active: return "Active"
        case .elevated: return "Elevated"
        case .surging: return "Surging"
        }
    }
}

struct MarketPulse: Hashable {
    let score: Double
    let level: PulseLevel
    let isStrongest: Bool

    var scorePercent: Int {
        Int((min(1.0, max(0.0, score)) * 100.0).rounded())
    }
}

enum MarketKind: String, CaseIterable, Identifiable, Hashable {
    case nikkei = "Nikkei"
    case topix = "TOPIX"
    case usdjpy = "USDJPY"
    case sp500 = "S&P500"

    var id: String { rawValue }

    var descriptionText: String {
        switch self {
        case .nikkei:
            return """
            日本の代表的な株価指数。
            主に日本の大企業225社の値動きを表します。
            影響を受けやすいニュース：日本企業、国内政策、技術・製造業
            """
        case .topix:
            return """
            東京証券取引所に上場する企業全体の動きを表す指数。
            日本市場全体の流れを広く反映します。
            影響を受けやすいニュース：景気、金融政策、国内産業
            """
        case .usdjpy:
            return """
            米ドルと日本円の為替レート。
            世界の資金の流れやリスク回避の動きを反映します。
            影響を受けやすいニュース：地政学、金融政策、世界経済
            """
        case .sp500:
            return """
            アメリカの代表的な株価指数。
            米国主要企業500社の値動きを通じて、世界市場の空気を映します。
            影響を受けやすいニュース：米国経済、AI・IT、世界市場
            """
        }
    }
}

struct MarketNode: Identifiable, Hashable {
    let id: MarketKind
    var valueText: String
    var changePercent: Double
    var activePressure: Double
    var updatedAt: Date?
    var isStale: Bool
    var source: String
}
