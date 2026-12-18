import SwiftUI
import Observation
import AppKit
import UniformTypeIdentifiers

private struct Library: Codable {
    var folders: [Folder] = []
    var feeds: [Feed] = []
    var articles: [Article] = []
}

@MainActor @Observable
final class LibraryStore {

    // Données
    var folders: [Folder] = []
    var feeds: [Feed] = []
    var articles: [Article] = []

    // Navigation et état de l'interface
    var sidebar: SidebarItem? = .all
    var selectedArticleID: String?
    var filter: ArticleFilter = .all
    var searchText = ""
    var timelineOpen = false
    var isRefreshing = false
    var lastRefresh: Date?
    var feedErrors: [UUID: String] = [:]
    var lastError: String?
    var showAddFeed = false
    var showAddFolder = false

    /// Langue des flux affichés. Les flux des deux langues restent téléchargés : seul l'affichage change.
    var language: FeedLanguage = .systemDefault {
        didSet {
            guard language != oldValue else { return }
            UserDefaults.standard.set(language.rawValue, forKey: Self.feedLanguageKey)
            resetSidebarIfUnavailable()
            updateBadge()
            ensureSelection()
        }
    }
    var showImporter = false
    var showExporter = false

    private static let defaultsVersionKey = "defaultFeedsVersion"
    private static let feedLanguageKey = "feedLanguage"
    private static let didMergeLegacyFolderKey = "didMergeLegacyActualiteFolder"
    private static let favoriteThemesKey = "favoriteThemes"
    /// Nombre de flux récupérés en parallèle à l'ajout de la sélection préinstallée.
    private static let seedConcurrency = 6
    /// Nombre de flux en échec détaillés dans le message d'erreur.
    private static let maxReportedFailures = 8

    /// Thèmes préférés, dans l'ordre où l'utilisateur les a ajoutés. Enregistrés à part de la
    /// bibliothèque pour ne pas changer son format.
    var favoriteThemes: [Theme] = []

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private var saveTask: Task<Void, Never>?

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Kiosque", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        fileURL = base.appendingPathComponent("bibliotheque.json")
        load()
        favoriteThemes = Self.loadFavoriteThemes()
        language = UserDefaults.standard.string(forKey: Self.feedLanguageKey)
            .flatMap(FeedLanguage.init(rawValue:)) ?? .systemDefault
    }

    // MARK: Persistance

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let lib = try? decoder.decode(Library.self, from: data) {
            folders = lib.folders
            feeds = lib.feeds
            articles = lib.articles
        }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    private func saveNow() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let lib = Library(folders: folders, feeds: feeds, articles: articles)
        if let data = try? encoder.encode(lib) { try? data.write(to: fileURL, options: .atomic) }
    }

    // MARK: Lecture des données

    func feed(_ id: UUID) -> Feed? { feeds.first { $0.id == id } }
    func article(_ id: String?) -> Article? {
        guard let id else { return nil }
        return articles.first { $0.id == id }
    }

    /// Flux affichés dans la langue choisie.
    private var shownFeeds: [Feed] {
        feeds.filter { SuggestedFeed.isShown(feedURL: $0.url, in: language) }
    }

    /// Articles des flux affichés. Un article dont le flux a été supprimé (favori, par exemple) reste visible.
    private var shownArticles: [Article] {
        let hidden = Set(feeds.filter { !SuggestedFeed.isShown(feedURL: $0.url, in: language) }.map(\.id))
        return hidden.isEmpty ? articles : articles.filter { !hidden.contains($0.feedID) }
    }

    /// Si la sélection de la barre latérale n'existe plus dans cette langue, on revient à « Tous les articles ».
    private func resetSidebarIfUnavailable() {
        switch sidebar {
        case .feed(let id)?:
            if let feed = feed(id), !SuggestedFeed.isShown(feedURL: feed.url, in: language) { sidebar = .all }
        case .theme(let theme)?:
            if !themesInUse.contains(theme) { sidebar = .all }
        default:
            break
        }
    }

    /// Dossiers à afficher : ceux qui ont des flux dans la langue choisie, et les dossiers encore vides.
    var shownFolders: [Folder] {
        folders.filter { folder in
            let inFolder = feeds.filter { $0.folderID == folder.id }
            return inFolder.isEmpty || inFolder.contains { SuggestedFeed.isShown(feedURL: $0.url, in: language) }
        }
    }

    /// Flux affichés d'un dossier, triés par nom.
    func feeds(in folderID: UUID?) -> [Feed] {
        shownFeeds.filter { $0.folderID == folderID }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    func scoped(_ item: SidebarItem) -> [Article] {
        let articles = shownArticles
        switch item {
        case .all: return articles
        case .unread: return articles.filter { !$0.isRead }
        case .starred: return articles.filter { $0.isStarred }
        case .readLater: return articles.filter { $0.isReadLater }
        case .today: return articles.filter { Calendar.current.isDateInToday($0.date) }
        case .folder(let id):
            let ids = Set(feeds.filter { $0.folderID == id }.map { $0.id })
            return articles.filter { ids.contains($0.feedID) }
        case .feed(let id):
            return articles.filter { $0.feedID == id }
        case .theme(let theme):
            let ids = Set(shownFeeds.filter { self.theme(of: $0) == theme }.map { $0.id })
            return articles.filter { ids.contains($0.feedID) }
        }
    }

    // MARK: Thèmes

    /// Thème d'un flux : celui qui a été enregistré, sinon celui du catalogue s'il le connaît.
    func theme(of feed: Feed) -> Theme? {
        feed.theme ?? SuggestedFeed.theme(forURL: feed.url)
    }

    /// Thèmes qui ont au moins un flux dans la bibliothèque, préférés en tête.
    var themesInUse: [Theme] {
        let used = Set(shownFeeds.compactMap { theme(of: $0) })
        return Theme.favoritesFirst(Theme.allCases.filter { used.contains($0) }, favorites: favoriteThemes)
    }

    // MARK: Personnalisation

    func isFavorite(_ theme: Theme) -> Bool { favoriteThemes.contains(theme) }

    func toggleFavorite(_ theme: Theme) {
        if let index = favoriteThemes.firstIndex(of: theme) {
            favoriteThemes.remove(at: index)
        } else {
            favoriteThemes.append(theme)
        }
        UserDefaults.standard.set(favoriteThemes.map(\.rawValue), forKey: Self.favoriteThemesKey)
    }

    /// Change le thème d'un flux (par exemple pour un flux ajouté à la main, sans thème).
    func setTheme(_ theme: Theme, forFeed id: UUID) {
        guard let i = feeds.firstIndex(where: { $0.id == id }) else { return }
        feeds[i].theme = theme
        scheduleSave()
    }

    private static func loadFavoriteThemes() -> [Theme] {
        let raw = UserDefaults.standard.stringArray(forKey: favoriteThemesKey) ?? []
        return raw.compactMap(Theme.init(rawValue:))
    }

    private var themeByFeed: [UUID: Theme] {
        var map: [UUID: Theme] = [:]
        for feed in shownFeeds { if let t = theme(of: feed) { map[feed.id] = t } }
        return map
    }

    /// Contenu de l'onglet « Les plus lus » pour la sélection actuelle de la barre latérale.
    var topSections: [TopSection] {
        var selected: Theme?
        if case .theme(let t)? = sidebar { selected = t }
        return TopArticles.sections(articles: shownArticles, themeByFeed: themeByFeed, selected: selected)
    }

    /// Contenu de l'onglet « Par thème » : les derniers articles de chaque thème, quelle que
    /// soit la sélection de la barre latérale.
    var latestByTheme: [TopSection] {
        let order = Theme.favoritesFirst(Theme.allCases, favorites: favoriteThemes)
        return TopArticles.sections(articles: shownArticles, themeByFeed: themeByFeed, selected: nil,
                                    limitPerTheme: TopArticles.latestPerTheme)
            .sorted { (order.firstIndex(of: $0.theme) ?? .max) < (order.firstIndex(of: $1.theme) ?? .max) }
    }

    /// Contenu de la colonne « Thèmes favoris » : les derniers articles de chaque thème favori,
    /// dans l'ordre des favoris, quelle que soit la sélection de la barre latérale.
    var favoriteSections: [TopSection] {
        let sections = TopArticles.sections(articles: shownArticles, themeByFeed: themeByFeed, selected: nil,
                                            limitPerTheme: TopArticles.latestPerTheme)
        return TopArticles.favoriteSections(sections, favorites: favoriteThemes)
    }

    func unreadCount(for item: SidebarItem) -> Int {
        scoped(item).filter { !$0.isRead }.count
    }

    var visibleArticles: [Article] {
        var list = scoped(sidebar ?? .all)
        switch filter {
        case .all: break
        case .unread: list = list.filter { !$0.isRead || $0.id == selectedArticleID }
        case .starred: list = list.filter { $0.isStarred }
        }
        let q = searchText.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            list = list.filter { $0.title.localizedCaseInsensitiveContains(q) || $0.summary.localizedCaseInsensitiveContains(q) }
        }
        return list
    }

    var title: String {
        switch sidebar ?? .all {
        case .all: return "Tous les articles"
        case .unread: return "Non lus"
        case .starred: return "Favoris"
        case .readLater: return "À lire plus tard"
        case .today: return "Aujourd’hui"
        case .folder(let id): return folders.first { $0.id == id }?.name ?? "Dossier"
        case .feed(let id): return feed(id)?.title ?? "Flux"
        case .theme(let theme): return theme.label
        }
    }

    // MARK: Actions sur les articles

    func update(_ id: String, _ change: (inout Article) -> Void) {
        guard let i = articles.firstIndex(where: { $0.id == id }) else { return }
        change(&articles[i])
        scheduleSave()
        updateBadge()
    }

    func setRead(_ id: String, _ read: Bool) {
        guard let a = article(id), a.isRead != read else { return }
        update(id) { $0.isRead = read }
    }

    func toggleRead(_ id: String) { update(id) { $0.isRead.toggle() } }
    func toggleStar(_ id: String) { update(id) { $0.isStarred.toggle() } }
    func toggleReadLater(_ id: String) { update(id) { $0.isReadLater.toggle() } }

    func markAllRead(in item: SidebarItem) {
        let ids = Set(scoped(item).map { $0.id })
        for i in articles.indices where ids.contains(articles[i].id) { articles[i].isRead = true }
        scheduleSave()
        updateBadge()
    }

    func openInBrowser(_ id: String?) {
        if let link = article(id)?.link { NSWorkspace.shared.open(link) }
    }

    /// Garde toujours un article sélectionné : le premier de la liste affichée par défaut.
    func ensureSelection() {
        let resolved = DefaultSelection.resolve(current: selectedArticleID,
                                                visibleIDs: visibleArticles.map(\.id))
        if resolved != selectedArticleID { selectedArticleID = resolved }
    }

    func select(offset: Int) {
        let list = visibleArticles
        guard !list.isEmpty else { return }
        let current = list.firstIndex { $0.id == selectedArticleID } ?? (offset > 0 ? -1 : list.count)
        let target = min(max(current + offset, 0), list.count - 1)
        selectedArticleID = list[target].id
    }

    func updateBadge() {
        let n = shownArticles.filter { !$0.isRead }.count
        NSApplication.shared.dockTile.badgeLabel = n > 0 ? String(n) : ""
    }

    // MARK: Dossiers et flux

    func addFolder(named name: String) {
        let clean = name.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty, !folders.contains(where: { $0.name == clean }) else { return }
        folders.append(Folder(name: clean))
        scheduleSave()
    }

    func rename(folder id: UUID, to name: String) {
        guard let i = folders.firstIndex(where: { $0.id == id }) else { return }
        folders[i].name = name
        scheduleSave()
    }

    func deleteFolder(_ id: UUID) {
        for i in feeds.indices where feeds[i].folderID == id { feeds[i].folderID = nil }
        folders.removeAll { $0.id == id }
        if sidebar == .folder(id) { sidebar = .all }
        scheduleSave()
    }

    func rename(feed id: UUID, to name: String) {
        guard let i = feeds.firstIndex(where: { $0.id == id }) else { return }
        feeds[i].title = name
        scheduleSave()
    }

    func move(feed id: UUID, to folderID: UUID?) {
        guard let i = feeds.firstIndex(where: { $0.id == id }) else { return }
        feeds[i].folderID = folderID
        scheduleSave()
    }

    func deleteFeed(_ id: UUID) {
        feeds.removeAll { $0.id == id }
        articles.removeAll { $0.feedID == id && !$0.isStarred }
        if sidebar == .feed(id) { sidebar = .all }
        scheduleSave()
        updateBadge()
    }

    /// - Parameter title: nom à donner au flux ; sinon celui que publie le flux.
    @discardableResult
    func addFeed(from input: String, folderID: UUID?, theme: Theme? = nil, title: String? = nil) async throws -> Feed {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if !s.contains("://") { s = "https://" + s }
        guard let url = URL(string: s), url.host != nil else { throw KiosqueError.badURL }

        let feedURL = try await FeedService.shared.resolveFeedURL(url)
        if feeds.contains(where: { $0.url == feedURL }) { throw KiosqueError.duplicate }
        let parsed = try await FeedService.shared.load(feedURL)

        let newFeed = Feed(
            title: title ?? (parsed.title.isEmpty ? (feedURL.host ?? "Flux") : HTML.plain(parsed.title)),
            url: feedURL,
            siteURL: parsed.siteURL,
            folderID: folderID,
            theme: theme
        )
        feeds.append(newFeed)
        merge(parsed, into: newFeed.id)
        scheduleSave()
        return newFeed
    }

    /// Ajoute un flux du catalogue, classé dans son thème et rangé dans le dossier de ce thème.
    ///
    /// Le dossier n'est créé qu'une fois le flux ajouté, pour ne pas laisser de dossier vide si le flux échoue.
    func addSuggested(_ suggestion: SuggestedFeed) async throws {
        let feed = try await addFeed(from: suggestion.url, folderID: nil, theme: suggestion.theme)
        move(feed: feed.id, to: folderID(named: suggestion.theme.label))
    }

    /// Dossier portant ce nom, créé s'il n'existe pas encore.
    private func folderID(named name: String) -> UUID {
        if let existing = folders.first(where: { $0.name == name }) { return existing.id }
        let folder = Folder(name: name)
        folders.append(folder)
        return folder.id
    }

    /// L'ancien dossier « Actualité » faisait doublon avec le thème « France » : ses flux passent dans
    /// le dossier « France », puis il est supprimé.
    private func mergeLegacyActualiteFolder() {
        guard let legacy = folders.first(where: { $0.name == "Actualité" }) else { return }
        let target = folderID(named: Theme.france.label)
        for feed in feeds where feed.folderID == legacy.id { move(feed: feed.id, to: target) }
        folders.removeAll { $0.id == legacy.id }
        scheduleSave()
    }

    /// Range dans le dossier de leur thème les flux sans dossier dont le thème est connu.
    ///
    /// Appelé une fois par version de la sélection préinstallée : on ne ramène pas dans un dossier
    /// un flux que l'utilisateur en a sorti plus tard.
    private func organizeUnfiledFeedsByTheme() {
        let unfiled = feeds.filter { $0.folderID == nil }
        for feed in unfiled {
            guard let theme = theme(of: feed) else { continue }
            move(feed: feed.id, to: folderID(named: theme.label))
        }
    }

    /// Ajoute les flux marqués comme « par défaut » dans le catalogue.
    /// Ajoute les flux préinstallés d'une langue.
    ///
    /// Plus de cent flux à récupérer : on en traite plusieurs à la fois, sans quoi l'attente
    /// se compterait en minutes.
    /// - Returns: `false` si aucun flux n'a pu être traité (hors ligne, par exemple).
    @discardableResult
    func addDefaultFeeds(language: FeedLanguage) async -> Bool {
        isRefreshing = true
        defer { isRefreshing = false }

        let queue = SuggestedFeed.defaults(for: language)
        let failures = await withTaskGroup(of: String?.self, returning: [String].self) { group in
            var iterator = queue.makeIterator()
            var failures: [String] = []
            for _ in 0..<Self.seedConcurrency {
                guard let next = iterator.next() else { break }
                group.addTask { await self.seed(next) }
            }
            for await failure in group {
                if let failure { failures.append(failure) }
                if let next = iterator.next() { group.addTask { await self.seed(next) } }
            }
            return failures
        }

        scheduleSave()
        updateBadge()
        if !failures.isEmpty {
            let shown = failures.prefix(Self.maxReportedFailures)
            let more = failures.count - shown.count
            lastError = "Certains flux n’ont pas pu être ajoutés :\n" + shown.joined(separator: "\n")
                + (more > 0 ? "\net \(more) autre\(more > 1 ? "s" : "")." : "")
        }
        return queue.isEmpty || failures.count < queue.count
    }

    /// - Returns: un message d'erreur si le flux n'a pas pu être ajouté ; `nil` sinon (un doublon n'est pas une erreur).
    private func seed(_ suggestion: SuggestedFeed) async -> String? {
        do {
            try await addSuggested(suggestion)
            return nil
        } catch KiosqueError.duplicate {
            return nil
        } catch {
            return "\(suggestion.title) : \(error.localizedDescription)"
        }
    }

    // MARK: Actualisation

    func start() async {
        updateBadge()
        // Premier lancement ou nouvelle version de la sélection : on ajoute les flux préinstallés
        // manquants des deux langues (la langue affichée d'abord). On ne mémorise la version que si
        // chaque langue a pu aboutir : en cas d'échec total (hors ligne, par exemple), ce sera retenté.
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: Self.didMergeLegacyFolderKey) {
            mergeLegacyActualiteFolder()
            defaults.set(true, forKey: Self.didMergeLegacyFolderKey)
        }
        if SuggestedFeed.needsDefaultsCompletion(storedVersion: defaults.integer(forKey: Self.defaultsVersionKey)) {
            organizeUnfiledFeedsByTheme()
            var allSucceeded = true
            for language in [language] + FeedLanguage.allCases.filter({ $0 != language }) {
                if await !addDefaultFeeds(language: language) { allSucceeded = false }
            }
            if allSucceeded { defaults.set(SuggestedFeed.defaultsVersion, forKey: Self.defaultsVersionKey) }
        }
        await refreshAll()
        while !Task.isCancelled {
            let minutes = UserDefaults.standard.object(forKey: "refreshMinutes") as? Int ?? 15
            if minutes <= 0 {
                try? await Task.sleep(for: .seconds(60))   // mode manuel : on ne fait rien
                continue
            }
            try? await Task.sleep(for: .seconds(minutes * 60))
            await refreshAll()
        }
    }

    func refreshAll() async {
        guard !isRefreshing, !feeds.isEmpty else { return }
        isRefreshing = true
        defer { isRefreshing = false; lastRefresh = Date() }

        let list = feeds
        let results = await withTaskGroup(of: (UUID, ParsedFeed?, String?).self,
                                          returning: [(UUID, ParsedFeed?, String?)].self) { group in
            for f in list {
                group.addTask {
                    do { return (f.id, try await FeedService.shared.load(f.url), nil) }
                    catch { return (f.id, nil, error.localizedDescription) }
                }
            }
            var collected: [(UUID, ParsedFeed?, String?)] = []
            for await r in group { collected.append(r) }
            return collected
        }
        for (id, parsed, failure) in results {
            if let parsed {
                merge(parsed, into: id)
                feedErrors[id] = nil
            } else if let failure {
                feedErrors[id] = failure
            }
        }
        prune()
        scheduleSave()
        updateBadge()
    }

    func refresh(feed id: UUID) async {
        guard let f = feed(id) else { return }
        do {
            merge(try await FeedService.shared.load(f.url), into: id)
            feedErrors[id] = nil
        } catch {
            feedErrors[id] = error.localizedDescription
        }
        scheduleSave()
        updateBadge()
    }

    private func merge(_ parsed: ParsedFeed, into feedID: UUID) {
        let existing = Set(articles.filter { $0.feedID == feedID }.map { $0.id })
        var fresh: [Article] = []
        for it in parsed.items {
            let key = it.guid ?? it.link?.absoluteString ?? it.title
            let id = "\(feedID.uuidString)|\(key)"
            guard !existing.contains(id) else { continue }
            let body = it.contentHTML ?? it.summaryHTML
            let image = it.imageURL ?? HTML.firstImage(in: it.contentHTML ?? "") ?? HTML.firstImage(in: it.summaryHTML)
            fresh.append(Article(
                id: id,
                feedID: feedID,
                title: HTML.plain(it.title),
                link: it.link,
                author: it.author,
                date: it.date ?? Date(),
                summary: HTML.summaryText(body, limit: 280),
                html: body.isEmpty ? nil : body,
                imageURL: image
            ))
        }
        guard !fresh.isEmpty else { return }
        articles.append(contentsOf: fresh)
        articles.sort { $0.date > $1.date }
    }

    /// Supprime les articles lus, anciens, ni favoris ni « à lire plus tard ».
    private func prune() {
        let days = UserDefaults.standard.object(forKey: "keepDays") as? Int ?? 30
        guard days > 0 else { return }
        let limit = Date().addingTimeInterval(-Double(days) * 86_400)
        articles.removeAll { $0.isRead && !$0.isStarred && !$0.isReadLater && $0.date < limit }
    }

    // MARK: OPML

    func exportOPML() -> Data {
        func line(_ f: Feed, _ indent: String) -> String {
            var s = "\(indent)<outline type=\"rss\" text=\"\(HTML.escape(f.title))\" title=\"\(HTML.escape(f.title))\" xmlUrl=\"\(HTML.escape(f.url.absoluteString))\""
            if let site = f.siteURL { s += " htmlUrl=\"\(HTML.escape(site.absoluteString))\"" }
            return s + "/>\n"
        }
        var x = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<opml version=\"2.0\">\n<head><title>Kiosque</title></head>\n<body>\n"
        for folder in folders {
            x += "  <outline text=\"\(HTML.escape(folder.name))\" title=\"\(HTML.escape(folder.name))\">\n"
            for f in feeds where f.folderID == folder.id { x += line(f, "    ") }
            x += "  </outline>\n"
        }
        for f in feeds where f.folderID == nil { x += line(f, "  ") }
        x += "</body>\n</opml>\n"
        return Data(x.utf8)
    }

    func importOPML(_ data: Data) async {
        let entries = OPMLParser.parse(data)
        guard !entries.isEmpty else {
            lastError = "Aucun flux trouvé dans ce fichier OPML."
            return
        }
        for e in entries where !feeds.contains(where: { $0.url == e.xmlURL }) {
            var folderID: UUID?
            if let name = e.folder {
                if folders.first(where: { $0.name == name }) == nil { folders.append(Folder(name: name)) }
                folderID = folders.first { $0.name == name }?.id
            }
            feeds.append(Feed(title: e.title.isEmpty ? (e.xmlURL.host ?? "Flux") : e.title,
                              url: e.xmlURL, siteURL: e.siteURL, folderID: folderID))
        }
        scheduleSave()
        await refreshAll()
    }
}

// MARK: - Document OPML pour l'export

struct OPMLDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.xml] }
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
