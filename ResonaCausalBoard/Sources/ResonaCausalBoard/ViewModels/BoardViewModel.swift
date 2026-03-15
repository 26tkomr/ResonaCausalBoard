import Foundation
import SwiftUI

@MainActor
final class BoardViewModel: ObservableObject {
    @Published private(set) var newsCells: [NewsCell] = []
    @Published private(set) var positionedCells: [PositionedNewsCell] = []
    @Published private(set) var links: [CausalLink] = []
    @Published private(set) var markets: [MarketNode] = MarketKind.allCases.map { market in
        MarketNode(
            id: market,
            valueText: "--",
            changePercent: 0.0,
            activePressure: 0.0,
            updatedAt: nil,
            isStale: false,
            source: "Unavailable"
        )
    }
    @Published private(set) var topExplanation: String = "データ取得中..."
    @Published private(set) var marketTrendHistory: [MarketKind: [Double]] = [:]
    @Published private(set) var newsTrendHistory: [NewsCategory: [Double]] = [:]
    @Published private(set) var marketDrivers: [MarketKind: [NewsCategory]] = [:]
    @Published private(set) var highlightedMarket: MarketKind? = nil
    @Published private(set) var pulsePhase: Double = 0.0
    @Published private(set) var newsUpdatedAt: Date? = nil
    @Published private(set) var marketUpdatedAt: Date? = nil
    @Published private(set) var newsSourceLabel: String = "NHK RSS"
    @Published private(set) var marketSourceLabel: String = "Mixed Sources"
    @Published private(set) var marketStatus: MarketsOverallStatus = .unavailable
    @Published private(set) var causalChains: [CausalChain] = []
    @Published private(set) var strongestChain: CausalChain? = nil
    @Published private(set) var strongestNews: NewsItem? = nil
    @Published private(set) var strongestCategory: NewsCategory? = nil
    @Published private(set) var themePressures: [ThemeKind: Double] = [:]
    @Published private(set) var globalDriver: GlobalDriverSnapshot? = nil
    @Published private(set) var shockResult: ShockResult = ShockResult(
        themeKind: nil,
        score: 0.0,
        isDetected: false,
        label: "No major shock"
    )
    @Published private(set) var globalTension: GlobalTensionResult = GlobalTensionResult(
        score: 0.0,
        level: .calm
    )
    @Published private(set) var worldStoryText: String = "世界の因果構造を解析中です。"
    @Published private(set) var dailySignal: DailySignal = DailySignal(
        headline: "Monitoring global signals",
        drivers: ["Collecting latest market and theme data"],
        theme: .energy,
        severity: 0.0,
        relatedMarkets: [.usdjpy, .sp500]
    )
    @Published private(set) var worldSnapshot: WorldSnapshot = WorldSnapshot(
        labels: ["Signal building", "Theme pressure loading", "Market state syncing"]
    )
    @Published private(set) var freeInsights: [InsightItem] = []
    @Published private(set) var premiumInsights: [InsightItem] = []

    var debugFreshCount: Int {
        marketSnapshots.filter { $0.currentValue > 0 && !$0.isStale }.count
    }

    var debugDelayedCount: Int {
        marketSnapshots.filter { $0.currentValue > 0 && $0.isStale }.count
    }

    private let newsService: NewsServiceProtocol
    private let marketService: MarketServiceProtocol
    private let mockNewsService: NewsServiceProtocol = MockNewsService()

    private var newsTask: Task<Void, Never>? = nil
    private var marketTask: Task<Void, Never>? = nil
    private var pulseTask: Task<Void, Never>? = nil
    private var pulseTick: Int = 0
    private var lastLayoutSize: CGSize = .zero
    private var lastLayoutFingerprint: String = ""

    private var newsItems: [NewsItem] = []
    private var latestNewsTitleByCategory: [NewsCategory: String] = [:]
    private var marketSnapshots: [MarketSnapshot] = []
    private var topicIDs: [NewsCategory: UUID] = Dictionary(uniqueKeysWithValues: NewsCategory.allCases.map { ($0, UUID()) })
    private var targetImportanceByCategory: [NewsCategory: Double] = [:]
    private var displayedImportanceByCategory: [NewsCategory: Double] = [:]
    private var rippleBoostByCategory: [NewsCategory: Double] = [:]
    private var themePressureUpdatedAt: [NewsCategory: Date] = [:]
    private var globalDriverUpdatedAt: Date? = nil
    private let globalDriverInterval: TimeInterval = 300
    private var driverScoresByCategory: [NewsCategory: Double] = [:]
    private var isMarketFetchInFlight = false
    private var nextMarketFetchAt: Date? = nil
    private let marketPollingInterval: TimeInterval = 300

    private struct CategorySignalSnapshot {
        let timestamp: Date
        let severityByCategory: [NewsCategory: Double]
        let newsCountByCategory: [NewsCategory: Double]
        let pressureByCategory: [NewsCategory: Double]
        let totalNewsCount: Double
        let marketVolatility: Double
    }
    private var categorySignalHistory: [CategorySignalSnapshot] = []

    init(
        newsService: NewsServiceProtocol = NHKNewsService(),
        marketService: MarketServiceProtocol = MarketServiceFactory.make()
    ) {
        self.newsService = newsService
        self.marketService = marketService
    }

    func bootstrap() {
        teardown()
        Task {
            await refreshNews()
            await refreshMarkets(force: true)
            refreshMacroSignals(force: true)
        }
        newsTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(420)) // 7 min
                if Task.isCancelled { break }
                await self.refreshNews()
            }
        }
        marketTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(self.marketPollingInterval))
                if Task.isCancelled { break }
                await self.refreshMarkets()
            }
        }
        pulseTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { break }
                self.pulsePhase += 0.22
                self.updateDisplayedImportanceTick()
                self.recomputeThemePressures()
                self.pulseTick += 1
                if self.pulseTick % 6 == 0 {
                    self.rebuildLinksFromCurrentData()
                }
                if self.pulseTick % 60 == 0 {
                    self.refreshMacroSignals()
                }
                if self.pulseTick % 300 == 0 {
                    self.refreshGlobalDriver()
                }
                self.updateStrongestExplanation()
            }
        }
    }

    func teardown() {
        newsTask?.cancel()
        marketTask?.cancel()
        pulseTask?.cancel()
        newsTask = nil
        marketTask = nil
        pulseTask = nil
        pulseTick = 0
        isMarketFetchInFlight = false
        nextMarketFetchAt = nil
    }

    func refreshMarketsOnForeground() {
        Task {
            await refreshMarkets(force: true)
        }
    }

    func driverRankingEntries(limit: Int = 3) -> [DriverRankingEntry] {
        let ranked = driverScoresByCategory
            .sorted(by: { $0.value > $1.value })
            .prefix(limit)
            .map { DriverRankingEntry(id: ThemeKind(category: $0.key), theme: ThemeKind(category: $0.key), score: $0.value) }

        if !ranked.isEmpty {
            return ranked
        }

        return themePressures
            .sorted(by: { $0.value > $1.value })
            .prefix(limit)
            .map { DriverRankingEntry(id: $0.key, theme: $0.key, score: $0.value) }
    }

    func updateLayoutIfNeeded(fieldSize: CGSize) {
        guard fieldSize.width > 0, fieldSize.height > 0 else { return }
        let fingerprint = layoutFingerprint(for: newsCells)
        guard fieldSize != lastLayoutSize || positionedCells.isEmpty || fingerprint != lastLayoutFingerprint else { return }
        lastLayoutSize = fieldSize
        lastLayoutFingerprint = fingerprint
        let next = layoutCells(in: fieldSize, cells: newsCells)
        withAnimation(.interactiveSpring(response: 0.72, dampingFraction: 0.86, blendDuration: 0.24)) {
            positionedCells = next
        }
    }

    private func refreshNews() async {
        do {
            let state = try await newsService.fetchNewsState()
            applyNewsState(state)
        } catch {
            if newsItems.isEmpty, let fallback = try? await mockNewsService.fetchNewsState() {
                applyNewsState(fallback)
            }
        }
    }

    private func applyNewsState(_ state: NewsDataState) {
        newsItems = state.items
        latestNewsTitleByCategory = state.topicLatestTitle
        newsUpdatedAt = state.fetchedAt
        newsSourceLabel = state.sourceLabel
        targetImportanceByCategory = Dictionary(
            uniqueKeysWithValues: NewsCategory.allCases.map { category in
                (category, state.topicImportance[category, default: 0.08])
            }
        )
        if displayedImportanceByCategory.isEmpty {
            displayedImportanceByCategory = targetImportanceByCategory
        }
        rebuildNewsCells(using: displayedImportanceByCategory)
        updateNewsTrendHistory(from: state.topicImportance)
        updateDisplayedImportanceTick(force: true)
        rebuildLinksFromCurrentData()
        recomputeThemePressures()
        if lastLayoutSize != .zero {
            updateLayoutIfNeeded(fieldSize: lastLayoutSize)
        }
        if globalDriver == nil {
            refreshGlobalDriver(force: true)
        }
        refreshMacroSignals()
    }

    private func refreshMarkets(force: Bool = false) async {
        if isMarketFetchInFlight {
            print("[MARKETS POLL SKIPPED] reason=in_flight")
            return
        }
        if !force, let nextMarketFetchAt, nextMarketFetchAt > Date() {
            print("[MARKETS POLL SKIPPED] reason=rate_limit_protection")
            print("[MARKETS NEXT FETCH AT] \(nextMarketFetchAt.ISO8601Format())")
            return
        }

        isMarketFetchInFlight = true
        defer { isMarketFetchInFlight = false }
        print("[MARKETS FETCH START]")
        do {
            let snapshots = try await marketService.fetchSnapshots(previous: marketSnapshots)
            print("[MARKETS SNAPSHOT] \(snapshots)")
            if let usdjpy = snapshots.first(where: { $0.market == .usdjpy }) {
                print("[FX UI] value shown = \(usdjpy.currentValue) source=\(usdjpy.source) stale=\(usdjpy.isStale)")
            }
            applyMarketSnapshots(snapshots)
            marketStatus = resolveMarketStatus(from: snapshots)
            print("[MARKETS STATUS DECISION] \(marketStatus.rawValue)")
            nextMarketFetchAt = Date().addingTimeInterval(marketPollingInterval)
            if let nextMarketFetchAt {
                print("[MARKETS NEXT FETCH AT] \(nextMarketFetchAt.ISO8601Format())")
            }
        } catch {
            print("[FX ERROR] \(error.localizedDescription)")
            if marketSnapshots.isEmpty {
                print("[FX FALLBACK] reason=\(error.localizedDescription)")
                print("[FX FALLBACK] no cached value available")
                applyPlaceholderMarkets(source: "Unavailable")
                marketStatus = .unavailable
                print("[MARKETS STATUS DECISION] unavailable")
            } else {
                print("[MARKETS FALLBACK] using cache")
                print("[FX FALLBACK] using cached value")
                if let previous = marketSnapshots.first(where: { $0.market == .usdjpy }) {
                    print("[FX CACHE] cached value = \(previous.currentValue) updatedAt=\(previous.updatedAt)")
                    print("[FX SELECTED] source=cached value=\(previous.currentValue)")
                }
                let staleSnapshots = marketSnapshots.map {
                    MarketSnapshot(
                        market: $0.market,
                        currentValue: $0.currentValue,
                        changePercent: $0.changePercent,
                        updatedAt: $0.updatedAt,
                        history: $0.history,
                        source: $0.source,
                        isStale: true
                    )
                }
                applyMarketSnapshots(staleSnapshots)
                marketStatus = resolveMarketStatus(from: staleSnapshots)
                print("[MARKETS STATUS DECISION] \(marketStatus.rawValue)")
            }
            nextMarketFetchAt = Date().addingTimeInterval(marketPollingInterval)
            if let nextMarketFetchAt {
                print("[MARKETS NEXT FETCH AT] \(nextMarketFetchAt.ISO8601Format())")
            }
        }
    }

    private func applyMarketSnapshots(_ snapshots: [MarketSnapshot]) {
        guard !snapshots.isEmpty else {
            applyPlaceholderMarkets(source: "Unavailable")
            return
        }
        marketSnapshots = snapshots
        marketUpdatedAt = snapshots.map(\.updatedAt).max()
        marketSourceLabel = summarizedMarketSource(from: snapshots)
        print("[MARKETS UPDATED_AT] \(String(describing: marketUpdatedAt))")
        print("[MARKETS SOURCE] \(marketSourceLabel)")

        let pressureByMarket = totalImpactByMarket()
        let maxPressure = max(0.001, pressureByMarket.values.max() ?? 1)

        markets = snapshots.sorted(by: { $0.market.rawValue < $1.market.rawValue }).map { snap in
            let pressure = pressureByMarket[snap.market, default: 0]
            return MarketNode(
                id: snap.market,
                valueText: formatted(value: snap.currentValue, market: snap.market),
                changePercent: snap.changePercent,
                activePressure: min(1.0, pressure / maxPressure),
                updatedAt: snap.updatedAt,
                isStale: snap.isStale,
                source: snap.source
            )
        }.sorted(by: marketSort)

        for market in MarketKind.allCases {
            if let node = markets.first(where: { $0.id == market }) {
                print("[MARKETS CARD] \(market.rawValue) visible=true value=\(node.valueText)")
            } else {
                print("[MARKETS CARD] \(market.rawValue) visible=false value=nil")
            }
        }

        marketTrendHistory = Dictionary(uniqueKeysWithValues: snapshots.map { snap in
            (snap.market, normalize(series: snap.history))
        })
        recomputeThemePressures()
        if globalDriver == nil {
            refreshGlobalDriver(force: true)
        }
        refreshMacroSignals()
    }

    private func applyPlaceholderMarkets(source: String) {
        markets = MarketKind.allCases.map { market in
            MarketNode(
                id: market,
                valueText: "--",
                changePercent: 0.0,
                activePressure: 0.0,
                updatedAt: nil,
                isStale: false,
                source: source
            )
        }.sorted(by: marketSort)
        marketSourceLabel = source
        marketUpdatedAt = nil
        marketStatus = .unavailable
        print("[MARKETS UPDATED_AT] nil")
        print("[MARKETS SOURCE] \(marketSourceLabel)")
        for market in MarketKind.allCases {
            print("[MARKETS CARD] \(market.rawValue) visible=true value=--")
        }
    }

    private func resolveMarketStatus(from snapshots: [MarketSnapshot]) -> MarketsOverallStatus {
        let freshCount = snapshots.filter { $0.currentValue > 0 && !$0.isStale }.count
        let delayedCount = snapshots.filter { $0.currentValue > 0 && $0.isStale }.count
        print("[MARKETS FRESH COUNT] \(freshCount)")
        print("[MARKETS DELAYED COUNT] \(delayedCount)")

        if freshCount >= 2 {
            return .live
        }
        if freshCount >= 1 {
            return .partial
        }
        if delayedCount >= 1 {
            return .delayed
        }
        return .unavailable
    }

    private func summarizedMarketSource(from snapshots: [MarketSnapshot]) -> String {
        let liveSources = snapshots
            .filter { $0.currentValue > 0 && !$0.isStale }
            .map(\.source)
        let delayedSources = snapshots
            .filter { $0.currentValue > 0 && $0.isStale }
            .map(\.source)
        let unique = Array(Set(liveSources + delayedSources)).sorted()
        if unique.isEmpty {
            return "Unavailable"
        }
        if unique.count == 1 {
            return unique[0]
        }
        return "Mixed Sources"
    }

    private func rebuildLinksFromCurrentData() {
        let byCategory = Dictionary(uniqueKeysWithValues: newsCells.map { ($0.category, $0) })
        let builtChains = buildCausalChains(maxNewsA: 2)
        causalChains = builtChains
        strongestChain = builtChains.max(by: { $0.strength < $1.strength })
        links = buildCategoryMarketLinks(from: builtChains, byCategory: byCategory)
        marketDrivers = buildMarketDrivers(links: links)
        highlightedMarket = strongestMarket(from: links)
        if let strongest = strongestChain {
            strongestCategory = strongest.category
            strongestNews = strongest.newsA
            injectRipple(for: strongest.category, strength: strongest.strength)
        } else {
            strongestCategory = nil
            strongestNews = nil
        }
        updateStrongestExplanation()
    }

    private func updateStrongestExplanation() {
        guard let strongest = strongestChain else {
            topExplanation = "ニュースの因果連鎖を待機中"
            return
        }
        let targetMarket = strongest.markets.first ?? .usdjpy
        topExplanation = buildChainExplanation(chain: strongest, market: targetMarket)
    }

    private func totalImpactByMarket() -> [MarketKind: Double] {
        var dict: [MarketKind: Double] = [:]
        for link in links {
            dict[link.targetMarket, default: 0] += link.impactWeight
        }
        return dict
    }

    private func updateNewsTrendHistory(from importance: [NewsCategory: Double]) {
        var next = newsTrendHistory
        for category in NewsCategory.allCases {
            var arr = next[category] ?? []
            arr.append(importance[category, default: 0.05])
            while arr.count > 26 { arr.removeFirst() }
            next[category] = arr
        }
        newsTrendHistory = next
    }

    private func buildMarketDrivers(links: [CausalLink]) -> [MarketKind: [NewsCategory]] {
        let grouped = Dictionary(grouping: links, by: \.targetMarket)
        var result: [MarketKind: [NewsCategory]] = [:]
        for market in MarketKind.allCases {
            result[market] = grouped[market, default: []]
                .sorted(by: { $0.impactWeight > $1.impactWeight })
                .prefix(2)
                .map(\.sourceCategory)
        }
        return result
    }

    private func strongestMarket(from links: [CausalLink]) -> MarketKind? {
        let grouped = Dictionary(grouping: links, by: \.targetMarket)
        return grouped.max(by: { left, right in
            left.value.reduce(0.0) { $0 + $1.impactWeight } < right.value.reduce(0.0) { $0 + $1.impactWeight }
        })?.key
    }

    private func rebuildNewsCells(using importanceByCategory: [NewsCategory: Double]) {
        newsCells = NewsCategory.allCases.map { category in
            let importance = importanceByCategory[category, default: 0.08]
            let id = topicIDs[category] ?? UUID()
            topicIDs[category] = id
            return NewsCell(id: id, title: category.localizedTitle, category: category, importance: importance)
        }
    }

    private func updateDisplayedImportanceTick(force: Bool = false) {
        guard !targetImportanceByCategory.isEmpty else { return }
        var next = displayedImportanceByCategory
        var hasVisibleChange = false

        for category in NewsCategory.allCases {
            let baseTarget = targetImportanceByCategory[category, default: 0.08]
            let rippleBoost = rippleBoostByCategory[category, default: 0.0]
            let target = min(1.0, baseTarget + rippleBoost)
            let currentBase = displayedImportanceByCategory[category] ?? target
            let delta = target - currentBase
            let response = force ? 1.0 : (delta >= 0 ? 0.30 : 0.14)
            let eased = currentBase + delta * response
            let phase = pulsePhase + Double(abs(category.hashValue % 23)) * 0.21
            let breath = sin(phase) * (0.004 + max(0.0, eased - 0.05) * 0.010)
            let displayed = min(1.0, max(0.05, eased + breath))
            next[category] = displayed
            if abs(displayed - currentBase) > 0.0012 { hasVisibleChange = true }
        }

        rippleBoostByCategory = rippleBoostByCategory.mapValues { value in
            let decayed = value * 0.80
            return decayed < 0.003 ? 0.0 : decayed
        }

        displayedImportanceByCategory = next
        guard hasVisibleChange else { return }
        rebuildNewsCells(using: next)
        if lastLayoutSize != .zero {
            updateLayoutIfNeeded(fieldSize: lastLayoutSize)
        }
    }

    private func topNewsItem(for category: NewsCategory) -> NewsItem? {
        newsItems
            .filter { $0.category == category }
            .max { lhs, rhs in
                let left = ImportanceEngine.importance(severity: lhs.severity, attention: lhs.attention, freshness: lhs.freshness)
                let right = ImportanceEngine.importance(severity: rhs.severity, attention: rhs.attention, freshness: rhs.freshness)
                return left < right
            }
    }

    func relatedNews(for selectedTheme: ThemeKind?) -> [NewsItem] {
        if let selectedTheme {
            let category = selectedTheme.newsCategory
            let primary = newsItems
                .filter { $0.category == category }
                .sorted { lhs, rhs in
                    if lhs.publishedAt != rhs.publishedAt {
                        return lhs.publishedAt > rhs.publishedAt
                    }
                    return newsScore(lhs) > newsScore(rhs)
                }
            if primary.count >= 3 {
                return Array(primary.prefix(5))
            }

            let fallbackCategories = fallbackCategories(for: category)
            let supplemented = newsItems
                .filter { item in
                    item.category == category || fallbackCategories.contains(item.category)
                }
                .sorted { lhs, rhs in
                    let leftPriority = lhs.category == category ? 2 : 1
                    let rightPriority = rhs.category == category ? 2 : 1
                    if leftPriority != rightPriority {
                        return leftPriority > rightPriority
                    }
                    let leftScore = newsScore(lhs)
                    let rightScore = newsScore(rhs)
                    if abs(leftScore - rightScore) > 0.0001 {
                        return leftScore > rightScore
                    }
                    return lhs.publishedAt > rhs.publishedAt
                }
                .uniquedByID()
                .prefix(5)
                .map { $0 }
            return supplemented
        }

        if let strongest = strongestChain {
            return causalChains
                .filter { $0.newsA.id == strongest.newsA.id }
                .map(\.newsB)
                .uniquedByID()
                .prefix(5)
                .map { $0 }
        }
        return []
    }

    func bannerNews(for selectedTheme: ThemeKind?) -> NewsItem? {
        if let selectedTheme {
            if let themed = relatedNews(for: selectedTheme).first {
                return themed
            }
            if let directTop = topNewsItem(for: selectedTheme.newsCategory) {
                return directTop
            }
            return strongestNews
        }
        if let driverTheme = globalDriver?.theme {
            return topNewsItem(for: driverTheme.newsCategory) ?? strongestNews
        }
        return strongestNews
    }

    private func fallbackCategories(for category: NewsCategory) -> [NewsCategory] {
        switch category {
        case .ai: return [.semiconductor, .ev]
        case .semiconductor: return [.ai, .ev]
        case .finance: return [.realEstate, .consumer]
        case .geopolitics: return [.energy, .spaceDefense]
        case .energy: return [.geopolitics, .finance]
        case .consumer: return [.finance, .realEstate]
        case .realEstate: return [.finance, .consumer]
        case .pharma: return [.consumer, .ai]
        case .ev: return [.ai, .semiconductor]
        case .spaceDefense: return [.geopolitics, .energy]
        }
    }

    func focusedTheme(for selectedTheme: ThemeKind?) -> ThemeKind? {
        if let selectedTheme { return selectedTheme }
        guard let strongestCategory else { return nil }
        return ThemeKind(category: strongestCategory)
    }

    func companyNodes(for selectedTheme: ThemeKind?) -> [CompanyNode] {
        guard let theme = focusedTheme(for: selectedTheme) else { return [] }
        let category = theme.newsCategory
        let templates = CompanyMapper.companies(for: category)
        guard !templates.isEmpty else { return [] }

        let base = importance(for: category)
        return templates.prefix(5).enumerated().map { idx, template in
            let affinityScore = template.affinities.reduce(0.0) { partial, market in
                partial + SignalBuilder.marketRelevance(category: category, market: market)
            } / Double(max(1, template.affinities.count))
            let rankBoost = max(0.0, 0.18 - Double(idx) * 0.03)
            let score = min(1.0, base * 0.55 + affinityScore * 0.35 + rankBoost)
            return CompanyNode(
                name: template.name,
                theme: category,
                marketAffinity: template.affinities,
                score: score
            )
        }
    }

    func timelineEvents(for selectedTheme: ThemeKind?) -> [TimelineEvent] {
        let resolvedTheme = selectedTheme ?? focusedTheme(for: nil)
        guard let resolvedTheme else { return [] }
        let category = resolvedTheme.newsCategory
        let chain = detailedChain(for: category) ?? strongestChain
        guard let chain else { return [] }

        let companies = companyNodes(for: resolvedTheme)
        let primaryCompany = companies.first?.name ?? CompanyMapper.companies(for: category).first?.name ?? "関連企業"
        let secondaryCompany = companies.dropFirst().first?.name
        let marketA = chain.markets.first ?? .usdjpy
        let marketB = chain.markets.dropFirst().first

        let now = Date()
        let newsTime = min(chain.newsA.publishedAt, now)
        let themeOffset = boundedMinuteOffset(base: chain.newsA.id.hashValue, min: 1, max: 3)
        let companyOffset = boundedMinuteOffset(base: chain.newsB.id.hashValue, min: 3, max: 7)
        let marketOffset = boundedMinuteOffset(
            base: chain.newsA.id.hashValue ^ chain.newsB.id.hashValue,
            min: 5,
            max: 15
        )

        let themeTime = newsTime.addingTimeInterval(TimeInterval(themeOffset * 60))
        let companyTime = newsTime.addingTimeInterval(TimeInterval(companyOffset * 60))
        let marketTimeA = newsTime.addingTimeInterval(TimeInterval(marketOffset * 60))
        let marketTimeB = marketB == nil
            ? nil
            : newsTime.addingTimeInterval(TimeInterval((marketOffset + 2) * 60))

        var events: [TimelineEvent] = []
        events.append(
            TimelineEvent(
                timestamp: newsTime,
                eventType: .news,
                title: chain.newsA.title,
                subtitle: "\(chain.newsA.source) / \(category.localizedTitle)",
                relatedTheme: category
            )
        )
        if themeTime <= now {
            events.append(
                TimelineEvent(
                    timestamp: themeTime,
                    eventType: .theme,
                    title: "\(category.localizedTitle) テーマ圧力が上昇",
                    subtitle: "ニュース波及でテーマ勢力が拡大",
                    relatedTheme: category
                )
            )
        }
        if companyTime <= now {
            events.append(
                TimelineEvent(
                    timestamp: companyTime,
                    eventType: .company,
                    title: "\(primaryCompany)\(secondaryCompany.map { " / \($0)" } ?? "")へ連鎖",
                    subtitle: "企業レイヤーで市場影響が具体化",
                    relatedTheme: category,
                    relatedCompany: primaryCompany
                )
            )
        }
        if marketTimeA <= now {
            events.append(
                TimelineEvent(
                    timestamp: marketTimeA,
                    eventType: .market,
                    title: "\(marketA.rawValue) が反応",
                    subtitle: "\(category.localizedTitle)関連フローが到達",
                    relatedTheme: category,
                    relatedMarket: marketA
                )
            )
        } else {
            events.append(
                TimelineEvent(
                    timestamp: now,
                    eventType: .market,
                    title: "\(marketA.rawValue) 未反応",
                    subtitle: "市場の反応待ち",
                    relatedTheme: category,
                    relatedMarket: marketA
                )
            )
        }

        if let marketB, let marketTimeB {
            if marketTimeB <= now {
                events.append(
                    TimelineEvent(
                        timestamp: marketTimeB,
                        eventType: .market,
                        title: "\(marketB.rawValue) へ波及",
                        subtitle: "二次的な市場反応",
                        relatedTheme: category,
                        relatedMarket: marketB
                    )
                )
            } else {
                events.append(
                    TimelineEvent(
                        timestamp: now,
                        eventType: .market,
                        title: "\(marketB.rawValue) 未反応",
                        subtitle: "二次波及を待機中",
                        relatedTheme: category,
                        relatedMarket: marketB
                    )
                )
            }
        }

        return events.sorted { $0.timestamp < $1.timestamp }
    }

    func macroSnapshot(for region: MacroRegion, selectedTheme: ThemeKind?) -> RegionMacroSnapshot {
        let regionThemes = macroThemes(for: region)
        let selectedInRegion = selectedTheme.flatMap { regionThemes.contains($0) ? $0 : nil }
        let topTheme = selectedInRegion
            ?? regionThemes.max(by: {
                themePressures[$0, default: 0.0] < themePressures[$1, default: 0.0]
            })
            ?? .energy

        let themePressuresForRegion: [RegionThemePressure] = regionThemes
            .map { theme in
                RegionThemePressure(
                    theme: theme,
                    pressure: themePressures[theme, default: importance(for: theme.newsCategory)],
                    relatedMarkets: Array(CategoryClassifier.impactTargets(for: theme.newsCategory).prefix(2))
                )
            }
            .sorted(by: { $0.pressure > $1.pressure })

        let relatedNewsItems = macroNews(for: region, preferredTheme: topTheme)
        let keyCompanies = Array(macroCompanies(for: region, preferredTheme: topTheme).prefix(5))
        let exposure = macroMarketExposure(for: region, themePressures: themePressuresForRegion)
        let timeline = macroTimeline(
            region: region,
            topTheme: topTheme,
            companies: keyCompanies,
            exposure: exposure,
            news: relatedNewsItems
        )
        let summary = macroSummary(
            region: region,
            topTheme: topTheme,
            exposure: exposure,
            hasShock: shockResult.isDetected && (shockResult.themeKind == topTheme)
        )

        return RegionMacroSnapshot(
            region: region,
            statusLabel: macroStatusLabel(themePressuresForRegion),
            summary: summary,
            themePressures: themePressuresForRegion,
            keyCompanies: keyCompanies,
            marketExposure: exposure,
            timeline: timeline,
            relatedNews: Array(relatedNewsItems.prefix(5))
        )
    }

    func highlightedChain(for selectedTheme: ThemeKind?) -> HighlightedChain? {
        let chain: CausalChain?
        if let selectedTheme {
            chain = detailedChain(for: selectedTheme.newsCategory) ?? strongestChain
        } else {
            chain = strongestChain
        }
        guard let chain else { return nil }

        let themeKind = ThemeKind(category: chain.category)
        let companies = companyNodes(for: selectedTheme ?? themeKind).prefix(3)
        let timeline = timelineEvents(for: selectedTheme ?? themeKind)
        let primaryMarket = chain.markets.first.map { Set([$0]) } ?? []

        return HighlightedChain(
            newsId: chain.newsA.id,
            themeKind: themeKind,
            companyIds: Set(companies.map(\.id)),
            marketIds: primaryMarket,
            timelineEventIds: Set(timeline.map(\.id))
        )
    }

    private func macroThemes(for region: MacroRegion) -> [ThemeKind] {
        switch region {
        case .unitedStates:
            return [.ai, .semiconductor, .finance, .consumer, .defense, .energy]
        case .china:
            return [.ev, .realEstate, .consumer, .semiconductor, .energy]
        case .europe:
            return [.energy, .finance, .defense, .consumer, .pharma]
        case .japan:
            return [.semiconductor, .consumer, .finance, .energy, .ev]
        case .middleEast:
            return [.energy, .geopolitics, .defense]
        }
    }

    private func macroCompanies(for region: MacroRegion, preferredTheme: ThemeKind) -> [String] {
        let regionSpecific: [String]
        switch region {
        case .unitedStates:
            regionSpecific = ["NVIDIA", "Microsoft", "JPMorgan", "ExxonMobil", "Apple"]
        case .china:
            regionSpecific = ["BYD", "Alibaba", "Tencent", "SMIC", "CATL"]
        case .europe:
            regionSpecific = ["ASML", "SAP", "Shell", "Siemens", "LVMH"]
        case .japan:
            regionSpecific = ["Toyota", "Sony", "Tokyo Electron", "Mitsubishi UFJ", "Fast Retailing"]
        case .middleEast:
            regionSpecific = ["Saudi Aramco", "QatarEnergy", "ADNOC", "ExxonMobil", "Chevron"]
        }

        let themed = companyNodes(for: preferredTheme).map(\.name)
        return uniqueDrivers(themed + regionSpecific)
    }

    private func macroNews(for region: MacroRegion, preferredTheme: ThemeKind) -> [NewsItem] {
        let keywords = macroKeywords(for: region)
        let regionCategories = Set(macroThemes(for: region).map(\.newsCategory))
        let direct = newsItems
            .filter { item in
                let text = "\(item.title) \(item.summary)".lowercased()
                return keywords.contains(where: { text.contains($0) }) || regionCategories.contains(item.category)
            }
            .sorted(by: { newsScore($0) > newsScore($1) })

        if !direct.isEmpty {
            return Array(direct.prefix(5))
        }

        return newsItems
            .filter { $0.category == preferredTheme.newsCategory }
            .sorted(by: { newsScore($0) > newsScore($1) })
            .prefix(5)
            .map { $0 }
    }

    private func macroKeywords(for region: MacroRegion) -> [String] {
        switch region {
        case .unitedStates:
            return ["us", "米国", "washington", "ny", "new york", "silicon"]
        case .china:
            return ["china", "中国", "beijing", "shanghai", "人民銀"]
        case .europe:
            return ["europe", "eu", "欧州", "germany", "france", "uk"]
        case .japan:
            return ["japan", "日本", "tokyo", "日銀", "円"]
        case .middleEast:
            return ["middle east", "中東", "iran", "israel", "saudi", "opec"]
        }
    }

    private func macroMarketExposure(
        for region: MacroRegion,
        themePressures: [RegionThemePressure]
    ) -> [RegionMarketExposure] {
        var scoreByMarket: [MarketKind: Double] = [:]
        for themePressure in themePressures {
            for market in themePressure.relatedMarkets {
                let rel = SignalBuilder.marketRelevance(category: themePressure.theme.newsCategory, market: market)
                scoreByMarket[market, default: 0.0] += themePressure.pressure * rel
            }
        }

        if scoreByMarket.isEmpty {
            scoreByMarket = [.sp500: 0.3, .nikkei: 0.2, .topix: 0.2, .usdjpy: 0.3]
        }

        let maxScore = max(0.001, scoreByMarket.values.max() ?? 1.0)
        let direction: String
        switch region {
        case .unitedStates: direction = "米国成長とリスクセンチメント経由"
        case .china: direction = "産業・コモディティ連鎖"
        case .europe: direction = "エネルギーと産業の波及"
        case .japan: direction = "輸出・為替感応度の高い波及"
        case .middleEast: direction = "エネルギーと地政学フロー"
        }

        return scoreByMarket
            .map { RegionMarketExposure(market: $0.key, impact: min(1.0, $0.value / maxScore), direction: direction) }
            .sorted(by: { $0.impact > $1.impact })
            .prefix(4)
            .map { $0 }
    }

    private func macroTimeline(
        region: MacroRegion,
        topTheme: ThemeKind,
        companies: [String],
        exposure: [RegionMarketExposure],
        news: [NewsItem]
    ) -> [TimelineEvent] {
        let now = Date()
        let baseNews = news.first ?? strongestNews
        let baseTime = min(baseNews?.publishedAt ?? now, now)
        let tTheme = baseTime.addingTimeInterval(4 * 60)
        let tCompany = baseTime.addingTimeInterval(9 * 60)
        let tMarket = baseTime.addingTimeInterval(14 * 60)

        let primaryMarket = exposure.first?.market ?? .sp500
        let companyLabel = companies.prefix(2).joined(separator: " / ")

        var events: [TimelineEvent] = []
        events.append(
            TimelineEvent(
                timestamp: baseTime,
                eventType: .news,
                title: baseNews?.title ?? "\(region.localizedTitle)マクロ関連ヘッドライン",
                subtitle: "\(region.localizedTitle)起点ニュース",
                relatedTheme: topTheme.newsCategory
            )
        )
        events.append(
            TimelineEvent(
                timestamp: min(tTheme, now),
                eventType: .theme,
                title: "\(topTheme.newsCategory.localizedTitle)テーマ圧力が変化",
                subtitle: "\(region.localizedTitle)テーマ反応",
                relatedTheme: topTheme.newsCategory
            )
        )
        events.append(
            TimelineEvent(
                timestamp: min(tCompany, now),
                eventType: .company,
                title: companyLabel.isEmpty ? "地域企業が反応" : "\(companyLabel) が反応",
                subtitle: "\(region.localizedTitle)企業を経由して波及",
                relatedTheme: topTheme.newsCategory,
                relatedCompany: companies.first
            )
        )
        if tMarket <= now {
            events.append(
                TimelineEvent(
                    timestamp: tMarket,
                    eventType: .market,
                    title: "\(primaryMarket.rawValue) が反応",
                    subtitle: "地域マクロの影響が市場に到達",
                    relatedTheme: topTheme.newsCategory,
                    relatedMarket: primaryMarket
                )
            )
        } else {
            events.append(
                TimelineEvent(
                    timestamp: now,
                    eventType: .market,
                    title: "\(primaryMarket.rawValue) は未反応",
                    subtitle: "市場反応待ち",
                    relatedTheme: topTheme.newsCategory,
                    relatedMarket: primaryMarket
                )
            )
        }

        return events.sorted(by: { $0.timestamp < $1.timestamp })
    }

    private func macroSummary(
        region: MacroRegion,
        topTheme: ThemeKind,
        exposure: [RegionMarketExposure],
        hasShock: Bool
    ) -> String {
        let market = exposure.first?.market.rawValue ?? "global markets"
        let themeName = topTheme.newsCategory.localizedTitle
        if hasShock {
            return "\(region.localizedTitle)はショック感応度が高く、\(themeName)を起点に\(market)へ素早く波及しています。"
        }
        return "\(region.localizedTitle)では\(themeName)主導の圧力が続き、\(market)への波及が強まっています。"
    }

    private func macroStatusLabel(_ themePressures: [RegionThemePressure]) -> String {
        let avg = themePressures.isEmpty ? 0.0 : themePressures.reduce(0.0, { $0 + $1.pressure }) / Double(themePressures.count)
        switch avg {
        case ..<0.30: return "落ち着き"
        case ..<0.50: return "安定"
        case ..<0.70: return "警戒"
        default: return "高警戒"
        }
    }

    func displayChain(for selectedTheme: ThemeKind?) -> CausalChain? {
        if let selectedTheme {
            return detailedChain(for: selectedTheme.newsCategory) ?? strongestChain
        }
        return strongestChain
    }

    private func refreshMacroSignals(force: Bool = false) {
        let now = Date()
        let snapshot = currentSignalSnapshot(at: now)
        appendSignalSnapshot(snapshot)
        refreshGlobalDriver(force: force)
        updateShockDetector()
        updateGlobalTension(now: now)
        updateWorldStory()
        updateDailySignal()
        updateWorldSnapshot()
        updateInsights()
    }

    private func refreshGlobalDriver(force: Bool = false) {
        let now = Date()
        if !force, let globalDriverUpdatedAt, now.timeIntervalSince(globalDriverUpdatedAt) < globalDriverInterval {
            return
        }

        let categories = NewsCategory.allCases
        let severityByCategory: [NewsCategory: Double] = Dictionary(uniqueKeysWithValues: categories.map { category in
            let items = newsItems.filter { $0.category == category }
            guard !items.isEmpty else { return (category, 0.0) }
            let avg = items.reduce(0.0) { $0 + $1.severity } / Double(items.count)
            return (category, avg)
        })
        let newsCountByCategory: [NewsCategory: Double] = Dictionary(uniqueKeysWithValues: categories.map { category in
            (category, Double(newsItems.filter { $0.category == category }.count))
        })
        let marketImpactByCategory: [NewsCategory: Double] = Dictionary(uniqueKeysWithValues: categories.map { category in
            let impact = links.filter { $0.sourceCategory == category }.reduce(0.0) { $0 + $1.impactWeight }
            return (category, impact)
        })

        let normalizedSeverity = normalize(dict: severityByCategory)
        let normalizedNewsCount = normalize(dict: newsCountByCategory)
        let normalizedMarketImpact = normalize(dict: marketImpactByCategory)

        let ranked = categories.map { category -> (NewsCategory, Double) in
            let severity = normalizedSeverity[category, default: 0.0]
            let newsCount = normalizedNewsCount[category, default: 0.0]
            let marketImpact = normalizedMarketImpact[category, default: 0.0]
            let score = (severity * 0.5) + (newsCount * 0.3) + (marketImpact * 0.2)
            return (category, score)
        }.sorted { $0.1 > $1.1 }

        driverScoresByCategory = Dictionary(uniqueKeysWithValues: ranked)

        guard let top = ranked.first else {
            globalDriver = nil
            globalDriverUpdatedAt = now
            return
        }

        let topNews = newsItems
            .filter { $0.category == top.0 }
            .sorted { lhs, rhs in
                let left = newsScore(lhs)
                let right = newsScore(rhs)
                if abs(left - right) > 0.0001 {
                    return left > right
                }
                return lhs.publishedAt > rhs.publishedAt
            }
            .prefix(3)
            .map { $0 }

        globalDriver = GlobalDriverSnapshot(
            theme: ThemeKind(category: top.0),
            score: top.1,
            topNews: topNews,
            updatedAt: now
        )
        globalDriverUpdatedAt = now
    }

    private func currentSignalSnapshot(at timestamp: Date) -> CategorySignalSnapshot {
        let categories = NewsCategory.allCases
        let severityByCategory: [NewsCategory: Double] = Dictionary(uniqueKeysWithValues: categories.map { category in
            let items = newsItems.filter { $0.category == category }
            guard !items.isEmpty else { return (category, 0.0) }
            let avg = items.reduce(0.0) { $0 + $1.severity } / Double(items.count)
            return (category, avg)
        })
        let newsCountByCategory: [NewsCategory: Double] = Dictionary(uniqueKeysWithValues: categories.map { category in
            (category, Double(newsItems.filter { $0.category == category }.count))
        })
        let pressureByCategory: [NewsCategory: Double] = Dictionary(uniqueKeysWithValues: categories.map { category in
            let pressure = displayedImportanceByCategory[category, default: targetImportanceByCategory[category, default: 0.08]]
            return (category, pressure)
        })

        return CategorySignalSnapshot(
            timestamp: timestamp,
            severityByCategory: severityByCategory,
            newsCountByCategory: newsCountByCategory,
            pressureByCategory: pressureByCategory,
            totalNewsCount: newsCountByCategory.values.reduce(0.0, +),
            marketVolatility: currentMarketVolatility()
        )
    }

    private func appendSignalSnapshot(_ snapshot: CategorySignalSnapshot) {
        if let last = categorySignalHistory.last,
           snapshot.timestamp.timeIntervalSince(last.timestamp) < 55 {
            categorySignalHistory[categorySignalHistory.count - 1] = snapshot
        } else {
            categorySignalHistory.append(snapshot)
        }
        let keepFrom = snapshot.timestamp.addingTimeInterval(-60 * 60)
        categorySignalHistory.removeAll(where: { $0.timestamp < keepFrom })
    }

    private func snapshot(olderThan minutes: Int, now: Date) -> CategorySignalSnapshot? {
        let target = now.addingTimeInterval(TimeInterval(-minutes * 60))
        return categorySignalHistory.last(where: { $0.timestamp <= target })
    }

    private func delta(
        current: [NewsCategory: Double],
        baseline: [NewsCategory: Double],
        category: NewsCategory
    ) -> Double {
        max(0.0, current[category, default: 0.0] - baseline[category, default: 0.0])
    }

    private func weightedDelta(
        category: NewsCategory,
        keyPath: KeyPath<CategorySignalSnapshot, [NewsCategory: Double]>,
        nowSnapshot: CategorySignalSnapshot
    ) -> Double {
        let d5 = snapshot(olderThan: 5, now: nowSnapshot.timestamp).map {
            delta(current: nowSnapshot[keyPath: keyPath], baseline: $0[keyPath: keyPath], category: category)
        } ?? 0.0
        let d15 = snapshot(olderThan: 15, now: nowSnapshot.timestamp).map {
            delta(current: nowSnapshot[keyPath: keyPath], baseline: $0[keyPath: keyPath], category: category)
        } ?? d5
        let d30 = snapshot(olderThan: 30, now: nowSnapshot.timestamp).map {
            delta(current: nowSnapshot[keyPath: keyPath], baseline: $0[keyPath: keyPath], category: category)
        } ?? d15
        return min(1.0, (d5 * 0.5) + (d15 * 0.3) + (d30 * 0.2))
    }

    private func updateShockDetector() {
        guard let latest = categorySignalHistory.last else {
            shockResult = ShockResult(themeKind: nil, score: 0.0, isDetected: false, label: "No major shock")
            return
        }
        let categories = NewsCategory.allCases
        let marketVolatility = latest.marketVolatility
        let driverConcentration = currentDriverConcentration()

        let ranked: [(NewsCategory, Double)] = categories.map { category in
            let deltaSeverity = weightedDelta(category: category, keyPath: \.severityByCategory, nowSnapshot: latest)
            let deltaNewsVolume = weightedDelta(category: category, keyPath: \.newsCountByCategory, nowSnapshot: latest)
            let deltaPressure = weightedDelta(category: category, keyPath: \.pressureByCategory, nowSnapshot: latest)
            let baseShock = (deltaSeverity * 0.4) + (deltaNewsVolume * 0.25) + (deltaPressure * 0.20) + (marketVolatility * 0.15)
            let score = min(1.0, (baseShock * 0.90) + (driverConcentration * 0.10))
            return (category, score)
        }.sorted { $0.1 > $1.1 }

        guard let top = ranked.first else {
            shockResult = ShockResult(themeKind: nil, score: 0.0, isDetected: false, label: "No major shock")
            return
        }

        let threshold = 0.62
        if top.1 >= threshold {
            let theme = ThemeKind(category: top.0)
            shockResult = ShockResult(
                themeKind: theme,
                score: top.1,
                isDetected: true,
                label: "\(top.0.localizedTitle)ショック"
            )
        } else {
            shockResult = ShockResult(
                themeKind: nil,
                score: top.1,
                isDetected: false,
                label: "No major shock"
            )
        }
    }

    private func updateGlobalTension(now: Date) {
        let avgShock: Double
        if let latest = categorySignalHistory.last {
            let categories = NewsCategory.allCases
            let marketVolatility = latest.marketVolatility
            let driverConcentration = currentDriverConcentration()
            let scores = categories.map { category -> Double in
                let deltaSeverity = weightedDelta(category: category, keyPath: \.severityByCategory, nowSnapshot: latest)
                let deltaNewsVolume = weightedDelta(category: category, keyPath: \.newsCountByCategory, nowSnapshot: latest)
                let deltaPressure = weightedDelta(category: category, keyPath: \.pressureByCategory, nowSnapshot: latest)
                let baseShock = (deltaSeverity * 0.4) + (deltaNewsVolume * 0.25) + (deltaPressure * 0.20) + (marketVolatility * 0.15)
                return min(1.0, (baseShock * 0.90) + (driverConcentration * 0.10))
            }
            avgShock = scores.isEmpty ? 0.0 : (scores.reduce(0.0, +) / Double(scores.count))
        } else {
            avgShock = 0.0
        }

        let driverConcentration = currentDriverConcentration()
        let marketVolatility = currentMarketVolatility()
        let newsAcceleration = currentNewsAcceleration(now: now)
        let score = min(
            1.0,
            max(
                0.0,
                (avgShock * 0.35) +
                (driverConcentration * 0.25) +
                (marketVolatility * 0.20) +
                (newsAcceleration * 0.20)
            )
        )

        let level: GlobalTensionLevel
        switch score {
        case ..<0.25: level = .calm
        case ..<0.50: level = .stable
        case ..<0.70: level = .elevated
        case ..<0.85: level = .high
        default: level = .shockState
        }
        globalTension = GlobalTensionResult(score: score, level: level)
    }

    private func currentNewsAcceleration(now: Date) -> Double {
        guard let latest = categorySignalHistory.last else { return 0.0 }
        let baseline = snapshot(olderThan: 15, now: now) ?? snapshot(olderThan: 30, now: now)
        guard let baseline else { return min(1.0, latest.totalNewsCount / 20.0) }
        let delta = max(0.0, latest.totalNewsCount - baseline.totalNewsCount)
        return min(1.0, delta / max(6.0, baseline.totalNewsCount * 0.35))
    }

    private func currentDriverConcentration() -> Double {
        let sum = driverScoresByCategory.values.reduce(0.0, +)
        guard sum > 0.0001, let top = driverScoresByCategory.values.max() else { return 0.0 }
        return min(1.0, max(0.0, top / sum))
    }

    private func currentMarketVolatility() -> Double {
        guard !marketSnapshots.isEmpty else { return 0.0 }
        let avgChange = marketSnapshots.reduce(0.0) { $0 + abs($1.changePercent) } / Double(marketSnapshots.count)
        let historySwing = marketSnapshots.map { snap -> Double in
            guard snap.history.count >= 2 else { return 0.0 }
            let tail = snap.history.suffix(5)
            guard let minV = tail.min(), let maxV = tail.max(), minV != 0 else { return 0.0 }
            return abs(maxV - minV) / abs(minV)
        }.reduce(0.0, +) / Double(marketSnapshots.count)
        return min(1.0, (avgChange / 2.5) * 0.7 + (historySwing / 0.04) * 0.3)
    }

    private func updateWorldStory() {
        let driverTheme = globalDriver?.theme ?? focusedTheme(for: nil)
        let theme = driverTheme?.newsCategory.localizedTitle ?? "主要テーマ"
        let market = strongestChain?.markets.first?.rawValue ?? "市場"
        let companies = companyNodes(for: driverTheme).prefix(2).map(\.name)
        let companyText = companies.isEmpty ? "関連企業" : companies.joined(separator: " / ")

        if shockResult.isDetected, let shockTheme = shockResult.themeKind?.newsCategory.localizedTitle {
            worldStoryText = "\(shockTheme)を起点に\(theme)が拡大し、\(companyText)を通じて\(market)へ波及しています。"
            return
        }

        if let chain = strongestChain {
            let newsHint = String(chain.newsA.title.prefix(16))
            worldStoryText = "\(newsHint)を背景に\(theme)が強まり、\(companyText)経由で\(market)が反応しています。"
            return
        }

        worldStoryText = "\(theme)テーマが主導し、企業と市場へ因果が伝播しています。"
    }

    private func updateDailySignal() {
        let baseTheme = shockResult.themeKind ?? globalDriver?.theme ?? focusedTheme(for: nil) ?? .energy
        let baseCategory = baseTheme.newsCategory
        let pressure = importance(for: baseCategory)
        let markets = Array(CategoryClassifier.impactTargets(for: baseCategory).prefix(2))
        let primaryMarket = highlightedMarket?.rawValue ?? markets.first?.rawValue ?? strongestChain?.markets.first?.rawValue ?? "Market"

        let headline: String
        if shockResult.isDetected, shockResult.themeKind != nil {
            headline = "\(themeHeadline(for: baseCategory)) shock detected"
        } else if pressure >= 0.66 {
            headline = "\(themeHeadline(for: baseCategory)) pressure rising"
        } else if pressure >= 0.42 {
            headline = "\(themeHeadline(for: baseCategory)) momentum continues"
        } else {
            headline = "\(themeHeadline(for: baseCategory)) cooling"
        }

        var drivers: [String] = []
        if shockResult.isDetected {
            drivers.append("Shock score \(shockResult.scorePercent)")
        }
        drivers.append(contentsOf: baseDrivers(for: baseCategory))
        drivers.append("\(primaryMarket) reaction")
        if let company = companyNodes(for: baseTheme).first?.name {
            drivers.append("\(company) flow")
        }

        let compactDrivers = uniqueDrivers(drivers).prefix(3).map { $0 }
        dailySignal = DailySignal(
            headline: headline,
            drivers: compactDrivers,
            theme: baseTheme,
            severity: max(shockResult.score, pressure),
            relatedMarkets: markets
        )
    }

    private func updateInsights() {
        let baseTheme = globalDriver?.theme ?? focusedTheme(for: nil) ?? .energy
        let strongestTheme = focusedTheme(for: nil) ?? baseTheme
        let strongestMarket = highlightedMarket ?? strongestChain?.markets.first ?? .sp500
        let strongestCompanies = companyNodes(for: strongestTheme).prefix(3).map(\.name)
        let baseNewsHint = strongestNews.map { String($0.title.prefix(18)) } ?? "最新ニュース"

        var free: [InsightItem] = []
        if shockResult.isDetected, let shockTheme = shockResult.themeKind {
            free.append(
                InsightItem(
                    level: .free,
                    type: .risk,
                    title: "ショック検知",
                    body: "\(shockTheme.newsCategory.localizedTitle)の変化が強まり、市場の警戒度が上昇しています。",
                    relatedTheme: shockTheme,
                    relatedMarkets: Array(CategoryClassifier.impactTargets(for: shockTheme.newsCategory).prefix(2))
                )
            )
        }

        let topThemes = themePressures
            .sorted(by: { $0.value > $1.value })
            .prefix(3)
            .map(\.key)

        for theme in topThemes where free.count < 3 {
            let market = CategoryClassifier.impactTargets(for: theme.newsCategory).first ?? strongestMarket
            free.append(
                InsightItem(
                    level: .free,
                    type: .theme,
                    title: "\(theme.newsCategory.localizedTitle)テーマ",
                    body: "\(theme.newsCategory.localizedTitle)が強く、\(market.rawValue)に影響が出ています。",
                    relatedTheme: theme,
                    relatedMarkets: [market]
                )
            )
        }
        freeInsights = Array(free.prefix(3))

        let macroBody: String = {
            let theme = strongestTheme.newsCategory.localizedTitle
            let market = strongestMarket.rawValue
            if shockResult.isDetected {
                return "\(theme)主導の圧力が続く中、金利やリスク許容度の変化次第で\(market)の方向感が変わる局面です。"
            }
            return "\(theme)の優位は継続していますが、マクロ条件が変わると\(market)への波及速度が鈍る可能性があります。"
        }()

        let themeBody: String = {
            let theme = strongestTheme.newsCategory.localizedTitle
            let companyText = strongestCompanies.isEmpty ? "主要企業" : strongestCompanies.joined(separator: " / ")
            let markets = CategoryClassifier.impactTargets(for: strongestTheme.newsCategory).prefix(2).map(\.rawValue).joined(separator: ", ")
            return "\(theme)の強さは\(companyText)に支えられており、\(markets)への連鎖が目立っています。"
        }()

        let riskBody: String = {
            let riskTheme = (shockResult.themeKind ?? strongestTheme).newsCategory.localizedTitle
            let market = strongestMarket.rawValue
            return "\(riskTheme)がさらに加速した場合、\(baseNewsHint)を起点に市場ボラティリティが高まり、\(market)の振れ幅拡大に注意が必要です。"
        }()

        premiumInsights = [
            InsightItem(
                level: .premium,
                type: .macro,
                title: "MACRO INSIGHT",
                body: macroBody,
                relatedTheme: strongestTheme,
                relatedCompanies: Array(strongestCompanies),
                relatedMarkets: [strongestMarket]
            ),
            InsightItem(
                level: .premium,
                type: .theme,
                title: "THEME INSIGHT",
                body: themeBody,
                relatedTheme: strongestTheme,
                relatedCompanies: Array(strongestCompanies),
                relatedMarkets: Array(CategoryClassifier.impactTargets(for: strongestTheme.newsCategory).prefix(2))
            ),
            InsightItem(
                level: .premium,
                type: .risk,
                title: "RISK INSIGHT",
                body: riskBody,
                relatedTheme: shockResult.themeKind ?? strongestTheme,
                relatedMarkets: [strongestMarket]
            )
        ]
    }

    private func updateWorldSnapshot() {
        var labels: [String] = []

        if shockResult.isDetected, let shockTheme = shockResult.themeKind?.newsCategory {
            labels.append("\(themeHeadline(for: shockTheme)) Shock")
        }

        let topThemes = themePressures
            .sorted(by: { $0.value > $1.value })
            .map(\.key)

        for theme in topThemes.prefix(3) {
            let category = theme.newsCategory
            let pressure = themePressures[theme, default: importance(for: category)]
            labels.append(snapshotLabel(for: category, pressure: pressure))
        }

        if let strongestMarket = highlightedMarket ?? strongestChain?.markets.first {
            switch strongestMarket {
            case .usdjpy:
                labels.append("Dollar Strength")
            case .sp500:
                labels.append("US Equity Risk")
            case .nikkei:
                labels.append("Japan Equity Move")
            case .topix:
                labels.append("Domestic Breadth Shift")
            }
        }

        if currentDriverConcentration() >= 0.46 {
            labels.append("Driver Concentration")
        }

        if globalTension.score >= 0.72 {
            labels.append("High Global Tension")
        } else if globalTension.score >= 0.48 {
            labels.append("Elevated Tension")
        }

        worldSnapshot = WorldSnapshot(labels: uniqueDrivers(labels))
    }

    private func themeHeadline(for category: NewsCategory) -> String {
        switch category {
        case .ai: return "AI"
        case .semiconductor: return "Semiconductor"
        case .finance: return "Finance"
        case .geopolitics: return "Geopolitical risk"
        case .energy: return "Energy"
        case .consumer: return "Consumer demand"
        case .realEstate: return "Real estate"
        case .pharma: return "Pharma"
        case .ev: return "EV"
        case .spaceDefense: return "Defense"
        }
    }

    private func snapshotLabel(for category: NewsCategory, pressure: Double) -> String {
        let headline = themeHeadline(for: category)
        switch category {
        case .energy:
            return pressure >= 0.66 ? "Energy Shock" : "Energy Pressure"
        case .geopolitics:
            return pressure >= 0.60 ? "Geopolitical Stress" : "Geopolitical Risk"
        case .ai:
            return pressure >= 0.58 ? "AI Momentum" : "AI Build-Up"
        case .semiconductor:
            return pressure >= 0.58 ? "Chip Demand" : "Semiconductor Focus"
        case .finance:
            return pressure >= 0.58 ? "Liquidity Tightening" : "Finance Watch"
        case .consumer:
            return pressure >= 0.50 ? "Consumer Shift" : "Demand Watch"
        case .realEstate:
            return pressure >= 0.50 ? "China Slowdown" : "Property Pressure"
        case .pharma:
            return pressure >= 0.50 ? "Pharma Rotation" : "Healthcare Watch"
        case .ev:
            return pressure >= 0.52 ? "EV Competition" : "EV Focus"
        case .spaceDefense:
            return pressure >= 0.52 ? "Defense Build-Up" : "\(headline) Watch"
        }
    }

    private func baseDrivers(for category: NewsCategory) -> [String] {
        switch category {
        case .ai:
            return ["US tech investment", "Semiconductor demand"]
        case .semiconductor:
            return ["Chip supply chain", "AI hardware demand"]
        case .finance:
            return ["Rate outlook", "Policy expectations"]
        case .geopolitics:
            return ["Regional tension", "Risk-off positioning"]
        case .energy:
            return ["Oil supply concern", "Middle East tension"]
        case .consumer:
            return ["Retail spending trend", "Household demand"]
        case .realEstate:
            return ["Property financing", "Domestic demand trend"]
        case .pharma:
            return ["Drug pipeline updates", "Healthcare demand"]
        case .ev:
            return ["Battery chain", "Auto demand"]
        case .spaceDefense:
            return ["Defense flow", "Security budget signals"]
        }
    }

    private func uniqueDrivers(_ values: [String]) -> [String] {
        var seen: Set<String> = []
        var result: [String] = []
        for value in values where !value.isEmpty {
            if seen.insert(value).inserted {
                result.append(value)
            }
        }
        return result
    }

    private func buildCausalChains(maxNewsA: Int) -> [CausalChain] {
        guard !newsItems.isEmpty else { return [] }
        let aSeeds = newsItems
            .sorted(by: { newsScore($0) > newsScore($1) })
            .prefix(maxNewsA)
            .map { $0 }

        var chains: [CausalChain] = []
        for newsA in aSeeds {
            let bCandidates = newsItems
                .filter { $0.id != newsA.id }
                .sorted { relatedness(from: newsA, to: $0) > relatedness(from: newsA, to: $1) }
                .prefix(2)

            for newsB in bCandidates {
                let category = newsB.category
                let markets = Array(CategoryClassifier.impactTargets(for: category).prefix(2))
                guard !markets.isEmpty else { continue }
                let relevance = markets.map { SignalBuilder.marketRelevance(category: category, market: $0) }.reduce(0.0, +) / Double(markets.count)
                let strength = min(
                    1.0,
                    newsScore(newsA) * 0.44 +
                    newsScore(newsB) * 0.31 +
                    relatedness(from: newsA, to: newsB) * 0.15 +
                    relevance * 0.10
                )
                chains.append(
                    CausalChain(
                        newsA: newsA,
                        newsB: newsB,
                        category: category,
                        markets: markets,
                        strength: strength
                    )
                )
            }
        }

        return chains
            .sorted(by: { $0.strength > $1.strength })
            .prefix(2)
            .map { $0 }
    }

    private func buildCategoryMarketLinks(
        from chains: [CausalChain],
        byCategory: [NewsCategory: NewsCell]
    ) -> [CausalLink] {
        var bestByPair: [String: CausalLink] = [:]
        for chain in chains {
            guard let sourceCell = byCategory[chain.category] else { continue }
            for market in chain.markets.prefix(2) {
                let weight = min(1.0, chain.strength * SignalBuilder.marketRelevance(category: chain.category, market: market))
                let key = "\(chain.category.rawValue)-\(market.rawValue)"
                if let old = bestByPair[key], old.impactWeight >= weight { continue }
                bestByPair[key] = CausalLink(
                    sourceNewsID: sourceCell.id,
                    sourceCategory: chain.category,
                    targetMarket: market,
                    impactWeight: weight
                )
            }
        }
        return Array(bestByPair.values)
    }

    private func newsScore(_ item: NewsItem) -> Double {
        ImportanceEngine.importance(severity: item.severity, attention: item.attention, freshness: item.freshness)
    }

    private func relatedness(from newsA: NewsItem, to newsB: NewsItem) -> Double {
        let categoryBonus = newsA.category == newsB.category ? 0.34 : 0.0
        let overlap = keywordOverlap(newsA.title + " " + newsA.summary, newsB.title + " " + newsB.summary)
        let hoursGap = abs(newsA.publishedAt.timeIntervalSince(newsB.publishedAt)) / 3600.0
        let recencyBonus = max(0.0, 0.24 - hoursGap * 0.025)
        return min(1.0, max(0.05, categoryBonus + overlap + recencyBonus))
    }

    private func keywordOverlap(_ left: String, _ right: String) -> Double {
        let terms = [
            "原油", "供給", "制裁", "金利", "インフレ", "半導体", "需要", "AI", "防衛", "景気",
            "地政学", "為替", "金融政策", "中東", "米株", "日本株", "エネルギー", "投資"
        ]
        let l = left.lowercased()
        let r = right.lowercased()
        let hitCount = terms.reduce(0) { count, term in
            let token = term.lowercased()
            return count + ((l.contains(token) && r.contains(token)) ? 1 : 0)
        }
        return min(0.45, Double(hitCount) * 0.11)
    }

    private func buildChainExplanation(chain: CausalChain, market: MarketKind) -> String {
        let shortA = String(chain.newsA.title.prefix(20))
        let shortB = String(chain.newsB.title.prefix(20))
        return "\(shortA) が \(shortB) を通じて \(chain.category.localizedTitle) テーマ化し、\(market.rawValue)へ波及"
    }

    private func injectRipple(for category: NewsCategory, strength: Double) {
        let clamped = min(0.22, max(0.06, strength * 0.22))
        rippleBoostByCategory[category, default: 0.0] += clamped
        for related in rippleNeighbors(for: category) {
            rippleBoostByCategory[related, default: 0.0] += clamped * 0.38
        }
    }

    private func rippleNeighbors(for category: NewsCategory) -> [NewsCategory] {
        switch category {
        case .geopolitics:
            return [.energy, .spaceDefense]
        case .energy:
            return [.geopolitics, .finance]
        case .ai:
            return [.semiconductor, .ev]
        case .semiconductor:
            return [.ai, .ev]
        case .finance:
            return [.realEstate, .consumer]
        case .consumer:
            return [.finance, .realEstate]
        case .realEstate:
            return [.finance, .consumer]
        case .spaceDefense:
            return [.geopolitics, .energy]
        case .pharma:
            return [.consumer]
        case .ev:
            return [.ai, .semiconductor]
        }
    }

    private func layoutCells(in size: CGSize, cells: [NewsCell]) -> [PositionedNewsCell] {
        guard !cells.isEmpty else { return [] }
        let bounds = CGRect(origin: .zero, size: size).insetBy(dx: 8, dy: 8)
        let fixedOrder = NewsCategory.allCases.compactMap { category in
            cells.first(where: { $0.category == category })
        }
        let pairs = fixedOrder.map { ($0, max(0.01, $0.importance)) }
        let frames = treemap(pairs: pairs, in: bounds)
        return fixedOrder.compactMap { cell in
            guard let raw = frames[cell.id] else { return nil }
            return PositionedNewsCell(cell: cell, frame: raw.insetBy(dx: 2, dy: 2))
        }
    }

    private func treemap(pairs: [(NewsCell, Double)], in rect: CGRect) -> [UUID: CGRect] {
        var result: [UUID: CGRect] = [:]
        partition(pairs: pairs, in: rect, into: &result)
        return result
    }

    private func partition(pairs: [(NewsCell, Double)], in rect: CGRect, into result: inout [UUID: CGRect]) {
        guard !pairs.isEmpty else { return }
        partitionRange(pairs: pairs, range: 0..<pairs.count, in: rect, depth: 0, into: &result)
    }

    // Fixed binary split tree: category order never changes, only boundaries move.
    private func partitionRange(
        pairs: [(NewsCell, Double)],
        range: Range<Int>,
        in rect: CGRect,
        depth: Int,
        into result: inout [UUID: CGRect]
    ) {
        guard !range.isEmpty, rect.width > 1, rect.height > 1 else { return }
        if range.count == 1 {
            let first = pairs[range.lowerBound]
            result[first.0.id] = rect
            return
        }
        let mid = range.lowerBound + (range.count / 2)
        let leftRange = range.lowerBound..<mid
        let rightRange = mid..<range.upperBound

        let leftSum = pairs[leftRange].reduce(0.0) { $0 + $1.1 }
        let rightSum = pairs[rightRange].reduce(0.0) { $0 + $1.1 }
        let total = max(0.0001, leftSum + rightSum)
        let splitRatio = max(0.12, min(0.88, leftSum / total))

        // Alternate split axis for a stable, readable map.
        let splitVertical = depth % 2 == 0
        if splitVertical {
            let leftWidth = rect.width * splitRatio
            let r1 = CGRect(x: rect.minX, y: rect.minY, width: leftWidth, height: rect.height)
            let r2 = CGRect(x: rect.minX + leftWidth, y: rect.minY, width: rect.width - leftWidth, height: rect.height)
            partitionRange(pairs: pairs, range: leftRange, in: r1, depth: depth + 1, into: &result)
            partitionRange(pairs: pairs, range: rightRange, in: r2, depth: depth + 1, into: &result)
            return
        }

        let topHeight = rect.height * splitRatio
        let r1 = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: topHeight)
        let r2 = CGRect(x: rect.minX, y: rect.minY + topHeight, width: rect.width, height: rect.height - topHeight)
        partitionRange(pairs: pairs, range: leftRange, in: r1, depth: depth + 1, into: &result)
        partitionRange(pairs: pairs, range: rightRange, in: r2, depth: depth + 1, into: &result)
    }

    private func normalize(series: [Double]) -> [Double] {
        guard !series.isEmpty else { return [] }
        let minV = series.min() ?? 0
        let maxV = series.max() ?? 1
        let span = max(0.000001, maxV - minV)
        return series.map { min(1.0, max(0.0, ($0 - minV) / span)) }
    }

    private func recomputeThemePressures() {
        let categories = NewsCategory.allCases
        let old = themePressures
        let now = Date()

        let volumeCounts: [NewsCategory: Double] = Dictionary(uniqueKeysWithValues: categories.map { category in
            let count = newsItems.filter { $0.category == category }.count
            return (category, Double(count))
        })
        let normalizedVolume = normalize(dict: volumeCounts)

        let impactByCategory: [NewsCategory: Double] = Dictionary(uniqueKeysWithValues: categories.map { category in
            let impact = links
                .filter { $0.sourceCategory == category }
                .reduce(0.0) { $0 + $1.impactWeight }
            return (category, impact)
        })
        let normalizedImpact = normalize(dict: impactByCategory)

        let recencyByCategory: [NewsCategory: Double] = Dictionary(uniqueKeysWithValues: categories.map { category in
            let categoryItems = newsItems.filter { $0.category == category }
            guard !categoryItems.isEmpty else { return (category, 0.0) }
            let avgFreshness = categoryItems.reduce(0.0) { $0 + $1.freshness } / Double(categoryItems.count)
            return (category, avgFreshness)
        })
        let normalizedRecency = normalize(dict: recencyByCategory)

        var next: [ThemeKind: Double] = [:]
        for category in categories {
            let newsVolumeWeight = normalizedVolume[category, default: 0.0] * 0.45
            let marketImpactWeight = normalizedImpact[category, default: 0.0] * 0.35
            let recencyWeight = normalizedRecency[category, default: 0.0] * 0.20
            let pressure = min(1.0, max(0.0, newsVolumeWeight + marketImpactWeight + recencyWeight))
            let theme = ThemeKind(category: category)
            next[theme] = pressure
            let previous = old[theme, default: pressure]
            if abs(previous - pressure) > 0.015 {
                themePressureUpdatedAt[category] = now
            }
        }
        themePressures = next

        print(String(format: "[PRESSURE] AI %.3f", next[.ai, default: 0.0]))
        print(String(format: "[PRESSURE] Semiconductor %.3f", next[.semiconductor, default: 0.0]))
        print(String(format: "[PRESSURE] Finance %.3f", next[.finance, default: 0.0]))
        print(String(format: "[PRESSURE] Geopolitics %.3f", next[.geopolitics, default: 0.0]))
        print(String(format: "[PRESSURE] Energy %.3f", next[.energy, default: 0.0]))
        print(String(format: "[PRESSURE] Consumer %.3f", next[.consumer, default: 0.0]))
        print(String(format: "[PRESSURE] RealEstate %.3f", next[.realEstate, default: 0.0]))
        print(String(format: "[PRESSURE] Pharma %.3f", next[.pharma, default: 0.0]))
        print(String(format: "[PRESSURE] EV %.3f", next[.ev, default: 0.0]))
        print(String(format: "[PRESSURE] Defense %.3f", next[.defense, default: 0.0]))
    }

    private func normalize(dict: [NewsCategory: Double]) -> [NewsCategory: Double] {
        guard !dict.isEmpty else { return [:] }
        let values = Array(dict.values)
        let minV = values.min() ?? 0
        let maxV = values.max() ?? 1
        let span = max(0.000001, maxV - minV)
        var out: [NewsCategory: Double] = [:]
        for (key, value) in dict {
            out[key] = min(1.0, max(0.0, (value - minV) / span))
        }
        return out
    }

    private func preferredChain(for category: NewsCategory) -> CausalChain? {
        causalChains.first(where: { $0.category == category })
    }

    private func detailedChain(for category: NewsCategory) -> CausalChain? {
        if let preferred = preferredChain(for: category) {
            return preferred
        }
        let categoryNews = newsItems
            .filter { $0.category == category }
            .sorted { lhs, rhs in
                let left = newsScore(lhs)
                let right = newsScore(rhs)
                if abs(left - right) > 0.0001 { return left > right }
                return lhs.publishedAt > rhs.publishedAt
            }
        guard let newsA = categoryNews.first else { return nil }
        let newsB = categoryNews.dropFirst().first ?? newsA
        let markets = Array(CategoryClassifier.impactTargets(for: category).prefix(2))
        guard !markets.isEmpty else { return nil }
        let relevance = markets
            .map { SignalBuilder.marketRelevance(category: category, market: $0) }
            .reduce(0.0, +) / Double(markets.count)
        let strength = min(
            1.0,
            newsScore(newsA) * 0.58 +
            newsScore(newsB) * 0.22 +
            relevance * 0.20
        )
        return CausalChain(
            newsA: newsA,
            newsB: newsB,
            category: category,
            markets: markets,
            strength: strength
        )
    }

    private func importance(for category: NewsCategory) -> Double {
        newsCells.first(where: { $0.category == category })?.importance ?? 0.1
    }

    private func boundedMinuteOffset(base: Int, min: Int, max: Int) -> Int {
        guard max >= min else { return min }
        let span = max - min + 1
        let normalized = abs(base) % span
        return min + normalized
    }

    private func layoutFingerprint(for cells: [NewsCell]) -> String {
        cells
            .sorted { $0.id.uuidString < $1.id.uuidString }
            .map { "\($0.id.uuidString):\(String(format: "%.3f", $0.importance))" }
            .joined(separator: "|")
    }

    private func formatted(value: Double, market: MarketKind) -> String {
        guard value.isFinite, value > 0 else { return "--" }
        switch market {
        case .usdjpy:
            return String(format: "%.2f", value)
        default:
            return Self.numberFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
        }
    }

    private func marketSort(_ lhs: MarketNode, _ rhs: MarketNode) -> Bool {
        func rank(_ m: MarketKind) -> Int {
            switch m {
            case .nikkei: return 0
            case .topix: return 1
            case .usdjpy: return 2
            case .sp500: return 3
            }
        }
        return rank(lhs.id) < rank(rhs.id)
    }

    func marketPulses(for selectedTheme: ThemeKind?) -> [MarketKind: MarketPulse] {
        let baseCategory: NewsCategory? = selectedTheme?.newsCategory ?? strongestCategory ?? globalDriver?.category
        let shockCategory = shockResult.themeKind?.newsCategory

        let rawByMarket: [MarketKind: Double] = Dictionary(uniqueKeysWithValues: MarketKind.allCases.map { market in
            let themeInfluence: Double = {
                guard let baseCategory else { return 0.0 }
                let relevance = SignalBuilder.marketRelevance(category: baseCategory, market: market)
                let pressure = markets.first(where: { $0.id == market })?.activePressure ?? 0.0
                return min(1.0, relevance * 0.72 + pressure * 0.28)
            }()

            let recentVolatility: Double = {
                let trend = marketTrendHistory[market] ?? []
                guard trend.count >= 2 else { return 0.0 }
                let recent = Array(trend.suffix(6))
                guard let minV = recent.min(), let maxV = recent.max() else { return 0.0 }
                return min(1.0, max(0.0, (maxV - minV) * 1.25))
            }()

            let driverAffinity: Double = {
                guard let driverCategory = globalDriver?.category else { return 0.0 }
                return min(1.0, SignalBuilder.marketRelevance(category: driverCategory, market: market))
            }()

            let shockPresence: Double = {
                guard shockResult.isDetected, let shockCategory else { return 0.0 }
                let shockRelation = SignalBuilder.marketRelevance(category: shockCategory, market: market)
                return min(1.0, shockRelation * shockResult.score)
            }()

            let score =
                themeInfluence * 0.45 +
                recentVolatility * 0.30 +
                driverAffinity * 0.15 +
                shockPresence * 0.10
            return (market, min(1.0, max(0.0, score)))
        })

        let strongest = rawByMarket.max(by: { $0.value < $1.value })?.key
        return Dictionary(uniqueKeysWithValues: MarketKind.allCases.map { market in
            let score = rawByMarket[market, default: 0.0]
            let level: PulseLevel
            switch score {
            case ..<0.25: level = .quiet
            case ..<0.50: level = .active
            case ..<0.75: level = .elevated
            default: level = .surging
            }
            return (market, MarketPulse(score: score, level: level, isStrongest: strongest == market))
        })
    }

    private static let numberFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()
}

private extension Array where Element == NewsItem {
    func uniquedByID() -> [NewsItem] {
        var seen: Set<UUID> = []
        var result: [NewsItem] = []
        for item in self where !seen.contains(item.id) {
            seen.insert(item.id)
            result.append(item)
        }
        return result
    }
}
