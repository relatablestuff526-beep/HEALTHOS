import SwiftUI

public struct ResearchLibraryView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    @State private var searchQuery = ""
    @State private var showBookmarksOnly = false

    public init() {}

    public var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme, accent: store.snapshot.dashboardConfig.accent)
        let matching = ResearchLibraryCatalog.search(searchQuery).filter { art in
            !showBookmarksOnly || store.snapshot.bookmarkedArticleIDs.contains(art.id)
        }

        ScrollView {
            LazyVStack(spacing: 14) {
                Toggle("Show Bookmarked Guides Only", isOn: $showBookmarksOnly)
                    .padding(.horizontal, 4)

                ForEach(matching) { article in
                    NavigationLink {
                        ResearchArticleDetailView(article: article)
                    } label: {
                        HealthCard {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(article.category.uppercased())
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(theme.cyan)
                                    Spacer()
                                    if store.snapshot.bookmarkedArticleIDs.contains(article.id) {
                                        Image(systemName: "bookmark.fill").foregroundStyle(theme.emerald)
                                    }
                                }
                                Text(article.title)
                                    .font(.headline)
                                    .foregroundStyle(theme.primaryText)
                                Text(article.summary)
                                    .font(.caption)
                                    .foregroundStyle(theme.secondaryText)
                                    .lineLimit(3)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Research Library")
        .searchable(text: $searchQuery, prompt: "Search clinical reference guides")
    }
}

private struct ResearchArticleDetailView: View {
    @EnvironmentObject private var store: HealthDataStore
    @Environment(\.colorScheme) private var colorScheme
    let article: ResearchArticle

    var body: some View {
        let theme = HealthOSTheme(colorScheme: colorScheme)
        let bookmarked = store.snapshot.bookmarkedArticleIDs.contains(article.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(article.category.uppercased())
                    .font(.caption.weight(.bold))
                    .foregroundStyle(theme.cyan)
                Text(article.title)
                    .font(.title2.weight(.bold))
                Text(article.summary)
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)

                HealthCard(accentEdge: theme.emerald) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Key Clinical Takeaways").font(.headline).foregroundStyle(theme.emerald)
                        ForEach(article.keyTakeaways, id: \.self) { point in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: "checkmark.circle.fill").font(.caption).foregroundStyle(theme.emerald)
                                Text(point).font(.subheadline)
                            }
                        }
                    }
                }

                ForEach(article.sections) { sec in
                    HealthCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(sec.heading).font(.headline)
                            Text(sec.content).font(.subheadline).foregroundStyle(theme.secondaryText)
                        }
                    }
                }

                HealthCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Reference Citation").font(.caption.weight(.bold)).foregroundStyle(theme.violet)
                        Text(article.citation).font(.caption).foregroundStyle(theme.secondaryText)
                        Text("Offline Educational Reference · Reviewed \(article.lastReviewed) · Not a substitute for professional medical advice.")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(16)
        }
        .background(theme.canvasBackground.ignoresSafeArea())
        .navigationTitle("Guide")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    store.toggleArticleBookmark(article.id)
                } label: {
                    Image(systemName: bookmarked ? "bookmark.fill" : "bookmark")
                }
            }
        }
    }
}
