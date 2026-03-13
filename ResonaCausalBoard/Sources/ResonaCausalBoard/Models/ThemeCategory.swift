import Foundation

struct ThemeCategory: Identifiable, Hashable {
    let kind: ThemeKind
    let labelJa: String
    let pressure: Double
    let relatedMarkets: [MarketKind]
    let relatedCompanies: [String]

    var id: String { kind.id }
}
