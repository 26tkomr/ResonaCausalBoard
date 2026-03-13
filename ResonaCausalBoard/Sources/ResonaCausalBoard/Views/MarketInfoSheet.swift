import SwiftUI

struct MarketInfoSheet: View {
    let market: MarketKind
    let snapshot: MarketNode?
    let primaryDriver: NewsCategory?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(market.rawValue)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Button("Close") { dismiss() }
            }

            Text(market.descriptionText)
                .font(.system(size: 15, weight: .regular, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.9))
                .lineSpacing(4)

            Divider().overlay(Color.white.opacity(0.2))

            VStack(alignment: .leading, spacing: 8) {
                if let snapshot {
                    Text("現在値: \(snapshot.valueText)")
                        .foregroundStyle(Color.white.opacity(0.88))
                    Text(String(format: "変化率: %@%.2f%%", snapshot.changePercent >= 0 ? "+" : "", snapshot.changePercent))
                        .foregroundStyle(Color.white.opacity(0.80))
                    if let primaryDriver {
                        Text("主因カテゴリ: \(primaryDriver.localizedTitle)")
                            .foregroundStyle(Color.white.opacity(0.80))
                    }
                    Text("データソース: \(snapshot.source)")
                        .foregroundStyle(Color.white.opacity(0.72))
                    if snapshot.isStale {
                        Text("stale: 取得失敗のため前回成功値を表示中")
                            .foregroundStyle(Color.orange.opacity(0.88))
                    }
                }
            }
            .font(.system(size: 13, weight: .medium, design: .rounded))

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.10, blue: 0.16), Color(red: 0.04, green: 0.06, blue: 0.11)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }
}
