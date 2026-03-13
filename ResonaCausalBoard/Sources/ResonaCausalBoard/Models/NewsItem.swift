import Foundation

struct NewsItem: Identifiable, Hashable {
    let id: UUID
    let title: String
    let summary: String
    let source: String
    let url: URL?
    let publishedAt: Date
    let category: NewsCategory
    let severity: Double
    let attention: Double
    let freshness: Double
    let impactTargets: [MarketKind]
}

struct NewsDataState {
    var items: [NewsItem]
    var topicImportance: [NewsCategory: Double]
    var topicLatestTitle: [NewsCategory: String]
    var fetchedAt: Date
    var sourceLabel: String
    var isStale: Bool
}
