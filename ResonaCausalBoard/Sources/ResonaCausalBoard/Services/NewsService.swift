import Foundation

protocol NewsServiceProtocol {
    func fetchNewsState() async throws -> NewsDataState
}

actor NHKNewsService: NewsServiceProtocol {
    private let feedURLs: [URL] = [
        URL(string: "https://www3.nhk.or.jp/rss/news/cat0.xml")!,
        URL(string: "https://www3.nhk.or.jp/rss/news/cat1.xml")!,
        URL(string: "https://www3.nhk.or.jp/rss/news/cat2.xml")!,
        URL(string: "https://www3.nhk.or.jp/rss/news/cat3.xml")!,
        URL(string: "https://www3.nhk.or.jp/rss/news/cat4.xml")!,
        URL(string: "https://www3.nhk.or.jp/rss/news/cat5.xml")!,
        URL(string: "https://www3.nhk.or.jp/rss/news/cat6.xml")!,
        URL(string: "https://www3.nhk.or.jp/rss/news/cat7.xml")!
    ]

    func fetchNewsState() async throws -> NewsDataState {
        var candidates: [RawNewsCandidate] = []
        for url in feedURLs {
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { continue }
                candidates.append(contentsOf: RSSParser.parse(data: data, source: "NHK RSS"))
            } catch {
                continue
            }
        }

        let dedup = Dictionary(grouping: candidates, by: { $0.url?.absoluteString ?? $0.title }).compactMap { $0.value.first }
        let attentionByBucket = ImportanceEngine.attentionScores(items: dedup)
        let now = Date()
        let items: [NewsItem] = dedup.map { cand in
            let text = "\(cand.title) \(cand.summary)"
            let category = CategoryClassifier.classify(text: text)
            let severity = ImportanceEngine.severityScore(for: text)
            let freshness = ImportanceEngine.freshnessScore(from: cand.publishedAt, now: now)
            let attention = attentionByBucket[cand.bucketKey, default: 0.25]
            return NewsItem(
                id: UUID(),
                title: cand.title,
                summary: cand.summary,
                source: cand.source,
                url: cand.url,
                publishedAt: cand.publishedAt,
                category: category,
                severity: severity,
                attention: attention,
                freshness: freshness,
                impactTargets: CategoryClassifier.impactTargets(for: category)
            )
        }

        guard !items.isEmpty else { throw URLError(.badServerResponse) }

        let grouped = Dictionary(grouping: items, by: \.category)
        var topicImportance: [NewsCategory: Double] = [:]
        var latestTitle: [NewsCategory: String] = [:]
        for category in NewsCategory.allCases {
            let arr = grouped[category, default: []]
            let scores = arr.map { ImportanceEngine.importance(severity: $0.severity, attention: $0.attention, freshness: $0.freshness) }
            topicImportance[category] = max(0.08, min(1.0, scores.max() ?? 0.08))
            latestTitle[category] = arr.sorted(by: { $0.publishedAt > $1.publishedAt }).first?.title ?? ""
        }

        return NewsDataState(
            items: items,
            topicImportance: topicImportance,
            topicLatestTitle: latestTitle,
            fetchedAt: now,
            sourceLabel: "NHK RSS",
            isStale: false
        )
    }
}

struct MockNewsService: NewsServiceProtocol {
    func fetchNewsState() async throws -> NewsDataState {
        let now = Date()
        let sample = NewsCategory.allCases.map { category in
            NewsItem(
                id: UUID(),
                title: category.localizedTitle,
                summary: "Mock news",
                source: "Mock",
                url: nil,
                publishedAt: now,
                category: category,
                severity: 0.3,
                attention: 0.3,
                freshness: 0.4,
                impactTargets: CategoryClassifier.impactTargets(for: category)
            )
        }
        return NewsDataState(
            items: sample,
            topicImportance: Dictionary(uniqueKeysWithValues: sample.map { ($0.category, 0.22) }),
            topicLatestTitle: Dictionary(uniqueKeysWithValues: sample.map { ($0.category, $0.title) }),
            fetchedAt: now,
            sourceLabel: "Mock",
            isStale: true
        )
    }
}

private enum RSSParser {
    static func parse(data: Data, source: String) -> [RawNewsCandidate] {
        let delegate = RSSDelegate(source: source)
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.items
    }
}

private final class RSSDelegate: NSObject, XMLParserDelegate {
    private let source: String
    private var currentElement = ""
    private var title = ""
    private var summary = ""
    private var link = ""
    private var pubDate = ""
    private var inItem = false
    var items: [RawNewsCandidate] = []

    init(source: String) {
        self.source = source
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
        currentElement = elementName
        if elementName == "item" {
            inItem = true
            title = ""
            summary = ""
            link = ""
            pubDate = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard inItem else { return }
        switch currentElement {
        case "title": title += string
        case "description": summary += string
        case "link": link += string
        case "pubDate": pubDate += string
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "item" {
            inItem = false
            let date = Self.dateFormatter.date(from: pubDate.trimmingCharacters(in: .whitespacesAndNewlines)) ?? Date()
            let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanTitle.isEmpty else { return }
            let cleanSummary = summary.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let url = URL(string: link.trimmingCharacters(in: .whitespacesAndNewlines))
            let bucket = cleanTitle.lowercased().split(separator: " ").prefix(2).joined(separator: " ")
            items.append(
                RawNewsCandidate(
                    title: cleanTitle,
                    summary: cleanSummary,
                    url: url,
                    publishedAt: date,
                    source: source,
                    bucketKey: bucket
                )
            )
        }
        currentElement = ""
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "E, d MMM yyyy HH:mm:ss Z"
        return f
    }()
}
