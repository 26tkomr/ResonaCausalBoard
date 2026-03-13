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
