import SwiftUI

/// Colonne de droite : les derniers articles de chaque thème favori, dans l'ordre des favoris.
///
/// Un clic ouvre l'article. En mode « Chronologie », il s'ouvre dans le lecteur plein cadre,
/// en mode « Liste » dans la colonne de lecture.
struct FavoriteThemesColumn: View {
    @Environment(LibraryStore.self) private var store
    @AppStorage("displayMode") private var mode: DisplayMode = .liste

    var body: some View {
        VStack(spacing: 0) {
            header
            content
        }
        .background(AppBackground())
    }

    // MARK: Contenu

    private var header: some View {
        HStack(spacing: DS.Spacing.small) {
            Label("Thèmes favoris", systemImage: "star.fill")
                .font(.headline)
                .foregroundStyle(DS.Palette.accentBlue)
                .lineLimit(1)
            Spacer()
            chooser
        }
        .padding(DS.Spacing.medium)
    }

    /// Menu pour cocher ou décocher les thèmes favoris, sans passer par la barre de gauche.
    private var chooser: some View {
        Menu {
            ForEach(Theme.allCases) { theme in
                Toggle(isOn: Binding(
                    get: { store.isFavorite(theme) },
                    set: { _ in store.toggleFavorite(theme) }
                )) {
                    Label(theme.label, systemImage: theme.icon)
                }
            }
        } label: {
            Label("Choisir les thèmes favoris", systemImage: "slider.horizontal.3")
                .labelStyle(.iconOnly)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Choisir les thèmes favoris")
    }

    @ViewBuilder
    private var content: some View {
        let sections = store.favoriteSections
        if store.favoriteThemes.isEmpty {
            ContentUnavailableView("Aucun thème favori", systemImage: "star",
                                   description: Text("Choisissez des thèmes avec le bouton en haut de cette colonne."))
        } else if sections.isEmpty {
            ContentUnavailableView("Aucun article", systemImage: "tray",
                                   description: Text("Vos thèmes favoris n'ont pas d'article dans cette langue."))
        } else {
            // Une section par thème favori, chacune avec son propre défilement et une hauteur égale.
            VStack(spacing: 0) {
                ForEach(sections) { section in
                    if section.id != sections.first?.id { Divider() }
                    themeSection(section)
                }
            }
        }
    }

    /// Un thème : son titre fixe, puis sa propre liste défilante d'articles.
    ///
    /// Un `List` ne construit (et ne charge l'image d') une ligne que lorsqu'elle va apparaître.
    private func themeSection(_ section: TopSection) -> some View {
        VStack(spacing: 0) {
            Label(section.theme.label, systemImage: section.theme.icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, DS.Spacing.medium)
                .padding(.vertical, DS.Spacing.small)
                .accessibilityAddTraits(.isHeader)
            List(section.articles) { article in
                card(article)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: DS.Spacing.small / 2,
                                              leading: DS.Spacing.small,
                                              bottom: DS.Spacing.small / 2,
                                              trailing: DS.Spacing.small))
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .frame(maxHeight: .infinity)
    }

    private func card(_ article: Article) -> some View {
        Button { open(article) } label: {
            ArticleCard(article: article,
                        feedTitle: store.feed(article.feedID)?.title ?? "",
                        thumb: .medium,
                        isSelected: article.id == store.selectedArticleID)
        }
        .buttonStyle(PressableStyle())
        .contextMenu { ArticleMenu(article: article) }
    }

    private func open(_ article: Article) {
        store.selectedArticleID = article.id
        if mode == .chronologie { store.timelineOpen = true }
    }
}

#Preview("Clair") {
    FavoriteThemesColumn()
        .environment(LibraryStore())
        .frame(width: DS.Size.favoritesWidth, height: 600)
        .preferredColorScheme(.light)
}

#Preview("Sombre") {
    FavoriteThemesColumn()
        .environment(LibraryStore())
        .frame(width: DS.Size.favoritesWidth, height: 600)
        .preferredColorScheme(.dark)
}
