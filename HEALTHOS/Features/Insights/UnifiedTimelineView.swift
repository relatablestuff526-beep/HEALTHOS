import SwiftUI

public struct UnifiedTimelineView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchQuery = ""
    @State private var selectedCategory: TimelineCategory? = nil

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let events = HealthAnalyticsEngine.buildTimeline(
            snapshot: store.snapshot,
            categoryFilter: selectedCategory,
            searchQuery: searchQuery
        )

        ScrollView {
            LazyVStack(spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button("All (\(store.totalRecordCount()))") {
                            selectedCategory = nil
                        }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .foregroundStyle(selectedCategory == nil ? Color.black : theme.emerald)
                        .background(selectedCategory == nil ? theme.emerald : theme.emerald.opacity(0.14), in: Capsule())

                        ForEach(TimelineCategory.allCases) { cat in
                            Button(cat.displayName) {
                                selectedCategory = cat
                            }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .foregroundStyle(selectedCategory == cat ? Color.black : theme.cyan)
                            .background(selectedCategory == cat ? theme.cyan : theme.cyan.opacity(0.14), in: Capsule())
                        }
                    }
                }

                if events.isEmpty {
                    EmptyDomainStateView(
                        icon: "clock.arrow.circlepath",
                        title: "No Matching Timeline Events",
                        message: "Adjust your search filter or record health measurements to populate the unified chronological feed."
                    )
                } else {
                    ForEach(events.prefix(150)) { event in
                        HealthCard {
                            HStack(alignment: .top, spacing: 12) {
                                Image(systemName: event.category.sfSymbol)
                                    .font(.title3)
                                    .foregroundStyle(theme.emerald)
                                    .frame(width: 28)
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(event.title)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(theme.primaryText)
                                        Spacer()
                                        Text(DateFormatter.healthDateTime.string(from: event.timestamp))
                                            .font(.caption2)
                                            .foregroundStyle(theme.secondaryText)
                                    }
                                    Text(event.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(theme.secondaryText)
                                    HStack {
                                        DataSourceBadge(source: event.source)
                                        Spacer()
                                        if !event.badgeText.isEmpty {
                                            Text(event.badgeText)
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(theme.cyan)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Health Timeline")
        .searchable(text: $searchQuery, prompt: "Search all vitals, labs, meds, records")
    }
}
