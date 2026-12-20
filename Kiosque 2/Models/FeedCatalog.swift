import Foundation

/// Flux proposés dans la liste déroulante « Ajouter un flux », classés par thème.
///
/// Les adresses ont été vérifiées le 18/12/2026, mais un éditeur peut les modifier à tout moment :
/// un flux devenu invalide est simplement signalé à l'ajout.
struct SuggestedFeed: Identifiable, Hashable {
    let title: String
    let url: String
    let theme: Theme
    /// Langue des articles du flux.
    let language: FeedLanguage

    var id: String { url }

    /// Préinstallé : fait partie de la sélection ajoutée au premier lancement (`defaultURLs`).
    var isDefault: Bool { Self.defaultURLs.contains(url) }

    init(_ title: String, _ url: String, theme: Theme, language: FeedLanguage = .french) {
        self.title = title
        self.url = url
        self.theme = theme
        self.language = language
    }
}

/// Langue des flux : le catalogue, les flux préinstallés et Google Actualités s'y adaptent.
enum FeedLanguage: String, CaseIterable, Identifiable, Codable {
    case french, english

    var id: String { rawValue }

    var label: String { self == .french ? "Français" : "English" }

    /// Adjectif pour une phrase en français : « les flux français », « les flux anglais ».
    var preinstalledAdjective: String { self == .french ? "français" : "anglais" }

    /// Langue du système : anglais pour un système en anglais, français sinon.
    static var systemDefault: FeedLanguage {
        Locale.current.language.languageCode?.identifier == "en" ? .english : .french
    }
}

// MARK: - Catalogue

extension SuggestedFeed {

    /// Flux préinstallés dans une langue, ajoutés au premier lancement.
    static func defaults(for language: FeedLanguage) -> [SuggestedFeed] {
        all.filter { $0.language == language && $0.isDefault }
    }

    private static let languageByURL: [String: FeedLanguage] =
        Dictionary(all.map { ($0.url, $0.language) }, uniquingKeysWith: { first, _ in first })

    /// Un flux est affiché dans la langue choisie s'il est du catalogue dans cette langue.
    ///
    /// Un flux absent du catalogue (ajouté à la main) est toujours affiché : sa langue est inconnue.
    static func isShown(feedURL: URL, in language: FeedLanguage) -> Bool {
        languageByURL[feedURL.absoluteString].map { $0 == language } ?? true
    }

    /// Thèmes ayant au moins un flux dans cette langue, dans l'ordre de `Theme.allCases`.
    static func themes(for language: FeedLanguage) -> [Theme] {
        Theme.allCases.filter { theme in all.contains { $0.theme == theme && $0.language == language } }
    }

    /// Flux d'un thème dans une langue, triés par nom pour retrouver facilement un média.
    static func feeds(in theme: Theme, language: FeedLanguage) -> [SuggestedFeed] {
        all.filter { $0.theme == theme && $0.language == language }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    /// Thème d'un flux connu du catalogue, retrouvé par son adresse.
    static func theme(forURL url: URL) -> Theme? {
        all.first { $0.url == url.absoluteString }?.theme
    }

    /// Tout le catalogue : la sélection manuelle puis les flux vérifiés en plus.
    static let all: [SuggestedFeed] = curated + extended

    /// Sélection manuelle, qui contient les flux par défaut.
    static let curated: [SuggestedFeed] = [

        // MARK: Actualité
        SuggestedFeed("franceinfo", "https://www.francetvinfo.fr/titres.rss", theme: .france),
        SuggestedFeed("Le Monde – À la une", "https://www.lemonde.fr/rss/une.xml", theme: .france),
        SuggestedFeed("Le Figaro – À la une", "https://www.lefigaro.fr/rss/figaro_actualites-a-la-une.xml", theme: .france),
        SuggestedFeed("Libération – À la une", "https://www.liberation.fr/arc/outboundfeeds/rss-all/collection/accueil-une/?outputType=xml", theme: .france),
        SuggestedFeed("20 Minutes", "https://www.20minutes.fr/feeds/rss-une.xml", theme: .france),
        SuggestedFeed("Ouest-France", "https://www.ouest-france.fr/rss/une", theme: .france),
        SuggestedFeed("Le Parisien", "https://feeds.leparisien.fr/leparisien/rss", theme: .france),
        SuggestedFeed("L’Express", "https://www.lexpress.fr/arc/outboundfeeds/rss/alaune.xml", theme: .france),
        SuggestedFeed("Le HuffPost", "https://www.huffingtonpost.fr/feeds/index.xml", theme: .france),
        SuggestedFeed("La Croix", "https://www.la-croix.com/RSS", theme: .france),
        SuggestedFeed("France Inter", "https://www.radiofrance.fr/franceinter/rss", theme: .france),

        // MARK: Monde
        SuggestedFeed("France 24", "https://www.france24.com/fr/rss", theme: .monde),
        SuggestedFeed("RFI", "https://www.rfi.fr/fr/rss", theme: .monde),
        SuggestedFeed("Courrier international", "https://www.courrierinternational.com/feed/all/rss.xml", theme: .monde),
        SuggestedFeed("Le Monde – International", "https://www.lemonde.fr/international/rss_full.xml", theme: .monde),
        SuggestedFeed("Euronews", "https://fr.euronews.com/rss", theme: .monde),
        SuggestedFeed("Le Devoir (Québec)", "https://www.ledevoir.com/rss/manchettes.xml", theme: .monde),
        SuggestedFeed("BBC News – World", "https://feeds.bbci.co.uk/news/world/rss.xml", theme: .monde, language: .english),
        SuggestedFeed("The New York Times – World", "https://rss.nytimes.com/services/xml/rss/nyt/World.xml", theme: .monde, language: .english),
        SuggestedFeed("Al Jazeera", "https://www.aljazeera.com/xml/rss/all.xml", theme: .monde, language: .english),

        // MARK: Politique
        SuggestedFeed("Le Monde – Politique", "https://www.lemonde.fr/politique/rss_full.xml", theme: .politique),
        SuggestedFeed("Le Figaro – Politique", "https://www.lefigaro.fr/rss/figaro_politique.xml", theme: .politique),
        SuggestedFeed("franceinfo – Politique", "https://www.francetvinfo.fr/politique.rss", theme: .politique),
        SuggestedFeed("Mediapart", "https://www.mediapart.fr/articles/feed", theme: .politique),

        // MARK: Économie
        SuggestedFeed("Les Echos – Une", "https://www.lesechos.fr/rss/rss_une.xml", theme: .economie),
        SuggestedFeed("Le Monde – Économie", "https://www.lemonde.fr/economie/rss_full.xml", theme: .economie),
        SuggestedFeed("Challenges", "https://www.challenges.fr/rss.xml", theme: .economie),
        SuggestedFeed("Alternatives économiques", "https://www.alternatives-economiques.fr/rss.xml", theme: .economie),
        SuggestedFeed("BFM Business", "https://www.bfmtv.com/rss/economie/", theme: .economie),

        // MARK: Tech
        SuggestedFeed("Numerama", "https://www.numerama.com/feed/", theme: .tech),
        SuggestedFeed("Next", "https://next.ink/feed/", theme: .tech),
        SuggestedFeed("Frandroid", "https://www.frandroid.com/feed", theme: .tech),
        SuggestedFeed("Korben", "https://korben.info/feed", theme: .tech),
        SuggestedFeed("01net", "https://www.01net.com/feed/", theme: .tech),
        SuggestedFeed("Clubic", "https://www.clubic.com/feed/news.rss", theme: .tech),
        SuggestedFeed("Les Numériques", "https://www.lesnumeriques.com/rss.xml", theme: .tech),
        SuggestedFeed("Journal du Geek", "https://www.journaldugeek.com/feed/", theme: .tech),
        SuggestedFeed("The Verge", "https://www.theverge.com/rss/index.xml", theme: .tech, language: .english),
        SuggestedFeed("Ars Technica", "https://feeds.arstechnica.com/arstechnica/index", theme: .tech, language: .english),
        SuggestedFeed("Wired", "https://www.wired.com/feed/rss", theme: .tech, language: .english),

        // MARK: Apple et développement
        SuggestedFeed("Apple Newsroom", "https://www.apple.com/newsroom/rss-feed.rss", theme: .tech, language: .english),
        SuggestedFeed("MacRumors", "https://feeds.macrumors.com/MacRumors-All", theme: .tech, language: .english),
        SuggestedFeed("9to5Mac", "https://9to5mac.com/feed/", theme: .tech, language: .english),
        SuggestedFeed("Daring Fireball", "https://daringfireball.net/feeds/main", theme: .tech, language: .english),
        SuggestedFeed("Swift.org", "https://www.swift.org/atom.xml", theme: .tech, language: .english),
        SuggestedFeed("Swift by Sundell", "https://www.swiftbysundell.com/feed.rss", theme: .tech, language: .english),
        SuggestedFeed("Hacking with Swift", "https://www.hackingwithswift.com/articles/rss", theme: .tech, language: .english),

        // MARK: Sciences
        SuggestedFeed("Futura Sciences", "https://www.futura-sciences.com/rss/actualites.xml", theme: .sciences),
        SuggestedFeed("The Conversation France", "https://theconversation.com/fr/articles.atom", theme: .sciences),
        SuggestedFeed("Sciences et Avenir", "https://www.sciencesetavenir.fr/rss.xml", theme: .sciences),
        SuggestedFeed("CNRS Le journal", "https://lejournal.cnrs.fr/rss", theme: .sciences),
        SuggestedFeed("Le Monde – Sciences", "https://www.lemonde.fr/sciences/rss_full.xml", theme: .sciences),
        SuggestedFeed("Nature", "https://www.nature.com/nature.rss", theme: .sciences, language: .english),
        SuggestedFeed("Quanta Magazine", "https://www.quantamagazine.org/feed/", theme: .sciences, language: .english),

        // MARK: Culture
        SuggestedFeed("Le Monde – Culture", "https://www.lemonde.fr/culture/rss_full.xml", theme: .culture),
        SuggestedFeed("France Culture", "https://www.radiofrance.fr/franceculture/rss", theme: .culture),
        SuggestedFeed("Konbini", "https://www.konbini.com/fr/feed/", theme: .culture),
        SuggestedFeed("jeuxvideo.com", "https://www.jeuxvideo.com/rss/rss.xml", theme: .culture),

        // MARK: People
        SuggestedFeed("Public", "https://www.public.fr/feed", theme: .people),
        SuggestedFeed("Paris Match – People", "https://www.parismatch.com/rss/people.xml", theme: .people),
        SuggestedFeed("Closer", "https://www.closermag.fr/rss", theme: .people),
        SuggestedFeed("20 Minutes – People", "https://www.20minutes.fr/feeds/rss-people.xml", theme: .people),
        SuggestedFeed("Télé Star", "https://www.telestar.fr/rss", theme: .people),
        SuggestedFeed("Programme TV", "https://www.programme-tv.net/rss/news.xml", theme: .people),
        SuggestedFeed("E! Online", "https://www.eonline.com/syndication/feeds/rssfeeds/topstories.xml", theme: .people, language: .english),

        // MARK: Sport
        SuggestedFeed("L’Équipe", "https://dwh.lequipe.fr/api/edito/rss?path=/", theme: .sport),
        SuggestedFeed("RMC Sport", "https://rmcsport.bfmtv.com/rss/fil-sport/", theme: .sport),
        SuggestedFeed("Le Monde – Sport", "https://www.lemonde.fr/sport/rss_full.xml", theme: .sport),
        SuggestedFeed("BBC Sport", "https://feeds.bbci.co.uk/sport/rss.xml", theme: .sport, language: .english),

        // MARK: Environnement
        SuggestedFeed("Reporterre", "https://reporterre.net/spip.php?page=backend", theme: .environnement),
        SuggestedFeed("Le Monde – Planète", "https://www.lemonde.fr/planete/rss_full.xml", theme: .environnement),
        SuggestedFeed("Vert", "https://vert.eco/feed", theme: .environnement),
        SuggestedFeed("Basta!", "https://basta.media/spip.php?page=backend", theme: .environnement),

        // MARK: Idées
        SuggestedFeed("Le Monde – Idées", "https://www.lemonde.fr/idees/rss_full.xml", theme: .culture),
        SuggestedFeed("Le Grand Continent", "https://legrandcontinent.eu/fr/feed/", theme: .monde),
        SuggestedFeed("Usbek & Rica", "https://usbeketrica.com/fr/rss", theme: .culture),

        // MARK: Hebdos, régionale et analyse
        SuggestedFeed("L’Obs", "https://www.nouvelobs.com/a-la-une/rss.xml", theme: .france),
        SuggestedFeed("Atlantico", "https://www.atlantico.fr/rss.xml", theme: .france),
        SuggestedFeed("Charlie Hebdo", "https://charliehebdo.fr/feed/", theme: .france),
        SuggestedFeed("L’Alsace", "https://www.lalsace.fr/rss", theme: .france),
        SuggestedFeed("Arrêt sur images", "https://api.arretsurimages.net/api/public/rss/all-content", theme: .france),
        SuggestedFeed("Causeur", "https://www.causeur.fr/feed", theme: .politique),
        SuggestedFeed("L’Opinion", "https://www.lopinion.fr/index.rss", theme: .politique),
        SuggestedFeed("Le Canard enchaîné", "https://www.lecanardenchaine.fr/rss/index.xml", theme: .politique),
        SuggestedFeed("Contexte", "https://www.contexte.com/articles/rss", theme: .politique),
        SuggestedFeed("La Tribune", "https://www.latribune.fr/rss/rubriques/actualite.html", theme: .economie),
        SuggestedFeed("Capital", "https://feed.prismamediadigital.com/v1/cap/rss?limit=20", theme: .economie)
    ]
}
