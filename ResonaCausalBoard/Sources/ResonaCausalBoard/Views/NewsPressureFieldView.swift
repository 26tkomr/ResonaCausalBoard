import SwiftUI

struct NewsPressureFieldView: View {
    let cells: [PositionedNewsCell]
    let selectedTheme: ThemeKind?
    let causalHighlightedTheme: ThemeKind?
    let globalDriverTheme: ThemeKind?
    let shockHighlightedTheme: ThemeKind?
    let onSelectTheme: (ThemeKind) -> Void

    var body: some View {
        GeometryReader { proxy in
            let bounds = CGRect(origin: .zero, size: proxy.size).insetBy(dx: 4, dy: 4)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.12), lineWidth: 0.8)
                    )

                ForEach(cells) { item in
                    let rect = clampedRect(item.frame, in: bounds)
                    let kind = ThemeKind(category: item.cell.category)
                    let isSelected = selectedTheme == kind
                    let isCausalHighlighted = !isSelected && (causalHighlightedTheme == kind)
                    let isGlobalDriver = globalDriverTheme == kind
                    let isShockHighlighted = shockHighlightedTheme == kind
                    let isDimmed = causalHighlightedTheme != nil && !isSelected && !isCausalHighlighted && !isGlobalDriver
                    ThemeRegionCell(
                        kind: kind,
                        importance: item.cell.importance,
                        isSelected: isSelected,
                        isCausalHighlighted: isCausalHighlighted,
                        isGlobalDriver: isGlobalDriver,
                        isShockHighlighted: isShockHighlighted,
                        isDimmed: isDimmed
                    ) {
                        onSelectTheme(kind)
                    }
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                    .animation(.spring(response: 0.52, dampingFraction: 0.86), value: rect)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
    }

    private func clampedRect(_ rect: CGRect, in bounds: CGRect) -> CGRect {
        let minWidth: CGFloat = 34
        let minHeight: CGFloat = 26
        var width = max(minWidth, min(rect.width, bounds.width))
        var height = max(minHeight, min(rect.height, bounds.height))
        var x = rect.minX
        var y = rect.minY

        if x < bounds.minX { x = bounds.minX }
        if y < bounds.minY { y = bounds.minY }
        if x + width > bounds.maxX { x = bounds.maxX - width }
        if y + height > bounds.maxY { y = bounds.maxY - height }
        if x < bounds.minX { x = bounds.minX; width = bounds.width }
        if y < bounds.minY { y = bounds.minY; height = bounds.height }
        return CGRect(x: x, y: y, width: width, height: height)
    }
}

private struct ThemeRegionCell: View {
    let kind: ThemeKind
    let importance: Double
    let isSelected: Bool
    let isCausalHighlighted: Bool
    let isGlobalDriver: Bool
    let isShockHighlighted: Bool
    let isDimmed: Bool
    let onTap: () -> Void

    private var color: Color { kind.newsCategory.tint }
    private var title: String { kind.newsCategory.localizedTitle }
    private var badges: [MarketKind] { Array(CategoryClassifier.impactTargets(for: kind.newsCategory).prefix(2)) }

    var body: some View {
        let _ = Self.debugRender(kind: kind, isSelected: isSelected)

        GeometryReader { geo in
            let size = geo.size
            let minSide = min(size.width, size.height)
            let isCompact = minSide < 74
            let isMedium = minSide >= 74 && minSide < 108
            cardSurface
                .overlay(alignment: .topLeading) {
                    headerContent(isCompact: isCompact)
                        .padding(.horizontal, isCompact ? 6 : 8)
                        .padding(.vertical, isCompact ? 5 : 6)
                        .allowsHitTesting(false)
                }
                .overlay(alignment: .bottomLeading) {
                    bottomIndicator(size: size, isCompact: isCompact, isMedium: isMedium)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 6)
                        .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .onTapGesture(perform: onTap)
                .shadow(
                    color: isGlobalDriver ? color.opacity(0.34) : .clear,
                    radius: isGlobalDriver ? 10 : 0,
                    x: 0,
                    y: 0
                )
                .animation(.easeInOut(duration: 0.35), value: isGlobalDriver)
        }
    }

    private var cardSurface: some View {
        let fillOpacity = 0.10 + importance * 0.20
        return RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(color.opacity(fillOpacity))
            .opacity(isDimmed ? 0.78 : 1.0)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 0.6)
                    .allowsHitTesting(false)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isSelected ? color.opacity(0.95) : Color.clear, lineWidth: 2)
                    .allowsHitTesting(false)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isCausalHighlighted ? color.opacity(0.55) : Color.clear, lineWidth: 1.2)
                    .allowsHitTesting(false)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isGlobalDriver ? color.opacity(0.75) : Color.clear, lineWidth: 1.2)
                    .allowsHitTesting(false)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isShockHighlighted ? Color.orange.opacity(0.62) : Color.clear, lineWidth: 1.0)
                    .allowsHitTesting(false)
            )
    }

    private func headerContent(isCompact: Bool) -> some View {
        VStack(alignment: .leading, spacing: isCompact ? 4 : 6) {
            Text(title)
                .font(.system(size: isCompact ? 11 : 12, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.93))
                .lineLimit(1)
                .minimumScaleFactor(0.78)

            if !isCompact {
                Text(String(format: "importance %.2f", importance))
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.66))
                    .lineLimit(1)
            }

            HStack(spacing: 4) {
                ForEach(isCompact ? Array(badges.prefix(1)) : badges, id: \.self) { market in
                    badgeView(market: market)
                }
            }
        }
    }

    private func badgeView(market: MarketKind) -> some View {
        Text(market.rawValue)
            .font(.system(size: 8, weight: .semibold, design: .rounded))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.12))
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(Color.white.opacity(0.20), lineWidth: 0.5)
                    )
            )
            .foregroundStyle(Color.white.opacity(0.86))
            .lineLimit(1)
    }

    private func bottomIndicator(size: CGSize, isCompact: Bool, isMedium: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Capsule(style: .continuous)
                .fill(color.opacity(isMedium ? 0.58 : 0.66))
                .frame(
                    width: max(10, size.width * CGFloat(min(1.0, max(0.0, importance)))),
                    height: isCompact ? 2 : 3
                )
            if !isCompact {
                Rectangle()
                    .fill(Color.white.opacity(0.16))
                    .frame(width: max(0, size.width - 16), height: 0.5)
            }
        }
    }

    private static func debugRender(kind: ThemeKind, isSelected: Bool) {
        print("[RENDER] theme=\(kind.rawValue) selected=\(isSelected)")
    }
}
