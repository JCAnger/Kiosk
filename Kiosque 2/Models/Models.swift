import SwiftUI

// MARK: - Données

struct Folder: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
}

struct Feed: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var url: URL
    var siteURL: URL?
    var folderID: UUID?
    /// Thème du flux. Optionnel : les bibliothèques déjà enregistrées se relisent sans migration.
    var theme: Theme?
}

/// Thèmes affichés dans la barre latérale. Distincts des dossiers, qui restent libres.
enum Theme: String, CaseIterable, Identifiable, Codable, Hashable {
    case france, monde, politique, economie, tech, sciences, culture, people, sport, environnement

    var id: String { rawValue }

    /// Thèmes préférés proposés au premier lancement.
    static let defaultFavorites: [Theme] = [.monde, .tech]

    /// Thèmes préférés d'abord, puis les autres, chacun groupe gardant son ordre d'origine.
    static func favoritesFirst(_ themes: [Theme], favorites: [Theme]) -> [Theme] {
        themes.filter { favorites.contains($0) } + themes.filter { !favorites.contains($0) }
    }

    var label: String {
        switch self {
        case .france: return "France"
        case .monde: return "Monde"
        case .politique: return "Politique"
        case .economie: return "Économie"
        case .tech: return "Tech"
        case .sciences: return "Sciences"
        case .culture: return "Culture"
        case .people: return "People"
        case .sport: return "Sport"
        case .environnement: return "Environnement"
        }
    }

    var icon: String {
        switch self {
        case .france: return "flag"
        case .monde: return "globe.europe.africa"
        case .politique: return "building.columns"
        case .economie: return "chart.line.uptrend.xyaxis"
        case .tech: return "cpu"
        case .sciences: return "atom"
        case .culture: return "theatermasks"
        case .people: return "person.2"
        case .sport: return "sportscourt"
        case .environnement: return "leaf"
        }
    }
}

struct Article: Identifiable, Codable, Hashable {
    var id: String            // "<feedID>|<guid ou lien>"
    var feedID: UUID
    var title: String
    var link: URL?
    var author: String?
    var date: Date
    var summary: String       // texte brut court
    var html: String?         // contenu HTML (flux ou texte intégral extrait)
    var imageURL: URL?
    var isRead = false
    var isStarred = false
    var isReadLater = false
    var fullTextFetched = false
    var note = ""
    var tags: [String] = []
}

// MARK: - Navigation et réglages

enum SidebarItem: Hashable {
    case all, unread, starred, readLater, today
    /// Articles des thèmes marqués en favori.
    case favoriteThemes
    case folder(UUID)
    case feed(UUID)
    case theme(Theme)
}

enum ArticleFilter: String, CaseIterable, Identifiable {
    case all, unread, starred
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "Tous"
        case .unread: return "Non lus"
        case .starred: return "Favoris"
        }
    }
}

enum ThumbnailSize: String, CaseIterable, Identifiable {
    case none, small, medium, large
    var id: String { rawValue }
    var label: String {
        switch self {
        case .none: return "Aucune"
        case .small: return "Petite"
        case .medium: return "Moyenne"
        case .large: return "Grande"
        }
    }
    var side: CGFloat {
        switch self {
        case .none: return 0
        case .small: return 56
        case .medium: return 84
        case .large: return 128
        }
    }
}

/// Règle de sélection par défaut : le premier article visible est toujours sélectionné.
enum DefaultSelection {
    /// - Parameters:
    ///   - current: article actuellement sélectionné, s'il y en a un.
    ///   - visibleIDs: identifiants des articles affichés, dans l'ordre.
    /// - Returns: la sélection courante si elle est encore visible, sinon le premier article visible, sinon `nil`.
    nonisolated static func resolve(current: String?, visibleIDs: [String]) -> String? {
        if let current, visibleIDs.contains(current) { return current }
        return visibleIDs.first
    }
}

/// Onglets de la colonne de droite (vue chronologie).
enum RailTab: String, CaseIterable, Identifiable {
    case latest, top, themes
    var id: String { rawValue }
    var label: String {
        switch self {
        case .latest: return "Dernières"
        case .top: return "Les plus lus"
        case .themes: return "Par thème"
        }
    }
}

/// Les deux tailles de vignette de la colonne « Dernières actualités » (vue chronologie).
enum RailThumbnail: String, CaseIterable, Identifiable {
    case compact, large
    var id: String { rawValue }
    var label: String { self == .compact ? "Petites vignettes" : "Grandes vignettes" }
    var icon: String { self == .compact ? "rectangle.grid.1x2" : "rectangle.split.1x2" }
    /// Taille de vignette utilisée par `ArticleCard` (toujours une image carrée).
    var cardThumbnail: ThumbnailSize { self == .compact ? .medium : .large }
}

enum DisplayMode: String, CaseIterable, Identifiable {
    case liste, chronologie
    var id: String { rawValue }
    var label: String { self == .liste ? "Liste" : "Chronologie" }
    var icon: String { self == .liste ? "list.bullet.rectangle" : "newspaper" }
}

enum ReaderMode: String, CaseIterable, Identifiable {
    case lecture, web
    var id: String { rawValue }
    var label: String { self == .lecture ? "Lecture" : "Page web" }
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "Automatique"
        case .light: return "Clair"
        case .dark: return "Sombre"
        }
    }
    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum TintChoice: String, CaseIterable, Identifiable {
    case blue, indigo, purple, pink, red, orange, green, graphite
    var id: String { rawValue }
    var color: Color {
        switch self {
        case .blue: return .blue
        case .indigo: return .indigo
        case .purple: return .purple
        case .pink: return .pink
        case .red: return .red
        case .orange: return .orange
        case .green: return .green
        case .graphite: return .gray
        }
    }
}

enum ReaderFont: String, CaseIterable, Identifiable {
    case system, serif, rounded, mono
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "Système"
        case .serif: return "New York (serif)"
        case .rounded: return "Arrondie"
        case .mono: return "Monospace"
        }
    }
    var css: String {
        switch self {
        // Uniquement les polices d'Apple. Le web n'accède à New York que par `ui-serif` :
        // le nom « New York » seul n'est pas résolu et retombait sur Georgia.
        case .system: return "-apple-system, system-ui, sans-serif"
        case .serif: return "ui-serif, 'New York', serif"
        case .rounded: return "ui-rounded, 'SF Pro Rounded', system-ui, sans-serif"
        case .mono: return "ui-monospace, 'SF Mono', monospace"
        }
    }
}

// MARK: - Erreurs

enum KiosqueError: LocalizedError {
    case badURL, duplicate, notAFeed, noFeedFound, http(Int)

    var errorDescription: String? {
        switch self {
        case .badURL: return "Cette adresse n’est pas valide."
        case .duplicate: return "Ce flux est déjà dans votre bibliothèque."
        case .notAFeed: return "Ce contenu n’est pas un flux RSS ou Atom lisible."
        case .noFeedFound: return "Aucun flux RSS/Atom trouvé sur ce site."
        case .http(let code): return "Le serveur a répondu avec l’erreur \(code)."
        }
    }
}

// MARK: - Dates

extension Date {
    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.unitsStyle = .short
        return f
    }()

    var relativeFR: String { Date.relativeFormatter.localizedString(for: self, relativeTo: Date()) }
}
