import Foundation

/// Règles qui limitent le nombre d'articles : date maximale de publication et doublons.
enum ArticleRules {

    // MARK: Date maximale de publication

    /// Choix proposés dans les Réglages, en jours.
    static let maxAgeChoices = [1, 2, 4, 7]
    static let defaultMaxAgeDays = 2
    private static let secondsPerDay: TimeInterval = 86_400

    /// Date avant laquelle un article est trop ancien.
    static func cutoff(maxAgeDays: Int, now: Date = Date()) -> Date {
        now.addingTimeInterval(-Double(maxAgeDays) * secondsPerDay)
    }

    /// Un article trop ancien disparaît, lu ou non. Les favoris et les articles « à lire plus tard » restent.
    static func isExpired(_ article: Article, cutoff: Date) -> Bool {
        article.date < cutoff && !article.isStarred && !article.isReadLater
    }

    // MARK: Doublons

    /// Paramètres d'adresse qui servent seulement au suivi : deux adresses qui ne diffèrent que par eux
    /// désignent le même article. Les paramètres `utm_*` sont traités à part.
    private static let trackingParameters: Set<String> = [
        "fbclid", "gclid", "igshid", "mc_cid", "mc_eid", "xtor", "at_medium", "at_campaign", "ref", "cmp", "ocid"
    ]

    /// Clé identique pour deux adresses du même article : sans schéma, sans « www. », sans `#`,
    /// sans `/` final et sans paramètres de suivi.
    static func duplicateKey(for url: URL) -> String {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.absoluteString
        }
        var host = (components.host ?? "").lowercased()
        if host.hasPrefix("www.") { host.removeFirst(4) }

        var path = components.path
        while path.count > 1, path.hasSuffix("/") { path.removeLast() }

        let query = (components.queryItems ?? [])
            .filter { item in
                let name = item.name.lowercased()
                return !name.hasPrefix("utm_") && !trackingParameters.contains(name)
            }
            .map { "\($0.name)=\($0.value ?? "")" }
            .sorted()
            .joined(separator: "&")

        return query.isEmpty ? host + path : host + path + "?" + query
    }

    /// Clé de doublon fondée sur la photo : deux articles du même flux qui ont la même image
    /// sont considérés comme identiques. `nil` si l'article n'a pas d'image.
    static func imageKey(feedID: UUID, imageURL: URL?) -> String? {
        guard let imageURL else { return nil }
        return "img|\(feedID.uuidString)|\(imageURL.absoluteString)"
    }

    /// Ne garde qu'un exemplaire de chaque article, reconnu à son adresse, ou à sa photo
    /// lorsque les deux articles viennent du même flux.
    ///
    /// L'exemplaire conservé est, dans l'ordre : un favori ou « à lire plus tard » (pour ne rien perdre
    /// de l'utilisateur), puis celui du flux ajouté en premier. Il est marqué lu si un des exemplaires
    /// l'était, pour qu'un article déjà lu ne redevienne pas non lu. Les articles sans adresse ne sont
    /// jamais considérés comme des doublons par leur adresse, ni ceux sans image par leur photo.
    ///
    /// - Parameters:
    ///   - articles: articles à nettoyer ; leur ordre est conservé.
    ///   - feedOrder: rang de chaque flux (0 = le premier ajouté) ; un flux inconnu passe en dernier.
    static func deduplicated(_ articles: [Article], feedOrder: [UUID: Int]) -> [Article] {
        let byLink = collapse(articles, feedOrder: feedOrder) { $0.link.map(duplicateKey(for:)) }
        return collapse(byLink, feedOrder: feedOrder) { imageKey(feedID: $0.feedID, imageURL: $0.imageURL) }
    }

    /// Regroupe les articles qui partagent la même clé et n'en garde qu'un par groupe.
    private static func collapse(
        _ articles: [Article],
        feedOrder: [UUID: Int],
        key: (Article) -> String?
    ) -> [Article] {
        var groups: [String: [Int]] = [:]
        for (index, article) in articles.enumerated() {
            guard let groupKey = key(article) else { continue }
            groups[groupKey, default: []].append(index)
        }

        var result = articles
        var removed = Set<Int>()
        for indices in groups.values where indices.count > 1 {
            let ranked = indices.sorted { lhs, rhs in
                rank(articles[lhs], index: lhs, feedOrder: feedOrder)
                    .lexicographicallyPrecedes(rank(articles[rhs], index: rhs, feedOrder: feedOrder))
            }
            guard let keeper = ranked.first else { continue }
            result[keeper].isRead = indices.contains { articles[$0].isRead }
            result[keeper].isStarred = indices.contains { articles[$0].isStarred }
            result[keeper].isReadLater = indices.contains { articles[$0].isReadLater }
            removed.formUnion(ranked.dropFirst())
        }

        return result.enumerated().filter { !removed.contains($0.offset) }.map(\.element)
    }

    private static func rank(_ article: Article, index: Int, feedOrder: [UUID: Int]) -> [Int] {
        let isProtected = article.isStarred || article.isReadLater
        return [isProtected ? 0 : 1, feedOrder[article.feedID] ?? .max, index]
    }
}
