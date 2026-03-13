import SwiftUI

struct TimeRibbonView: View {
    let values: [Double]
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            let safe = normalized(values)
            let count = max(safe.count, 1)
            let spacing: CGFloat = 1.2
            let barWidth = max(1, (geo.size.width - CGFloat(count - 1) * spacing) / CGFloat(count))

            HStack(alignment: .bottom, spacing: spacing) {
                ForEach(Array(safe.enumerated()), id: \.offset) { idx, value in
                    let alpha = 0.24 + value * 0.56
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    tint.opacity(alpha * 0.45),
                                    tint.opacity(alpha)
                                ],
                                startPoint: .bottom,
                                endPoint: .top
                            )
                        )
                        .frame(width: barWidth, height: 2.4 + CGFloat(value) * max(2, geo.size.height - 2.4))
                        .overlay(alignment: .top) {
                            if idx == safe.count - 1 {
                                Circle()
                                    .fill(tint.opacity(0.68))
                                    .frame(width: 2.8, height: 2.8)
                                    .blur(radius: 0.4)
                            }
                        }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(height: 12)
    }

    private func normalized(_ values: [Double]) -> [Double] {
        guard !values.isEmpty else { return Array(repeating: 0.2, count: 16) }
        return values.map { min(1.0, max(0.0, $0)) }
    }
}
