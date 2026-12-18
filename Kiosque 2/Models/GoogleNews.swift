import Foundation

/// Flux Google Actualités en français : rubriques officielles et recherche libre.
///
/// Google réserve ces flux à un usage personnel dans un lecteur de flux. Les mots-clés d'une
/// recherche lui sont envoyés, et les liens des articles passent par ses adresses de redirection.
enum GoogleNews {

    /// Rubrique officielle de Google Actualités.
    struct Topic: Identifiable, Hashable {
        let id: String
        let label: String
        /// Segment d'adresse de la rubrique, vide pour « À la une ».
        let section: String
        /// Thème de Kiosque dans lequel le flux est classé.
        let theme: Theme

        func url(language: FeedLanguage = .french) -> URL {
            let path = section.isEmpty ? "/rss" : "/rss/headlines/section/topic/\(section)"
            return GoogleNews.makeURL(path: path, query: GoogleNews.localeQuery(for: language))
        }

        /// Nom du flux dans la bibliothèque.
        var feedTitle: String { "Google Actualités – \(label)" }
    }

    static let topics: [Topic] = [
        Topic(id: "top", label: "À la une", section: "", theme: .france),
        Topic(id: "nation", label: "France", section: "NATION", theme: .france),
        Topic(id: "world", label: "Monde", section: "WORLD", theme: .monde),
        Topic(id: "business", label: "Économie", section: "BUSINESS", theme: .economie),
        Topic(id: "technology", label: "Tech", section: "TECHNOLOGY", theme: .tech),
        Topic(id: "science", label: "Sciences", section: "SCIENCE", theme: .sciences),
        Topic(id: "health", label: "Santé", section: "HEALTH", theme: .sciences),
        Topic(id: "entertainment", label: "Divertissement", section: "ENTERTAINMENT", theme: .culture),
        Topic(id: "sports", label: "Sport", section: "SPORTS", theme: .sport)
    ]

    /// Longueur maximale d'une recherche, pour éviter des adresses démesurées.
    static let maxQueryLength = 200

    /// Adresse du flux de résultats pour un sujet libre.
    ///
    /// - Parameters:
    ///   - query: mots-clés saisis par l'utilisateur.
    ///   - language: langue et édition des résultats.
    /// - Returns: l'adresse du flux, ou `nil` si la recherche est vide.
    static func searchURL(for query: String, language: FeedLanguage = .french) -> URL? {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let limited = String(clean.prefix(maxQueryLength))
        guard let encoded = limited.addingPercentEncoding(withAllowedCharacters: .urlQueryValueAllowed) else { return nil }
        return makeURL(path: "/rss/search", query: "q=\(encoded)&\(localeQuery(for: language))")
    }

    /// Nom du flux dans la bibliothèque pour une recherche.
    static func searchTitle(for query: String) -> String {
        "Google Actualités – « \(query.trimmingCharacters(in: .whitespacesAndNewlines)) »"
    }

    // MARK: - Détails

    /// Langue et pays des résultats : français (France) ou anglais (États-Unis).
    fileprivate static func localeQuery(for language: FeedLanguage) -> String {
        switch language {
        case .french: return "hl=fr&gl=FR&ceid=FR:fr"
        case .english: return "hl=en-US&gl=US&ceid=US:en"
        }
    }

    fileprivate static func makeURL(path: String, query: String) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "news.google.com"
        components.path = path
        components.percentEncodedQuery = query
        // Les composants sont tous maîtrisés ici : l'adresse est toujours valide.
        return components.url ?? URL(fileURLWithPath: "/")
    }
}

private extension CharacterSet {
    /// Caractères non réservés d'une valeur de paramètre : tout le reste est encodé (`&`, `+`, espace…).
    static let urlQueryValueAllowed = CharacterSet(charactersIn:
        "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
}
