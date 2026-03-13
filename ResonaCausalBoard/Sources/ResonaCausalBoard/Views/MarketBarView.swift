import SwiftUI

struct MarketBarView: View {
    let markets: [MarketNode]
    let trendHistory: [MarketKind: [Double]]
    let drivers: [MarketKind: [NewsCategory]]
    let pulses: [MarketKind: MarketPulse]
    let highlightedMarkets: Set<MarketKind>?
    let pulsePhase: Double
    let shouldDimNonHighlighted: Bool
    @Binding var selectedMarket: MarketKind?
    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(markets) { market in
                MarketCardView(
                    market: market,
                    trend: trendHistory[market.id] ?? [],
                    drivers: drivers[market.id] ?? [],
                    pulse: pulses[market.id] ?? MarketPulse(score: 0.0, level: .quiet, isStrongest: false),
                    isHighlighted: highlightedMarkets?.contains(market.id) ?? false,
                    shouldDim: shouldDimNonHighlighted && highlightedMarkets != nil && !(highlightedMarkets?.contains(market.id) ?? false),
                    pulsePhase: pulsePhase
                )
                    .onTapGesture { selectedMarket = market.id }
            }
        }
        .padding(.top, 2)
        .onAppear {
            print("[MARKETS UI] section rendered")
        }
    }
}

private struct MarketCardView: View {
    let market: MarketNode
    let trend: [Double]
    let drivers: [NewsCategory]
    let pulse: MarketPulse
    let isHighlighted: Bool
    let shouldDim: Bool
    let pulsePhase: Double

    var body: some View {
        let isUp = market.changePercent >= 0
        let isPlaceholder = market.valueText == "--"
        let pressure = max(0.0, min(1.0, market.activePressure))
        let accent = isUp ? Color(red: 0.43, green: 0.91, blue: 0.73) : Color(red: 1.0, green: 0.47, blue: 0.49)
        let highlightPulse = isHighlighted ? (0.85 + 0.15 * (sin(pulsePhase) * 0.5 + 0.5)) : 0.0
        let pulseAnim = pulse.isStrongest ? (0.90 + 0.10 * (sin(pulsePhase * 0.75) * 0.5 + 0.5)) : 1.0
        let primaryDriver = drivers.first

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Text(market.id.rawValue)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.96))
                Spacer(minLength: 6)
                HStack(spacing: 5) {
                    if market.id == .nikkei || market.id == .topix {
                        Text("参考値")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.white.opacity(0.10))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(Color.white.opacity(0.20), lineWidth: 0.6)
                                    )
                            )
                            .foregroundStyle(Color.white.opacity(0.78))
                    }
                    if let primaryDriver {
                        Text(primaryDriver.localizedTitle)
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(primaryDriver.tint.opacity(0.16))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(primaryDriver.tint.opacity(0.48), lineWidth: 0.6)
                                    )
                            )
                            .foregroundStyle(Color.white.opacity(0.86))
                    }
                    if market.isStale {
                        Text("Delayed")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.orange.opacity(0.18))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .stroke(Color.orange.opacity(0.40), lineWidth: 0.6)
                                    )
                            )
                            .foregroundStyle(Color.orange.opacity(0.85))
                    }
                }
            }
            Text(market.valueText)
                .font(.system(size: 23, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.94))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            Text(isPlaceholder ? placeholderText : String(format: "%@%.2f%%", isUp ? "+" : "", market.changePercent))
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(isPlaceholder ? Color.white.opacity(0.62) : accent)
                .lineLimit(1)
            Text(statusText(isPlaceholder: isPlaceholder))
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(market.isStale ? Color.orange.opacity(0.72) : Color.white.opacity(0.56))
                .lineLimit(1)
            Text("Source: \(market.source)")
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.5))
                .lineLimit(1)
            HStack(spacing: 8) {
                Text("PULSE \(pulse.level.label)")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.70))
                pulseBars(tint: accent)
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            TimeRibbonView(values: trend, tint: accent)
                .padding(.top, 1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 150, maxHeight: 150)
        .opacity(shouldDim ? 0.25 : 1.0)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.04 + pressure * 0.04),
                            Color.black.opacity(0.30)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(alignment: .top) {
            Capsule(style: .continuous)
                .fill(accent.opacity((0.18 + pressure * 0.28) * highlightPulse * pulseAnim))
                .frame(height: 1.4)
                .padding(.horizontal, 24)
                .offset(y: -1)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accent.opacity(0.16 + pressure * 0.34), lineWidth: 0.9)
        )
        .shadow(color: accent.opacity(isHighlighted ? 0.22 : 0.06 + pressure * 0.06), radius: isHighlighted ? 8 : 4, x: 0, y: 2)
        .animation(.easeInOut(duration: 0.3), value: isHighlighted)
        .animation(.easeInOut(duration: 0.3), value: shouldDim)
        .onAppear {
            if market.id == .usdjpy {
                print("[FX UI] rendered value=\(market.valueText) source=\(market.source) stale=\(market.isStale)")
            }
        }
        .onChange(of: market.valueText) { _, newValue in
            if market.id == .usdjpy {
                print("[FX UI] rendered value=\(newValue) source=\(market.source) stale=\(market.isStale)")
            }
        }
    }

    private func timeString(_ date: Date?) -> String {
        guard let date else { return "--:--" }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }

    private func statusText(isPlaceholder: Bool) -> String {
        if isPlaceholder {
            switch market.id {
            case .nikkei, .topix:
                return "準備中 / 更新 \(timeString(market.updatedAt))"
            default:
                return "取得待機中 / 更新 \(timeString(market.updatedAt))"
            }
        }
        return market.isStale ? "Delayed / 最終更新 \(timeString(market.updatedAt))" : "Live / 更新 \(timeString(market.updatedAt))"
    }

    private var placeholderText: String {
        switch market.id {
        case .nikkei, .topix:
            return "--"
        default:
            return "取得待機中"
        }
    }

    @ViewBuilder
    private func pulseBars(tint: Color) -> some View {
        let litCount: Int = {
            switch pulse.level {
            case .quiet: return 1
            case .active: return 2
            case .elevated: return 4
            case .surging: return 5
            }
        }()
        HStack(spacing: 3) {
            ForEach(0..<5, id: \.self) { idx in
                Capsule(style: .continuous)
                    .fill(idx < litCount ? tint.opacity(0.78) : Color.white.opacity(0.16))
                    .frame(width: 9, height: 3)
                    .opacity(pulse.isStrongest && idx < litCount ? (0.88 + 0.12 * (sin(pulsePhase * 0.75) * 0.5 + 0.5)) : 1.0)
            }
        }
    }
}
