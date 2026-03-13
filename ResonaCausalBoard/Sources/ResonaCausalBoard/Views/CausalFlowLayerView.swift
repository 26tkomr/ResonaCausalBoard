import SwiftUI

struct CausalFlowLayerView: View {
    let strongestChain: CausalChain?

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                baseLayer

                if let chain = strongestChain {
                    TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { context in
                        Canvas { context2d, _ in
                            let t = context.date.timeIntervalSinceReferenceDate
                            let center = CGPoint(x: proxy.size.width * 0.50, y: proxy.size.height * 0.24)
                            drawRipple(context: context2d, center: center, color: chain.category.tint, time: t)
                            drawRoute(context: context2d, chain: chain, size: proxy.size)
                        }
                    }

                    flowLabels(chain: chain)
                } else {
                    Text("ニュース波紋を待機中")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(Color.white.opacity(0.55))
                }
            }
        }
    }

    private var baseLayer: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color.white.opacity(0.02))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 0.8)
            )
    }

    private func flowLabels(chain: CausalChain) -> some View {
        VStack(spacing: 14) {
            capsule(text: "NEWS", detail: String(chain.newsA.title.prefix(26)), tint: chain.category.tint)
            capsule(text: "THEME", detail: chain.category.localizedTitle, tint: chain.category.tint)
            capsule(text: "MARKET", detail: chain.markets.first?.rawValue ?? "--", tint: Color.white)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
    }

    private func capsule(text: String, detail: String, tint: Color) -> some View {
        HStack(spacing: 8) {
            Text(text)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.70))
            Text(detail)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.92))
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule(style: .continuous)
                .fill(tint.opacity(0.14))
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(tint.opacity(0.45), lineWidth: 0.8)
                )
        )
    }

    private func drawRipple(context: GraphicsContext, center: CGPoint, color: Color, time: TimeInterval) {
        let phase = (time * 0.36).truncatingRemainder(dividingBy: 1.0)
        let radius = CGFloat(22 + phase * 88)
        let alpha = max(0.0, 0.28 - phase * 0.26)
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.stroke(
            Path(ellipseIn: rect),
            with: .color(color.opacity(alpha)),
            lineWidth: 1.1
        )

        let coreRect = CGRect(x: center.x - 3.6, y: center.y - 3.6, width: 7.2, height: 7.2)
        context.fill(Path(ellipseIn: coreRect), with: .color(color.opacity(0.90)))
    }

    private func drawRoute(context: GraphicsContext, chain: CausalChain, size: CGSize) {
        let categoryColor = chain.category.tint
        let newsPoint = CGPoint(x: size.width * 0.50, y: size.height * 0.24)
        let themePoint = CGPoint(x: size.width * 0.50, y: size.height * 0.50)
        let marketPoint = CGPoint(x: size.width * 0.50, y: size.height * 0.77)

        var path = Path()
        path.move(to: newsPoint)
        path.addLine(to: themePoint)
        path.addLine(to: marketPoint)

        context.stroke(
            path,
            with: .color(categoryColor.opacity(0.42)),
            style: StrokeStyle(lineWidth: 1.0, lineCap: .round, dash: [3, 4])
        )

        for point in [newsPoint, themePoint, marketPoint] {
            let dot = CGRect(x: point.x - 3, y: point.y - 3, width: 6, height: 6)
            context.fill(Path(ellipseIn: dot), with: .color(categoryColor.opacity(0.78)))
        }
    }
}
