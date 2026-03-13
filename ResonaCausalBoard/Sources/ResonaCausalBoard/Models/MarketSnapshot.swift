import Foundation

enum MarketsOverallStatus: String, Hashable {
    case live
    case partial
    case delayed
    case unavailable

    var label: String {
        switch self {
        case .live: return "Live"
        case .partial: return "Partial"
        case .delayed: return "Delayed"
        case .unavailable: return "Unavailable"
        }
    }
}

struct MarketSummarySnapshot: Hashable {
    let usdJpy: Double
    let sp500: Double
    let nikkei225: Double
    let topix: Double
    let wti: Double?
    let updatedAt: Date
    let stale: Bool
    let source: String
}

struct MarketSnapshot: Hashable {
    let market: MarketKind
    let currentValue: Double
    let changePercent: Double
    let updatedAt: Date
    let history: [Double]
    let source: String
    let isStale: Bool
}
