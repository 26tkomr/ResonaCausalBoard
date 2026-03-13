import SwiftUI

// Topic outlet points (bottom-center anchor of each topic cell)
struct NewsPointPreferenceKey: PreferenceKey {
    static var defaultValue: [UUID: CGPoint] = [:]
    static func reduce(value: inout [UUID: CGPoint], nextValue: () -> [UUID: CGPoint]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

// Market inlet points (top-center anchor of each market card)
struct MarketPointPreferenceKey: PreferenceKey {
    static var defaultValue: [MarketKind: CGPoint] = [:]
    static func reduce(value: inout [MarketKind: CGPoint], nextValue: () -> [MarketKind: CGPoint]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}
