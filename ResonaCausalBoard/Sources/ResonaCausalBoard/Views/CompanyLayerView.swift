import SwiftUI

struct CompanyLayerView: View {
    let theme: ThemeKind?
    let companies: [CompanyNode]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("COMPANY LAYER")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(Color.white.opacity(0.62))
                Spacer()
                if let theme {
                    Text(theme.newsCategory.localizedTitle)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            Capsule(style: .continuous)
                                .fill(theme.newsCategory.tint.opacity(0.20))
                                .overlay(
                                    Capsule(style: .continuous)
                                        .stroke(theme.newsCategory.tint.opacity(0.56), lineWidth: 0.8)
                                )
                        )
                        .foregroundStyle(Color.white.opacity(0.90))
                }
            }

            if companies.isEmpty {
                Text("テーマを選択すると関連企業が表示されます")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.54))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(panelBackground)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(companies) { company in
                            companyPill(company)
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.vertical, 2)
                }
                .padding(10)
                .background(panelBackground)
            }
        }
    }

    private var panelBackground: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.03))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
            )
    }

    private func companyPill(_ company: CompanyNode) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(company.name)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.92))
                .lineLimit(1)

            if let market = company.marketAffinity.first {
                Text(market.rawValue)
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(0.11))
                    )
                    .foregroundStyle(Color.white.opacity(0.80))
            }

            Capsule(style: .continuous)
                .fill(company.theme.tint.opacity(0.66))
                .frame(width: max(18, 42 * company.score), height: 3)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(minWidth: 124, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(company.theme.tint.opacity(0.14))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(company.theme.tint.opacity(0.34), lineWidth: 0.8)
                )
        )
    }
}
