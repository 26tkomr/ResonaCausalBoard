import SwiftUI

struct CausalTimelineView: View {
    let theme: ThemeKind
    let events: [TimelineEvent]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("CAUSAL TIMELINE")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(Color.white.opacity(0.62))
                Spacer()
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

            VStack(spacing: 8) {
                ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                    row(event: event, isLast: index == events.count - 1)
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.03))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                    )
            )
        }
    }

    private func row(event: TimelineEvent, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(spacing: 2) {
                Circle()
                    .fill(theme.newsCategory.tint.opacity(0.85))
                    .frame(width: 7, height: 7)
                if !isLast {
                    Rectangle()
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 1, height: 24)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text("\(timeString(event.timestamp))  \(event.eventType.labelJa)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.68))
                Text(event.title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .lineLimit(2)
                Text(event.subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.56))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
    }

    private func timeString(_ date: Date) -> String {
        Self.formatter.string(from: date)
    }

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()
}
