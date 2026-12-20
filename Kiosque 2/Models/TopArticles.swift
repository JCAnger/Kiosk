import Foundation

/// Un thème et ses articles mis en avant.
struct TopSection: Identifiable {
    let theme: Theme
    let articles: [Article]

    var id: Theme { theme }
}

/// Sélection de l'onglet « Les plus lus » de la colonne de droite.
///
/// Les flux RSS ne contiennent aucun compteur de lectures. Le classement retenu est donc
/// la fraîcheur : les articles les plus récents de chaque thème. Tout le critère est dans
/// `sections(...)`, pour pouvoir le remplacer sans toucher aux vues.
enum TopArticles {
    /// Articles par thème quand aucun thème n'est sélectionné (vue d'ensemble).
    static let perThemeInOverview = 3
    /// Articles affichés quand un thème est sélectionné.
    static let forSingleTheme = 10
    /// Derniers articles par thème dans la liste repliable « Par thème ».
    static let latestPerTheme = 5

    /// - Parameters:
    ///   - articles: tous les articles de la bibliothèque.
    ///   - themeByFeed: thème de chaque flux ; les flux sans thème sont ignorés.
    ///   - selected: thème choisi dans la barre latérale, ou `nil` pour la vue d'ensemble.
    ///   - limitPerTheme: remplace le nombre d'articles par thème, s'il est fourni.
    /// - Returns: une section par thème non vide, dans l'ordre de `Theme.allCases`.
    static func sections(articles: [Article],
                         themeByFeed: [UUID: Theme],
                         selected: Theme?,
                         limitPerTheme: Int? = nil) -> [TopSection] {
        var grouped: [Theme: [Article]] = [:]
        for article in articles {
            guard let theme = themeByFeed[article.feedID] else { continue }
            grouped[theme, default: []].append(article)
        }

        let themes = selected.map { [$0] } ?? Theme.allCases
        let limit = limitPerTheme ?? (selected == nil ? perThemeInOverview : forSingleTheme)

        return themes.compactMap { theme in
            let latest = (grouped[theme] ?? []).sorted { $0.date > $1.date }.prefix(limit)
            return latest.isEmpty ? nil : TopSection(theme: theme, articles: Array(latest))
        }
    }

    /// Nombre d'actus proches proposées sous l'article ouvert.
    static let relatedCount = 5

    /// Nombre de vignettes gardées sous l'article sur iPhone et iPad, selon l'orientation.
    static let relatedCountPortrait = 3
    static let relatedCountLandscape = 4

    /// Les derniers articles du même thème que `article`, sans l'article lui-même.
    ///
    /// Aucune analyse du texte : « similaire » veut dire « même thème, le plus récent ».
    ///
    /// - Parameters:
    ///   - article: article ouvert.
    ///   - articles: articles candidats.
    ///   - themeByFeed: thème de chaque flux.
    ///   - limit: nombre maximal d'articles renvoyés.
    /// - Returns: au plus `limit` articles, du plus récent au plus ancien ; vide si le flux n'a pas de thème.
    static func related(to article: Article,
                        in articles: [Article],
                        themeByFeed: [UUID: Theme],
                        limit: Int = relatedCount) -> [Article] {
        guard let theme = themeByFeed[article.feedID] else { return [] }
        return Array(articles
            .filter { $0.id != article.id && themeByFeed[$0.feedID] == theme }
            .sorted { $0.date > $1.date }
            .prefix(limit))
    }

    /// Garde les sections des thèmes favoris, dans l'ordre où l'utilisateur les a ajoutés.
    ///
    /// - Parameters:
    ///   - sections: sections de tous les thèmes.
    ///   - favorites: thèmes favoris, dans l'ordre de l'utilisateur. Un favori sans article est omis.
    static func favoriteSections(_ sections: [TopSection], favorites: [Theme]) -> [TopSection] {
        favorites.compactMap { favorite in sections.first { $0.theme == favorite } }
    }
}
