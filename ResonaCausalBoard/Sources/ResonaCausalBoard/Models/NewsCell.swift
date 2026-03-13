import Foundation
import SwiftUI

enum NewsCategory: String, CaseIterable, Identifiable, Hashable {
    case ai = "AI"
    case semiconductor = "Semiconductor"
    case finance = "Finance"
    case geopolitics = "Geopolitics"
    case energy = "Energy"
    case consumer = "Consumer"
    case realEstate = "RealEstate"
    case spaceDefense = "SpaceDefense"
    case pharma = "Pharma"
    case ev = "EV"

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .ai: return "AI"
        case .geopolitics: return "地政学"
        case .energy: return "エネルギー"
        case .finance: return "金融"
        case .semiconductor: return "半導体"
        case .consumer: return "消費"
        case .realEstate: return "不動産"
        case .pharma: return "医薬"
        case .ev: return "EV"
        case .spaceDefense: return "防衛"
        }
    }

    var tint: Color {
        switch self {
        case .ai: return Color(red: 0.35, green: 0.67, blue: 0.98)            // 青
        case .geopolitics: return Color(red: 0.94, green: 0.36, blue: 0.34)   // 赤
        case .energy: return Color(red: 0.95, green: 0.62, blue: 0.22)        // 橙
        case .finance: return Color(red: 0.63, green: 0.45, blue: 0.94)       // 紫
        case .semiconductor: return Color(red: 0.33, green: 0.90, blue: 0.92) // シアン
        case .consumer: return Color(red: 0.94, green: 0.48, blue: 0.74)      // ピンク
        case .realEstate: return Color(red: 0.66, green: 0.88, blue: 0.34)    // 黄緑
        case .pharma: return Color(red: 0.35, green: 0.80, blue: 0.42)        // 緑
        case .ev: return Color(red: 0.52, green: 0.83, blue: 0.98)            // 水色
        case .spaceDefense: return Color(red: 0.95, green: 0.82, blue: 0.30)  // 黄
        }
    }
}

enum ThemeKind: String, CaseIterable, Identifiable, Hashable {
    case ai
    case semiconductor
    case finance
    case geopolitics
    case energy
    case consumer
    case realEstate
    case pharma
    case ev
    case defense

    var id: String { rawValue }

    var newsCategory: NewsCategory {
        switch self {
        case .ai: return .ai
        case .semiconductor: return .semiconductor
        case .finance: return .finance
        case .geopolitics: return .geopolitics
        case .energy: return .energy
        case .consumer: return .consumer
        case .realEstate: return .realEstate
        case .pharma: return .pharma
        case .ev: return .ev
        case .defense: return .spaceDefense
        }
    }

    init(category: NewsCategory) {
        switch category {
        case .ai: self = .ai
        case .semiconductor: self = .semiconductor
        case .finance: self = .finance
        case .geopolitics: self = .geopolitics
        case .energy: self = .energy
        case .consumer: self = .consumer
        case .realEstate: self = .realEstate
        case .pharma: self = .pharma
        case .ev: self = .ev
        case .spaceDefense: self = .defense
        }
    }
}

struct NewsCell: Identifiable, Hashable {
    let id: UUID
    let title: String
    let category: NewsCategory
    let importance: Double

    init(id: UUID = UUID(), title: String, category: NewsCategory, importance: Double) {
        self.id = id
        self.title = title
        self.category = category
        self.importance = importance
    }
}

struct PositionedNewsCell: Identifiable, Hashable {
    let cell: NewsCell
    var frame: CGRect
    var id: UUID { cell.id }
}
