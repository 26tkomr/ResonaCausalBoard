import Foundation

enum TimelineEventType: String, Hashable {
    case news
    case theme
    case company
    case market

    var labelJa: String {
        switch self {
        case .news: return "ニュース"
        case .theme: return "テーマ"
        case .company: return "企業"
        case .market: return "市場"
        }
    }
}

struct TimelineEvent: Identifiable, Hashable {
    let id: UUID
    let timestamp: Date
    let eventType: TimelineEventType
    let title: String
    let subtitle: String
    let relatedTheme: NewsCategory?
    let relatedCompany: String?
    let relatedMarket: MarketKind?

    init(
        id: UUID = UUID(),
        timestamp: Date,
        eventType: TimelineEventType,
        title: String,
        subtitle: String,
        relatedTheme: NewsCategory? = nil,
        relatedCompany: String? = nil,
        relatedMarket: MarketKind? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.eventType = eventType
        self.title = title
        self.subtitle = subtitle
        self.relatedTheme = relatedTheme
        self.relatedCompany = relatedCompany
        self.relatedMarket = relatedMarket
    }
}
