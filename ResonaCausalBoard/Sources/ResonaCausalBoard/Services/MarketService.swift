import Foundation

protocol MarketServiceProtocol {
    func fetchSnapshots(previous: [MarketSnapshot]) async throws -> [MarketSnapshot]
}

protocol MarketDataProvider {
    func fetchSummary(previous: MarketSummarySnapshot?) async throws -> MarketSummarySnapshot
}

struct BackendMarketDataProvider: MarketDataProvider {
    private let session: URLSession
    private let endpoint: URL
    private let stooqNikkeiURL = URL(string: "https://stooq.com/q/d/l/?s=%5Enkx&i=d")!
    private let stooqTopixURL = URL(string: "https://stooq.com/q/d/l/?s=%5Etpx&i=d")!

    init(session: URLSession = .shared, endpoint: URL? = nil) {
        self.session = session
        self.endpoint = endpoint ?? URL(string: "https://resona-api.vercel.app/api/markets")!
    }

    func fetchSummary(previous: MarketSummarySnapshot?) async throws -> MarketSummarySnapshot {
        print("[MARKETS FETCH START]")
        if let previous {
            print("[FX CACHE] value=\(previous.usdJpy) updatedAt=\(previous.updatedAt)")
        } else {
            print("[FX CACHE] value=nil updatedAt=nil")
        }

        var usdJpy = -1.0
        var sp500 = -1.0
        var nikkei = -1.0
        var topix = -1.0
        var updatedAt = Date()
        var source = "markets-api"
        var backendError: Error?

        do {
            print("[MARKETS API URL] \(endpoint.absoluteString)")
            var request = URLRequest(url: endpoint)
            request.timeoutInterval = 10
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw URLError(.badServerResponse)
            }
            print("[MARKETS STATUS] \(http.statusCode)")
            let rawBody = String(data: data, encoding: .utf8) ?? "<non-utf8>"
            print("[MARKETS BODY] \(rawBody)")
            print("[MARKETS API RESPONSE] \(rawBody)")
            print("[MARKET API RAW] \(rawBody)")
            logRawSources(from: data)
            guard (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }

            let decoded = try JSONDecoder().decode(VercelMarketSummaryDTO.self, from: data)
            let parser = ISO8601DateFormatter()
            updatedAt = decoded.updatedAt.flatMap { parser.date(from: $0) } ?? Date()
            source = decoded.source?.label ?? "markets-api"
            usdJpy = decoded.usdJpy?.value ?? -1
            sp500 = decoded.sp500?.value ?? -1
            nikkei = decoded.nikkei?.value ?? -1
            topix = decoded.topix?.value ?? -1
            print("[MARKETS DECODE SUCCESS] usd_jpy=\(String(describing: decoded.usdJpy?.value)) sp500=\(String(describing: decoded.sp500?.value)) nikkei=\(String(describing: decoded.nikkei?.value)) topix=\(String(describing: decoded.topix?.value))")
        } catch {
            backendError = error
            print("[MARKETS ERROR] \(error)")
            print("[FX ERROR] \(error.localizedDescription)")
        }

        let needsNikkeiFallback = nikkei <= 0
        let needsTopixFallback = topix <= 0
        async let nikkeiFallback = needsNikkeiFallback ? fetchStooqQuote(url: stooqNikkeiURL, marketLabel: "nikkei") : nil
        async let topixFallback = needsTopixFallback ? fetchStooqQuote(url: stooqTopixURL, marketLabel: "topix") : nil

        if let quote = try await nikkeiFallback {
            nikkei = quote.price
            updatedAt = max(updatedAt, quote.updatedAt ?? updatedAt)
        }
        if let quote = try await topixFallback {
            topix = quote.price
            updatedAt = max(updatedAt, quote.updatedAt ?? updatedAt)
        }

        print("[MARKET PARSED] usd_jpy=\(usdJpy) sp500=\(sp500) nikkei=\(nikkei) topix=\(topix)")
        print("[MARKETS UPDATED_AT] \(updatedAt.ISO8601Format())")
        print("[MARKETS SOURCE] \(source)")

        if usdJpy > 0 || sp500 > 0 || nikkei > 0 || topix > 0 {
            let summary = MarketSummarySnapshot(
                usdJpy: usdJpy,
                sp500: sp500,
                nikkei225: nikkei,
                topix: topix,
                wti: nil,
                updatedAt: updatedAt,
                stale: false,
                source: source
            )
            print("[MARKETS SNAPSHOT CREATED] \(summary)")
            print("[FX RAW] provider=\(summary.source) pair=USDJPY value=\(summary.usdJpy)")
            print("[FX SELECTED] source=fresh value=\(summary.usdJpy)")
            return summary
        }

        if let previous {
            let reason = backendError?.localizedDescription ?? "all_sources_empty"
            print("[FX FALLBACK] using cached value")
            print("[FX FALLBACK] reason=\(reason)")
            print("[FX SELECTED] source=cached value=\(previous.usdJpy)")
            return MarketSummarySnapshot(
                usdJpy: previous.usdJpy,
                sp500: previous.sp500,
                nikkei225: previous.nikkei225,
                topix: previous.topix,
                wti: previous.wti,
                updatedAt: previous.updatedAt,
                stale: true,
                source: previous.source
            )
        }

        throw backendError ?? URLError(.badServerResponse)
    }
}

struct ProviderBackedMarketService {
    private let provider: MarketDataProvider
    private var cachedSummary: MarketSummarySnapshot? = nil

    init(provider: MarketDataProvider) {
        self.provider = provider
    }

    mutating func fetchSnapshots(previous: [MarketSnapshot]) async throws -> [MarketSnapshot] {
        let summary = try await provider.fetchSummary(previous: cachedSummary)
        cachedSummary = summary
        let snapshots = Self.makeSnapshots(from: summary, previous: previous)
        print("[MARKET SNAPSHOT CREATED] \(snapshots)")
        return snapshots
    }

    private static func makeSnapshots(from summary: MarketSummarySnapshot, previous: [MarketSnapshot]) -> [MarketSnapshot] {
        let previousByMarket = Dictionary(uniqueKeysWithValues: previous.map { ($0.market, $0) })
        let current: [MarketKind: Double] = [
            .usdjpy: summary.usdJpy,
            .sp500: summary.sp500,
            .nikkei: summary.nikkei225,
            .topix: summary.topix,
        ]

        return MarketKind.allCases.map { market in
            let rawPrice = current[market, default: -1.0]
            let resolvedSource = sourceLabel(for: market)
            let previousSnapshot = previousByMarket[market]

            let snapshot: MarketSnapshot
            if rawPrice > 0 {
                var history = previousSnapshot?.history ?? []
                history.append(rawPrice)
                while history.count > 30 { history.removeFirst() }
                let previousLivePrice = previousSnapshot?.currentValue
                let changePercent: Double = {
                    guard let previousLivePrice, previousLivePrice > 0 else { return 0.0 }
                    return ((rawPrice - previousLivePrice) / previousLivePrice) * 100.0
                }()
                snapshot = MarketSnapshot(
                    market: market,
                    currentValue: rawPrice,
                    changePercent: changePercent,
                    updatedAt: summary.updatedAt,
                    history: history,
                    source: resolvedSource,
                    isStale: false
                )
            } else if let previousSnapshot, previousSnapshot.currentValue > 0 {
                print("[MARKETS CACHE HIT] market=\(market.rawValue) value=\(previousSnapshot.currentValue) updatedAt=\(previousSnapshot.updatedAt)")
                snapshot = MarketSnapshot(
                    market: market,
                    currentValue: previousSnapshot.currentValue,
                    changePercent: previousSnapshot.changePercent,
                    updatedAt: previousSnapshot.updatedAt,
                    history: previousSnapshot.history,
                    source: resolvedSource,
                    isStale: true
                )
            } else {
                print("[MARKETS CACHE MISS] market=\(market.rawValue)")
                snapshot = MarketSnapshot(
                    market: market,
                    currentValue: -1.0,
                    changePercent: 0.0,
                    updatedAt: summary.updatedAt,
                    history: previousSnapshot?.history ?? [],
                    source: resolvedSource,
                    isStale: false
                )
            }
            print("[MARKETS SNAPSHOT CREATED] \(snapshot)")
            return snapshot
        }
    }

    private static func sourceLabel(for market: MarketKind) -> String {
        switch market {
        case .usdjpy:
            return "Twelve Data (USD/JPY)"
        case .sp500:
            return "Twelve Data (SPY proxy)"
        case .nikkei:
            return "Stooq (^nkx, 参考値)"
        case .topix:
            return "Stooq (^tpx, 参考値)"
        }
    }
}

private struct StooqQuote {
    let price: Double
    let updatedAt: Date?
}

private extension BackendMarketDataProvider {
    func fetchStooqQuote(url: URL, marketLabel: String) async throws -> StooqQuote? {
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let rawBody = String(data: data, encoding: .utf8) ?? ""
        print("[MARKETS STOOQ RESPONSE] \(marketLabel)=\(rawBody)")
        return parseStooqCSV(rawBody)
    }

    func parseStooqCSV(_ text: String) -> StooqQuote? {
        let lines = text
            .split(whereSeparator: \.isNewline)
            .map(String.init)
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        guard let line = lines.last else { return nil }
        let columns = line.split(separator: ",", omittingEmptySubsequences: false).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard columns.count >= 7 else { return nil }

        let candidateTexts = [
            columns[safe: 6], // close
            columns[safe: 3], // open fallback
            columns[safe: 4], // high fallback
            columns[safe: 5], // low fallback
        ].compactMap { $0 }

        let price = candidateTexts
            .first(where: { normalizedNumber(from: $0) != nil })
            .flatMap(normalizedNumber(from:))

        guard let price, price > 0 else { return nil }

        let updatedAt: Date? = {
            guard let dateText = columns[safe: 1], let timeText = columns[safe: 2], !dateText.isEmpty else { return nil }
            if timeText.isEmpty {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.dateFormat = "yyyyMMdd"
                return formatter.date(from: dateText)
            }
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyyMMddHHmmss"
            return formatter.date(from: dateText + timeText)
        }()

        return StooqQuote(price: price, updatedAt: updatedAt)
    }

    func normalizedNumber(from text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.uppercased() != "N/D" else { return nil }
        return Double(trimmed.replacingOccurrences(of: ",", with: ""))
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

private func logRawSources(from data: Data) {
    guard
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
        let raw = json["raw"]
    else {
        print("[MARKETS TWELVE RESPONSE] raw=nil")
        print("[MARKETS STOOQ RESPONSE] raw=nil")
        return
    }

    if let rawDict = raw as? [String: Any] {
        let twelve = rawDict["twelvedata"] ?? rawDict["twelve"] ?? rawDict["usd_jpy"] ?? rawDict["sp500"] ?? rawDict
        let stooq = rawDict["stooq"] ?? rawDict["nikkei"] ?? rawDict["topix"] ?? rawDict
        print("[MARKETS TWELVE RESPONSE] \(String(describing: twelve))")
        print("[MARKETS STOOQ RESPONSE] \(String(describing: stooq))")
    } else {
        print("[MARKETS TWELVE RESPONSE] \(raw)")
        print("[MARKETS STOOQ RESPONSE] \(raw)")
    }
}

private struct FlexibleDouble: Decodable {
    let value: Double?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Double.self) {
            value = number
        } else if let text = try? container.decode(String.self) {
            let cleaned = text
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: ",", with: "")
            value = Double(cleaned)
        } else {
            value = nil
        }
    }
}

private struct VercelMarketSummaryDTO: Decodable {
    let usdJpy: FlexibleDouble?
    let sp500: FlexibleDouble?
    let nikkei: FlexibleDouble?
    let topix: FlexibleDouble?
    let updatedAt: String?
    let source: FlexibleSource?

    enum CodingKeys: String, CodingKey {
        case usdJpy = "usd_jpy"
        case sp500 = "sp500"
        case nikkei = "nikkei"
        case topix = "topix"
        case updatedAt = "updated_at"
        case source = "source"
    }
}

private struct FlexibleSource: Decodable {
    let label: String

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let string = try? container.decode(String.self) {
            label = string
            return
        }

        if let object = try? container.decode([String: String].self) {
            let ordered = ["usd_jpy", "sp500", "nikkei", "topix"]
                .compactMap { object[$0] }
            if !ordered.isEmpty {
                label = ordered.joined(separator: " / ")
                return
            }
            if let first = object.values.first {
                label = first
                return
            }
        }

        label = "markets-api"
    }
}

enum MarketServiceFactory {
    static func make() -> MarketServiceProtocol {
        var service = ProviderBackedMarketService(provider: BackendMarketDataProvider())
        return AnyMarketService {
            try await service.fetchSnapshots(previous: $0)
        }
    }
}

private struct AnyMarketService: MarketServiceProtocol {
    private let block: ([MarketSnapshot]) async throws -> [MarketSnapshot]

    init(_ block: @escaping ([MarketSnapshot]) async throws -> [MarketSnapshot]) {
        self.block = block
    }

    func fetchSnapshots(previous: [MarketSnapshot]) async throws -> [MarketSnapshot] {
        try await block(previous)
    }
}

private struct BackendMarketSummaryDTO: Decodable {
    let usdJpy: Double
    let sp500: Double
    let nikkei225: Double
    let topix: Double
    let wti: Double?
    let updatedAt: String
    let stale: Bool
    let source: String

    enum CodingKeys: String, CodingKey {
        case usdJpy = "usd_jpy"
        case sp500 = "sp500"
        case nikkei225 = "nikkei225"
        case topix = "topix"
        case wti = "wti"
        case updatedAt = "updated_at"
        case stale = "stale"
        case source = "source"
    }
}
