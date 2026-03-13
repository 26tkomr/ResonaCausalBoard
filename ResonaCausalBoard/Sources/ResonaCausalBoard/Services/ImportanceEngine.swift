import Foundation

enum ImportanceEngine {
    static let severityWeight = 0.45
    static let attentionWeight = 0.30
    static let freshnessWeight = 0.25

    static func severityScore(for text: String) -> Double {
        let t = text.lowercased()
        let high = ["攻撃", "制裁", "戦争", "緊張", "原油", "利上げ", "インフレ", "円安", "急落", "急騰", "半導体", "ai", "金融政策", "景気後退", "速報", "緊急", "更新中"]
        let hits = high.filter { t.contains($0.lowercased()) }.count
        return min(1.0, 0.12 + Double(hits) * 0.12)
    }

    static func freshnessScore(from publishedAt: Date, now: Date = Date()) -> Double {
        let hours = now.timeIntervalSince(publishedAt) / 3600.0
        switch hours {
        case ..<1: return 1.0
        case ..<3: return 0.75
        case ..<6: return 0.50
        case ..<12: return 0.25
        default: return 0.10
        }
    }

    static func attentionScores(items: [RawNewsCandidate]) -> [String: Double] {
        let grouped = Dictionary(grouping: items, by: \.bucketKey)
        let maxCount = max(1, grouped.values.map(\.count).max() ?? 1)
        var result: [String: Double] = [:]
        for (key, arr) in grouped {
            result[key] = min(1.0, Double(arr.count) / Double(maxCount))
        }
        return result
    }

    static func importance(severity: Double, attention: Double, freshness: Double) -> Double {
        let value = severityWeight * severity + attentionWeight * attention + freshnessWeight * freshness
        return min(1.0, max(0.0, value))
    }
}

struct RawNewsCandidate {
    let title: String
    let summary: String
    let url: URL?
    let publishedAt: Date
    let source: String
    let bucketKey: String
}
