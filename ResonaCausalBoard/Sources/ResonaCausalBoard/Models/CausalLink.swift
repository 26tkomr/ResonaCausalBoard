import Foundation

struct CompanyNode: Identifiable, Hashable {
    let id: String
    let name: String
    let theme: NewsCategory
    let marketAffinity: [MarketKind]
    let score: Double

    init(name: String, theme: NewsCategory, marketAffinity: [MarketKind], score: Double) {
        self.id = "\(theme.rawValue)-\(name)"
        self.name = name
        self.theme = theme
        self.marketAffinity = marketAffinity
        self.score = score
    }
}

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

struct ThemeCategory: Identifiable, Hashable {
    let kind: ThemeKind
    let labelJa: String
    let pressure: Double
    let relatedMarkets: [MarketKind]
    let relatedCompanies: [String]

    var id: String { kind.id }
}

enum GlobalTensionLevel: String, Hashable {
    case calm
    case stable
    case elevated
    case high
    case shockState

    var label: String {
        switch self {
        case .calm: return "Calm"
        case .stable: return "Stable"
        case .elevated: return "Elevated"
        case .high: return "High"
        case .shockState: return "Shock State"
        }
    }
}

struct ShockResult: Hashable {
    let themeKind: ThemeKind?
    let score: Double
    let isDetected: Bool
    let label: String

    var scorePercent: Int {
        Int((min(1.0, max(0.0, score)) * 100.0).rounded())
    }
}

struct GlobalTensionResult: Hashable {
    let score: Double
    let level: GlobalTensionLevel

    var scorePercent: Int {
        Int((min(1.0, max(0.0, score)) * 100.0).rounded())
    }
}

struct DailySignal: Hashable {
    let headline: String
    let drivers: [String]
    let theme: ThemeKind
    let severity: Double
    let relatedMarkets: [MarketKind]
}

struct WorldSnapshot: Hashable {
    let title: String
    let labels: [String]

    init(title: String = "今日の世界", labels: [String]) {
        self.title = title
        self.labels = Array(labels.prefix(6))
    }
}

enum InsightLevel: String, Hashable {
    case free
    case premium
}

enum InsightType: String, Hashable {
    case macro
    case theme
    case risk
}

struct InsightItem: Identifiable, Hashable {
    let id: UUID
    let level: InsightLevel
    let type: InsightType
    let title: String
    let body: String
    let relatedTheme: ThemeKind?
    let relatedCompanies: [String]
    let relatedMarkets: [MarketKind]

    init(
        id: UUID = UUID(),
        level: InsightLevel,
        type: InsightType,
        title: String,
        body: String,
        relatedTheme: ThemeKind? = nil,
        relatedCompanies: [String] = [],
        relatedMarkets: [MarketKind] = []
    ) {
        self.id = id
        self.level = level
        self.type = type
        self.title = title
        self.body = body
        self.relatedTheme = relatedTheme
        self.relatedCompanies = relatedCompanies
        self.relatedMarkets = relatedMarkets
    }
}

enum MacroRegion: String, CaseIterable, Identifiable, Hashable {
    case unitedStates
    case china
    case europe
    case japan
    case middleEast

    var id: String { rawValue }

    var title: String {
        switch self {
        case .unitedStates: return "United States"
        case .china: return "China"
        case .europe: return "Europe"
        case .japan: return "Japan"
        case .middleEast: return "Middle East"
        }
    }

    var localizedTitle: String {
        switch self {
        case .unitedStates: return "アメリカ"
        case .china: return "中国"
        case .europe: return "ヨーロッパ"
        case .japan: return "日本"
        case .middleEast: return "中東"
        }
    }

    var shortTitle: String {
        switch self {
        case .unitedStates: return "US"
        case .china: return "CN"
        case .europe: return "EU"
        case .japan: return "JP"
        case .middleEast: return "ME"
        }
    }
}

struct RegionThemePressure: Identifiable, Hashable {
    let id: String
    let theme: ThemeKind
    let pressure: Double
    let relatedMarkets: [MarketKind]

    init(theme: ThemeKind, pressure: Double, relatedMarkets: [MarketKind]) {
        self.id = theme.rawValue
        self.theme = theme
        self.pressure = pressure
        self.relatedMarkets = relatedMarkets
    }
}

struct RegionMarketExposure: Identifiable, Hashable {
    let id: String
    let market: MarketKind
    let impact: Double
    let direction: String

    init(market: MarketKind, impact: Double, direction: String) {
        self.id = market.rawValue
        self.market = market
        self.impact = impact
        self.direction = direction
    }
}

struct RegionMacroSnapshot: Hashable {
    let region: MacroRegion
    let statusLabel: String
    let summary: String
    let themePressures: [RegionThemePressure]
    let keyCompanies: [String]
    let marketExposure: [RegionMarketExposure]
    let timeline: [TimelineEvent]
    let relatedNews: [NewsItem]
}

struct HighlightedChain: Identifiable, Hashable {
    let id: UUID
    let newsId: UUID
    let themeKind: ThemeKind
    let companyIds: Set<String>
    let marketIds: Set<MarketKind>
    let timelineEventIds: Set<UUID>

    init(
        id: UUID = UUID(),
        newsId: UUID,
        themeKind: ThemeKind,
        companyIds: Set<String>,
        marketIds: Set<MarketKind>,
        timelineEventIds: Set<UUID>
    ) {
        self.id = id
        self.newsId = newsId
        self.themeKind = themeKind
        self.companyIds = companyIds
        self.marketIds = marketIds
        self.timelineEventIds = timelineEventIds
    }
}

struct GlobalDriverSnapshot: Identifiable, Hashable {
    let id: UUID
    let theme: ThemeKind
    let category: NewsCategory
    let score: Double
    let scorePercent: Int
    let topNews: [NewsItem]
    let updatedAt: Date

    init(
        id: UUID = UUID(),
        theme: ThemeKind,
        score: Double,
        topNews: [NewsItem],
        updatedAt: Date
    ) {
        let normalized = min(1.0, max(0.0, score))
        self.id = id
        self.theme = theme
        self.category = theme.newsCategory
        self.score = normalized
        self.scorePercent = Int((normalized * 100.0).rounded())
        self.topNews = Array(topNews.prefix(3))
        self.updatedAt = updatedAt
    }
}

struct CausalLink: Identifiable, Hashable {
    let id: UUID
    let sourceNewsID: UUID
    let sourceCategory: NewsCategory
    let targetMarket: MarketKind
    let impactWeight: Double

    init(
        id: UUID = UUID(),
        sourceNewsID: UUID,
        sourceCategory: NewsCategory,
        targetMarket: MarketKind,
        impactWeight: Double
    ) {
        self.id = id
        self.sourceNewsID = sourceNewsID
        self.sourceCategory = sourceCategory
        self.targetMarket = targetMarket
        self.impactWeight = impactWeight
    }
}

struct CausalChain: Identifiable, Hashable {
    let id: UUID
    let newsA: NewsItem
    let newsB: NewsItem
    let category: NewsCategory
    let companies: [CompanyNode]
    let markets: [MarketKind]
    let timelineEvents: [TimelineEvent]
    let strength: Double

    init(
        id: UUID = UUID(),
        newsA: NewsItem,
        newsB: NewsItem,
        category: NewsCategory,
        companies: [CompanyNode] = [],
        markets: [MarketKind],
        timelineEvents: [TimelineEvent] = [],
        strength: Double
    ) {
        self.id = id
        self.newsA = newsA
        self.newsB = newsB
        self.category = category
        self.companies = companies
        self.markets = Array(markets.prefix(2))
        self.timelineEvents = timelineEvents
        self.strength = strength
    }
}
