import Foundation

enum ExplanationBuilder {
    static func build(category: NewsCategory, market: MarketKind, strongestNewsTitle: String?) -> String {
        let base = SignalBuilder.explanation(for: category, market: market)
        guard let title = strongestNewsTitle, !title.isEmpty else { return base }
        return "\(base)（\(title)）"
    }
}
