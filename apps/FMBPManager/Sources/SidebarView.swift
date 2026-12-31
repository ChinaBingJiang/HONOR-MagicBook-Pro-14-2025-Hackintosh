import SwiftUI

struct SidebarView: View {
    @Binding var selectedTab: ComponentTab?
    let snapshot: SystemSnapshot

    private var timeText: String {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df.string(from: snapshot.updatedAt)
    }

    var body: some View {
        VStack(spacing: 0) {
            List(selection: $selectedTab) {
                ForEach(SidebarSection.allCases) { section in
                    Section(section.rawValue) {
                        ForEach(ComponentTab.tabs(in: section)) { tab in
                            HStack(spacing: 9) {
                                SidebarIcon(symbol: tab.sfSymbol, color: tab.iconColor)
                                Text(tab.title)
                                    .font(.body)
                                    .lineLimit(1)
                                Spacer()
                                StatusDot(level: snapshot.health(for: tab), size: 7)
                            }
                            .padding(.vertical, 2)
                            .tag(tab)
                        }
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()

            HStack(spacing: 8) {
                Image(systemName: "laptopcomputer")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text("MagicBook Pro 14 2025")
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                    Text("更新于 \(timeText)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }
}
