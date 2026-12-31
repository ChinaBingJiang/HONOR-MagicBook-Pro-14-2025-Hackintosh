import SwiftUI

// MARK: - Apple System Settings Style Components

struct SidebarIcon: View {
    let symbol: String
    let color: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.92), color],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(width: 22, height: 22)
    }
}

struct StatusDot: View {
    let level: HealthLevel
    var size: CGFloat = 8

    var body: some View {
        Circle()
            .fill(level.color)
            .frame(width: size, height: size)
    }
}

struct StatusBadge: View {
    let level: HealthLevel
    var text: String? = nil

    var body: some View {
        HStack(spacing: 5) {
            StatusDot(level: level, size: 7)
            Text(text ?? level.rawValue)
                .font(.caption.weight(.medium))
                .foregroundStyle(level == .unsupported ? .secondary : level.color)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(level.color.opacity(0.12), in: Capsule())
    }
}

struct PageHeader: View {
    let tab: ComponentTab
    let subtitle: String
    let health: HealthLevel

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tab.iconColor.opacity(0.88), tab.iconColor],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: tab.sfSymbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 2) {
                Text(tab.title)
                    .font(.title2.weight(.semibold))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()
            StatusBadge(level: health)
        }
        .padding(.bottom, 4)
    }
}

struct SettingsCard<Content: View>: View {
    let title: String?
    let trailing: AnyView?
    @ViewBuilder let content: () -> Content

    init(_ title: String? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.trailing = nil
        self.content = content
    }

    init<T: View>(_ title: String, @ViewBuilder trailing: () -> T, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.trailing = AnyView(trailing())
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title = title {
                HStack {
                    Text(title)
                        .font(.headline.weight(.semibold))
                    Spacer()
                    if let trailing = trailing {
                        trailing
                    }
                }
                .padding(.horizontal, 2)
            }

            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(nsColor: .controlBackgroundColor).opacity(0.72), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
            )
        }
    }
}

struct KeyValueRow: View {
    let label: String
    let value: String
    var valueColor: Color = .primary
    var badge: HealthLevel? = nil
    var showDivider: Bool = true

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 12)
                HStack(spacing: 6) {
                    if let b = badge {
                        StatusDot(level: b, size: 7)
                    }
                    Text(value)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(valueColor)
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                        .textSelection(.enabled)
                }
            }
            .padding(.vertical, 7)

            if showDivider {
                Divider()
                    .opacity(0.55)
            }
        }
    }
}

struct MetricRingCard: View {
    let title: String
    let valueText: String
    let subText: String
    let progress: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                ZStack {
                    Circle()
                        .stroke(color.opacity(0.18), lineWidth: 5)
                    Circle()
                        .trim(from: 0, to: CGFloat(min(1.0, max(0.0, progress))))
                        .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.35), value: progress)
                }
                .frame(width: 30, height: 30)
            }

            Text(valueText)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(subText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.72), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
    }
}

struct CoreBarTile: View {
    let item: CoreUsageItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(item.kind.color)
                Spacer()
                Text(String(format: "%.0f%%", item.usagePercent))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(item.kind.color)
                        .frame(width: max(2, geo.size.width * CGFloat(min(1.0, max(0.0, item.usagePercent / 100.0)))))
                        .animation(.easeOut(duration: 0.25), value: item.usagePercent)
                }
            }
            .frame(height: 6)

            Text("c\(item.id) · a\(item.apicId)")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .monospacedDigit()
        }
        .padding(9)
        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct SegmentedBarItem: Identifiable {
    let id = UUID()
    let label: String
    let value: Double
    let color: Color
    let detail: String
}

struct SegmentedBar: View {
    let items: [SegmentedBarItem]
    let total: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(items) { item in
                        let frac = total > 0 ? max(0, min(1, item.value / total)) : 0
                        if frac > 0.005 {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(item.color)
                                .frame(width: max(4, geo.size.width * CGFloat(frac) - 2))
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(height: 12)
            .padding(2)
            .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 5, style: .continuous))

            HStack(spacing: 16) {
                ForEach(items) { item in
                    HStack(spacing: 5) {
                        Circle()
                            .fill(item.color)
                            .frame(width: 8, height: 8)
                        Text("\(item.label) \(item.detail)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }
        }
    }
}

struct ClockRangeBar: View {
    let actMhz: Int
    let reqMhz: Int
    let minMhz: Int
    let boostMhz: Int
    let maxMhz: Int

    var body: some View {
        let upper = max(maxMhz, 2250)
        let frac = upper > 0 ? min(1.0, max(0.0, Double(actMhz) / Double(upper))) : 0

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(actMhz) MHz")
                    .font(.title2.weight(.semibold))
                    .monospacedDigit()
                Text("当前 GT 频率")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("请求 \(reqMhz) MHz · 加速上限 \(boostMhz) MHz · 峰值 \(maxMhz) MHz")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.purple, .indigo],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(6, geo.size.width * CGFloat(frac)))
                        .animation(.easeOut(duration: 0.3), value: actMhz)
                }
            }
            .frame(height: 10)

            HStack {
                Text("最低 \(minMhz) MHz")
                Spacer()
                Text("上限 \(maxMhz) MHz")
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
            .monospacedDigit()
        }
    }
}

struct TipBanner: View {
    let level: HealthLevel
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: iconName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(level.color)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(level.color.opacity(0.09), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(level.color.opacity(0.22), lineWidth: 0.5)
        )
    }

    private var iconName: String {
        switch level {
        case .ok: return "checkmark.circle.fill"
        case .warn: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        case .info: return "info.circle.fill"
        case .unsupported: return "minus.circle.fill"
        }
    }
}
