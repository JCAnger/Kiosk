import SwiftUI

// MARK: - Image d'article

/// Photo d'un article, chargée seulement quand la vue apparaît et abandonnée si elle disparaît.
struct ArticleImage: View {
    let url: URL?
    /// Page de l'article : si le flux ne donne pas de photo, on y cherche l'image de partage.
    var pageURL: URL?
    /// Largeur minimale souhaitée, en pixels : en dessous, on cherche une meilleure image sur la page.
    var minPixelWidth = 0
    @State private var image: CGImage?

    var body: some View {
        Color.secondary.opacity(0.12)
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1).resizable().scaledToFill()
                } else {
                    Image(systemName: "newspaper").font(.title2).foregroundStyle(.tertiary)
                }
            }
            .clipped()
            // `task(id:)` démarre à l'apparition, s'annule à la disparition et se relance si
            // la ligne recyclée par la liste change d'article.
            .task(id: [url, pageURL]) {
                image = nil
                image = await ArticleImageService.shared.image(for: url, pageURL: pageURL, minPixelWidth: minPixelWidth)
            }
    }
}

// MARK: - Ligne d'article (liste et colonne de droite)

struct ArticleRow: View {
    let article: Article
    let feedTitle: String
    let thumb: ThumbnailSize
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            text
            if thumb != .none {
                ArticleImage(url: article.imageURL, pageURL: article.link)
                    .frame(width: thumb.side, height: thumb.side)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(.vertical, 6)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(article.isRead ? Color.clear : Color.accentColor)
                    .frame(width: 7, height: 7)
                Text("\(feedTitle) · \(article.date.relativeFR)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if article.isStarred { Image(systemName: "star.fill").font(.caption).foregroundStyle(.yellow) }
                if article.isReadLater { Image(systemName: "clock.fill").font(.caption).foregroundStyle(.secondary) }
            }
            Text(article.title)
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundStyle(article.isRead ? .secondary : .primary)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
            if thumb == .none || thumb == .large, !article.summary.isEmpty {
                Text(article.summary)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(thumb == .large ? 3 : 2)
            }
        }
    }
}

// MARK: - Menu contextuel

struct ArticleMenu: View {
    @Environment(LibraryStore.self) private var store
    let article: Article

    var body: some View {
        Button(article.isRead ? "Marquer comme non lu" : "Marquer comme lu") { store.toggleRead(article.id) }
        Button(article.isStarred ? "Retirer des favoris" : "Ajouter aux favoris") { store.toggleStar(article.id) }
        Button(article.isReadLater ? "Retirer de « À lire plus tard »" : "À lire plus tard") { store.toggleReadLater(article.id) }
        Divider()
        if let link = article.link {
            Button("Ouvrir dans le navigateur") { SystemActions.open(link) }
            Button("Copier le lien") { SystemActions.copy(link.absoluteString) }
        }
    }
}

// MARK: - Colonne « liste »

struct ArticleListView: View {
    @Environment(LibraryStore.self) private var store
    @AppStorage("thumbnailSize") private var thumb: ThumbnailSize = .medium

    var body: some View {
        @Bindable var store = store
        let items = store.visibleArticles

        Group {
            if store.feeds.isEmpty {
                EmptyLibraryView()
            } else if store.sidebar == .favoriteThemes && store.favoriteThemes.isEmpty {
                ContentUnavailableView("Aucun thème favori",
                                       systemImage: "star",
                                       description: Text("Ajoutez des thèmes favoris dans les Réglages, onglet Affichage, ou par un appui long sur un thème."))
            } else if items.isEmpty {
                ContentUnavailableView("Aucun article",
                                       systemImage: "tray",
                                       description: Text("Rien à afficher avec cette sélection ou ce filtre."))
            } else {
                cardList(items)
            }
        }
        .background(AppBackground())
    }

    /// Cartes en défilement : la sélection au clavier passe par `store.select(offset:)`,
    /// la liste suit donc la sélection avec `scrollTo`.
    private func cardList(_ items: [Article]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: DS.Spacing.small) {
                    ForEach(items) { a in
                        Button {
                            store.selectedArticleID = a.id
                            store.articleOpenRequest += 1
                        } label: {
                            ArticleCard(article: a,
                                        feedTitle: store.feed(a.feedID)?.title ?? "",
                                        thumb: thumb,
                                        isSelected: a.id == store.selectedArticleID)
                        }
                        .buttonStyle(PressableStyle())
                        .id(a.id)
                        .contextMenu { ArticleMenu(article: a) }
                    }
                }
                .padding(DS.Spacing.small)
            }
            .onChange(of: store.selectedArticleID) { _, id in
                guard let id else { return }
                proxy.scrollTo(id)
            }
        }
    }
}

// MARK: - Bibliothèque vide

struct EmptyLibraryView: View {
    @Environment(LibraryStore.self) private var store

    var body: some View {
        ContentUnavailableView {
            Label("Aucun flux", systemImage: "dot.radiowaves.up.forward")
        } description: {
            Text("Ajoutez l’adresse d’un site ou d’un flux RSS, importez un fichier OPML, ou partez d’une sélection de médias français.")
        } actions: {
            Button("Ajouter un flux…") { store.showAddFeed = true }
                .buttonStyle(.borderedProminent)
            ForEach(FeedLanguage.allCases) { language in
                Button("Ajouter les \(SuggestedFeed.defaults(for: language).count) flux \(language.preinstalledAdjective)") {
                    Task { await store.addDefaultFeeds(language: language) }
                }
            }
            Button("Importer un fichier OPML…") { store.showImporter = true }
        }
    }
}
