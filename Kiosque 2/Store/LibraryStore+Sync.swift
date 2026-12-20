import Foundation

// MARK: - Synchronisation iCloud

extension LibraryStore {

    /// État local, dans les termes de la synchronisation (identiques sur tous les appareils).
    func syncSnapshot() -> SyncSnapshot {
        var snapshot = SyncSnapshot()
        let folderNames = Dictionary(folders.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })

        for folder in folders {
            snapshot.folders[SyncKey.folder(folder.name)] = SyncFolder(name: folder.name)
        }
        for feed in feeds {
            snapshot.feeds[SyncKey.feed(feed.url)] = SyncFeed(
                title: feed.title,
                url: feed.url,
                siteURL: feed.siteURL,
                folderName: feed.folderID.flatMap { folderNames[$0] },
                theme: feed.theme?.rawValue
            )
        }
        for article in articles {
            let key = SyncKey.article(id: article.id)
            snapshot.presentArticleKeys.insert(key)
            if let state = SyncArticleState(article) { snapshot.articles[key] = state }
        }
        snapshot.settings = SyncSettings(
            language: language.rawValue,
            favoriteThemes: favoriteThemes.map(\.rawValue),
            maxAgeDays: maxAgeDays
        )
        return snapshot
    }

    /// Applique à la bibliothèque les changements venus d'iCloud.
    func applySync(_ plan: SyncPlan) {
        var addedFeed = false

        // Les dossiers d'abord : les flux peuvent s'y ranger.
        for change in plan.folderChanges {
            guard let folder = change.value, localFolder(forKey: change.key) == nil else { continue }
            folders.append(Folder(name: folder.name))
        }

        for change in plan.feedChanges {
            if let remote = change.value {
                addedFeed = upsertFeed(remote, key: change.key) || addedFeed
            } else if let local = feeds.first(where: { SyncKey.feed($0.url) == change.key }) {
                deleteFeed(local.id)
            }
        }

        // Les suppressions de dossiers en dernier : leurs flux ont déjà été rangés ailleurs.
        for change in plan.folderChanges where change.value == nil {
            if let local = localFolder(forKey: change.key) { deleteFolder(local.id) }
        }

        applyArticleStates(plan.articleChanges)

        if let settings = plan.settingsChange { applySettings(settings) }

        scheduleSave()
        updateBadge()
        ensureSelection()
        // Un flux venu d'un autre appareil n'a encore aucun article.
        if addedFeed { Task { await refreshAll() } }
    }

    // MARK: - Détails

    private func localFolder(forKey key: String) -> Folder? {
        folders.first { SyncKey.folder($0.name) == key }
    }

    /// - Returns: `true` si le flux n'existait pas encore sur cet appareil.
    private func upsertFeed(_ remote: SyncFeed, key: String) -> Bool {
        let folderID = remote.folderName.flatMap { localFolder(forKey: SyncKey.folder($0))?.id }
        let theme = remote.theme.flatMap(Theme.init(rawValue:))

        if let index = feeds.firstIndex(where: { SyncKey.feed($0.url) == key }) {
            feeds[index].title = remote.title
            feeds[index].siteURL = remote.siteURL
            feeds[index].folderID = folderID
            feeds[index].theme = theme
            return false
        }
        feeds.append(Feed(title: remote.title, url: remote.url, siteURL: remote.siteURL,
                          folderID: folderID, theme: theme))
        return true
    }

    private func applyArticleStates(_ changes: [SyncChange<SyncArticleState>]) {
        guard !changes.isEmpty else { return }
        let byKey = Dictionary(changes.map { ($0.key, $0.value) }, uniquingKeysWith: { _, latest in latest })

        for index in articles.indices {
            guard let state = byKey[SyncKey.article(id: articles[index].id)] else { continue }
            articles[index].isRead = state?.isRead ?? false
            articles[index].isStarred = state?.isStarred ?? false
            articles[index].isReadLater = state?.isReadLater ?? false
            articles[index].note = state?.note ?? ""
            articles[index].tags = state?.tags ?? []
        }
    }

    private func applySettings(_ settings: SyncSettings) {
        if let remoteLanguage = FeedLanguage(rawValue: settings.language) { language = remoteLanguage }
        setFavoriteThemes(settings.favoriteThemes.compactMap(Theme.init(rawValue:)))
        if ArticleRules.maxAgeChoices.contains(settings.maxAgeDays) { maxAgeDays = settings.maxAgeDays }
    }
}

// MARK: - Conversion

extension SyncArticleState {

    /// État d'un article, ou `nil` s'il est dans l'état par défaut (rien à synchroniser).
    init?(_ article: Article) {
        let note = article.note.isEmpty ? nil : article.note
        let tags = article.tags.isEmpty ? nil : article.tags
        guard article.isRead || article.isStarred || article.isReadLater || note != nil || tags != nil else {
            return nil
        }
        self.init(isRead: article.isRead, isStarred: article.isStarred, isReadLater: article.isReadLater,
                  note: note, tags: tags)
    }
}
