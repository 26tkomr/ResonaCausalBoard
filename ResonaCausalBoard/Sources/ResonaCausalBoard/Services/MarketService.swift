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
            logRawSources(from: data)
            guard (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }

            let decoded = try JSONDecoder().decode(VercelMarketSummaryDTO.self, from: data)
            let parser = ISO8601DateFormatter()
            let parsedDate = decoded.updatedAt.flatMap { parser.date(from: $0) } ?? Date()
            print("[MARKETS DECODE SUCCESS] usd_jpy=\(String(describing: decoded.usdJpy?.value)) sp500=\(String(describing: decoded.sp500?.value)) nikkei=\(String(describing: decoded.nikkei?.value)) topix=\(String(describing: decoded.topix?.value))")
            print("[MARKETS UPDATED_AT] \(decoded.updatedAt ?? parsedDate.ISO8601Format())")
            print("[MARKETS SOURCE] \(decoded.source ?? "markets-api")")

            let summary = MarketSummarySnapshot(
                usdJpy: decoded.usdJpy?.value ?? -1,
                sp500: decoded.sp500?.value ?? -1,
                nikkei225: decoded.nikkei?.value ?? -1,
                topix: decoded.topix?.value ?? -1,
                wti: nil,
                updatedAt: parsedDate,
                stale: false,
                source: decoded.source ?? "markets-api"
            )
            print("[MARKETS SNAPSHOT CREATED] \(summary)")
            print("[FX RAW] provider=\(summary.source) pair=USDJPY value=\(summary.usdJpy)")
            print("[FX SELECTED] source=fresh value=\(summary.usdJpy)")
            return summary
        } catch {
            print("[MARKETS ERROR] \(error)")
            print("[FX ERROR] \(error.localizedDescription)")
            if let previous {
                print("[FX FALLBACK] using cached value")
                print("[FX FALLBACK] reason=\(error.localizedDescription)")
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
            throw error
        }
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
        return Self.makeSnapshots(from: summary, previous: previous)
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
            value = Double(text)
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
    let source: String?

    enum CodingKeys: String, CodingKey {
        case usdJpy = "usd_jpy"
        case sp500 = "sp500"
        case nikkei = "nikkei"
        case topix = "topix"
        case updatedAt = "updated_at"
        case source = "source"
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
