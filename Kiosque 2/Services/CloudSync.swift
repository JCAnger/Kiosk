import CryptoKit
import Foundation
import os

// MARK: - Données synchronisées

/// Valeur synchronisée avec sa date de modification. `value == nil` marque une suppression :
/// elle doit être gardée un temps pour que les autres appareils la voient.
nonisolated struct SyncEntry<Value: Codable & Equatable>: Codable, Equatable {
    var value: Value?
    var modified: Date

    private enum CodingKeys: String, CodingKey { case value = "v", modified = "m" }
}

/// Flux, exprimé sans identifiant propre à l'appareil : le dossier est désigné par son nom.
nonisolated struct SyncFeed: Codable, Equatable {
    var title: String
    var url: URL
    var siteURL: URL?
    var folderName: String?
    var theme: String?
}

nonisolated struct SyncFolder: Codable, Equatable {
    var name: String
}

/// État d'un article, seulement quand il diffère de l'état par défaut (non lu, sans note).
nonisolated struct SyncArticleState: Codable, Equatable {
    var isRead: Bool
    var isStarred: Bool
    var isReadLater: Bool
    var note: String?
    var tags: [String]?

    private enum CodingKeys: String, CodingKey {
        case isRead = "r", isStarred = "s", isReadLater = "l", note = "n", tags = "t"
    }

    /// `true` si l'état mérite d'être conservé plus longtemps (favori, à lire plus tard, annoté).
    var isPrecious: Bool { isStarred || isReadLater || note != nil || tags != nil }
}

nonisolated struct SyncSettings: Codable, Equatable {
    var language: String
    var favoriteThemes: [String]
    var maxAgeDays: Int
}

/// Tout ce qui est partagé entre les appareils, par clé stable.
nonisolated struct SyncState: Codable, Equatable {
    var feeds: [String: SyncEntry<SyncFeed>] = [:]
    var folders: [String: SyncEntry<SyncFolder>] = [:]
    var articles: [String: SyncEntry<SyncArticleState>] = [:]
    /// Une seule entrée, sous la clé `SyncKey.settings`.
    var settings: [String: SyncEntry<SyncSettings>] = [:]
}

/// Vue de la bibliothèque locale, dans les mêmes termes que `SyncState` mais sans dates.
nonisolated struct SyncSnapshot {
    var feeds: [String: SyncFeed] = [:]
    var folders: [String: SyncFolder] = [:]
    /// Seuls les articles qui ne sont pas dans l'état par défaut.
    var articles: [String: SyncArticleState] = [:]
    /// Clés de tous les articles présents sur l'appareil, y compris ceux dans l'état par défaut.
    var presentArticleKeys: Set<String> = []
    var settings: SyncSettings?
}

// MARK: - Clés

nonisolated enum SyncKey {
    static let settings = "main"

    static func feed(_ url: URL) -> String { url.absoluteString }

    static func folder(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespaces).lowercased()
    }

    /// Clé d'article identique sur tous les appareils : l'identifiant local commence par l'identifiant
    /// du flux, propre à chaque appareil, on ne garde donc que la suite (guid ou lien), abrégée.
    static func article(id: String) -> String {
        let stable = id.split(separator: "|", maxSplits: 1).dropFirst().first.map(String.init) ?? id
        let digest = SHA256.hash(data: Data(stable.utf8))
        return Data(digest.prefix(9)).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
    }
}

// MARK: - Fusion

nonisolated struct SyncChange<Value> {
    let key: String
    /// Nouvelle valeur locale ; `nil` pour une suppression.
    let value: Value?
}

/// Ce qu'il faut faire à la suite d'une synchronisation.
nonisolated struct SyncPlan {
    /// État à publier dans iCloud.
    var merged: SyncState
    /// Dernier état connu et appliqué localement, à mémoriser pour la prochaine fois.
    var newBase: SyncState
    var feedChanges: [SyncChange<SyncFeed>] = []
    var folderChanges: [SyncChange<SyncFolder>] = []
    var articleChanges: [SyncChange<SyncArticleState>] = []
    var settingsChange: SyncSettings?

    var hasLocalChanges: Bool {
        !feedChanges.isEmpty || !folderChanges.isEmpty || !articleChanges.isEmpty || settingsChange != nil
    }
}

/// Fusion à trois voies : état de base (dernière synchronisation), état local et état distant.
///
/// - Ce qui n'a pas changé localement prend la valeur distante.
/// - Ce qui a changé localement seulement est publié avec la date du jour.
/// - Ce qui a changé des deux côtés : la modification la plus récente gagne.
nonisolated enum SyncMerge {

    /// Durée de conservation d'une suppression, pour que les appareils rarement ouverts la reçoivent.
    static let tombstoneLifetime: TimeInterval = 60 * 86_400
    /// Place maximale des états d'articles : tout iCloud n'offre qu'environ 1 Mo pour l'ensemble.
    static let articleBudgetBytes = 600_000

    /// - Parameters:
    ///   - snapshot: état local courant.
    ///   - base: état de la dernière synchronisation ; `nil` à la toute première.
    ///   - remote: état lu dans iCloud.
    ///   - now: date de modification donnée aux changements locaux.
    static func plan(snapshot: SyncSnapshot, base: SyncState?, remote: SyncState, now: Date) -> SyncPlan {
        // À la première synchronisation, rien de local n'est prioritaire : ce qui existe déjà
        // dans iCloud l'emporte (par exemple une suppression faite sur un autre appareil).
        let first = base == nil
        let known = base ?? SyncState()

        let settingsLocal = snapshot.settings.map { [SyncKey.settings: $0] } ?? [:]
        let isPresent: (String) -> Bool = { snapshot.presentArticleKeys.contains($0) }

        var merged = SyncState(
            feeds: merge(base: known.feeds, local: snapshot.feeds, remote: remote.feeds, now: now, first: first),
            folders: merge(base: known.folders, local: snapshot.folders, remote: remote.folders, now: now, first: first),
            articles: merge(base: known.articles, local: snapshot.articles, remote: remote.articles,
                            now: now, first: first, tracked: isPresent),
            settings: merge(base: known.settings, local: settingsLocal, remote: remote.settings, now: now, first: first)
        )
        merged = merged.trimmed(now: now)

        let feeds = settle(merged: merged.feeds, base: known.feeds, local: snapshot.feeds)
        let folders = settle(merged: merged.folders, base: known.folders, local: snapshot.folders)
        let articles = settle(merged: merged.articles, base: known.articles, local: snapshot.articles, tracked: isPresent)
        let settings = settle(merged: merged.settings, base: known.settings, local: settingsLocal)

        return SyncPlan(
            merged: merged,
            newBase: SyncState(feeds: feeds.base, folders: folders.base, articles: articles.base, settings: settings.base),
            feedChanges: feeds.changes,
            folderChanges: folders.changes,
            articleChanges: articles.changes,
            settingsChange: settings.changes.first?.value
        )
    }

    /// - Parameter tracked: `false` pour une clé sans équivalent local (article absent de l'appareil) :
    ///   le local n'a alors pas d'avis, on garde la valeur distante.
    static func merge<V: Codable & Equatable>(
        base: [String: SyncEntry<V>],
        local: [String: V],
        remote: [String: SyncEntry<V>],
        now: Date,
        first: Bool,
        tracked: (String) -> Bool = { _ in true }
    ) -> [String: SyncEntry<V>] {
        let stamp = first ? Date.distantPast : now
        var result: [String: SyncEntry<V>] = [:]

        for key in Set(base.keys).union(local.keys).union(remote.keys) {
            let known = base[key], theirs = remote[key], mine = local[key]
            let changedHere = tracked(key) && mine != known?.value

            guard changedHere else {
                if let entry = theirs ?? known { result[key] = entry }
                continue
            }
            if theirs != known, let theirs, theirs.modified > stamp {
                result[key] = theirs
            } else {
                result[key] = SyncEntry(value: mine, modified: stamp)
            }
        }
        return result
    }

    /// Calcule le nouvel état de base et les modifications à appliquer à la bibliothèque locale.
    static func settle<V: Codable & Equatable>(
        merged: [String: SyncEntry<V>],
        base: [String: SyncEntry<V>],
        local: [String: V],
        tracked: (String) -> Bool = { _ in true }
    ) -> (base: [String: SyncEntry<V>], changes: [SyncChange<V>]) {
        var newBase = base
        var changes: [SyncChange<V>] = []

        for key in Set(merged.keys).union(base.keys).union(local.keys) where tracked(key) {
            guard let entry = merged[key] else {
                // Absent de l'état fusionné (état trop volumineux, écarté) : on ne touche pas au local.
                newBase[key] = nil
                continue
            }
            newBase[key] = entry
            if entry.value != local[key] { changes.append(SyncChange(key: key, value: entry.value)) }
        }
        return (newBase, changes)
    }
}

// MARK: - Taille

nonisolated extension SyncState {

    /// Retire les suppressions trop anciennes, puis les états d'articles les plus anciens
    /// (les moins précieux d'abord) tant que leur taille dépasse le budget.
    func trimmed(now: Date, articleBudget: Int = SyncMerge.articleBudgetBytes) -> SyncState {
        var state = self
        let limit = now.addingTimeInterval(-SyncMerge.tombstoneLifetime)
        state.feeds = state.feeds.filter { $0.value.value != nil || $0.value.modified > limit }
        state.folders = state.folders.filter { $0.value.value != nil || $0.value.modified > limit }
        state.articles = state.articles.filter { $0.value.value != nil || $0.value.modified > limit }

        while let size = try? SyncCoding.encode(state.articles).count, size > articleBudget, !state.articles.isEmpty {
            let oldestFirst = state.articles.sorted { lhs, rhs in
                let (l, r) = (lhs.value.value?.isPrecious ?? false, rhs.value.value?.isPrecious ?? false)
                return l == r ? lhs.value.modified < rhs.value.modified : !l
            }
            let dropCount = max(1, oldestFirst.count / 10)
            for (key, _) in oldestFirst.prefix(dropCount) { state.articles[key] = nil }
        }
        return state
    }
}

// MARK: - Encodage

nonisolated enum SyncCoding {
    /// Encodage stable (clés triées) : deux états identiques donnent les mêmes octets,
    /// ce qui évite de republier inutilement.
    static func encode<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }

    static func decode<T: Decodable>(_ type: T.Type, from data: Data?) -> T? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}

// MARK: - Stockage iCloud

/// Ce que le service attend d'iCloud : un petit stockage clé-valeur (1 Mo au total).
protocol CloudKeyValueStore: AnyObject {
    /// `false` si aucun compte iCloud n'est connecté sur l'appareil.
    var isAvailable: Bool { get }
    func data(forKey key: String) -> Data?
    func set(_ data: Data, forKey key: String)
    func synchronize()
}

final class ICloudKeyValueStore: CloudKeyValueStore {
    private let store = NSUbiquitousKeyValueStore.default

    var isAvailable: Bool { FileManager.default.ubiquityIdentityToken != nil }
    func data(forKey key: String) -> Data? { store.data(forKey: key) }
    func set(_ data: Data, forKey key: String) { store.set(data, forKey: key) }
    func synchronize() { store.synchronize() }
}

// MARK: - Service

/// Orchestre la synchronisation : lit iCloud, fusionne avec la bibliothèque locale, applique le résultat
/// puis publie. La lecture et l'application de la bibliothèque sont fournies par le store.
@MainActor
final class CloudSyncService {

    /// Réglage « Synchroniser avec iCloud » (activé par défaut).
    static let enabledKey = "iCloudSync"
    private static let debounce: Duration = .seconds(2)

    private enum Key {
        static let feeds = "sync.feeds"
        static let folders = "sync.folders"
        static let articles = "sync.articles"
        static let settings = "sync.settings"
    }

    private let cloud: CloudKeyValueStore
    private let baseURL: URL
    private let readSnapshot: () -> SyncSnapshot
    private let apply: (SyncPlan) -> Void
    private let onSynced: (Date) -> Void
    private let logger = Logger(subsystem: "Kiosque", category: "CloudSync")

    private var pending: Task<Void, Never>?
    private var observer: Task<Void, Never>?
    private var isSyncing = false

    /// - Parameters:
    ///   - baseURL: fichier où mémoriser l'état de la dernière synchronisation.
    ///   - readSnapshot: état local courant.
    ///   - apply: applique les changements venus d'iCloud à la bibliothèque locale.
    ///   - onSynced: appelé avec la date de chaque synchronisation réussie.
    init(cloud: CloudKeyValueStore,
         baseURL: URL,
         readSnapshot: @escaping () -> SyncSnapshot,
         apply: @escaping (SyncPlan) -> Void,
         onSynced: @escaping (Date) -> Void = { _ in }) {
        self.cloud = cloud
        self.baseURL = baseURL
        self.readSnapshot = readSnapshot
        self.apply = apply
        self.onSynced = onSynced
    }

    var isEnabled: Bool {
        UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true
    }

    /// Écoute les changements venus des autres appareils et fait une première synchronisation.
    func start() {
        guard observer == nil else { return }
        observer = Task { [weak self] in
            let changes = NotificationCenter.default.notifications(named: NSUbiquitousKeyValueStore.didChangeExternallyNotification)
            for await _ in changes {
                await self?.syncNow()
            }
        }
        Task { await syncNow() }
    }

    /// Demande une synchronisation après une courte attente, pour regrouper les modifications rapprochées.
    func scheduleSync() {
        guard isEnabled else { return }
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: Self.debounce)
            guard !Task.isCancelled else { return }
            await self?.syncNow()
        }
    }

    func syncNow(now: Date = Date()) async {
        guard isEnabled, cloud.isAvailable, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        cloud.synchronize()
        let remote = loadRemote()
        let base = SyncCoding.decode(SyncState.self, from: try? Data(contentsOf: baseURL))
        let plan = SyncMerge.plan(snapshot: readSnapshot(), base: base, remote: remote, now: now)

        if plan.hasLocalChanges { apply(plan) }
        if let data = try? SyncCoding.encode(plan.newBase) { try? data.write(to: baseURL, options: .atomic) }
        publish(plan.merged, replacing: remote)
        cloud.synchronize()
        onSynced(now)
    }

    // MARK: - Détails

    private func loadRemote() -> SyncState {
        SyncState(
            feeds: SyncCoding.decode([String: SyncEntry<SyncFeed>].self, from: cloud.data(forKey: Key.feeds)) ?? [:],
            folders: SyncCoding.decode([String: SyncEntry<SyncFolder>].self, from: cloud.data(forKey: Key.folders)) ?? [:],
            articles: SyncCoding.decode([String: SyncEntry<SyncArticleState>].self, from: cloud.data(forKey: Key.articles)) ?? [:],
            settings: SyncCoding.decode([String: SyncEntry<SyncSettings>].self, from: cloud.data(forKey: Key.settings)) ?? [:]
        )
    }

    /// Publie seulement ce qui a changé par rapport à ce qu'iCloud contient déjà.
    private func publish(_ state: SyncState, replacing remote: SyncState) {
        write(state.feeds, replacing: remote.feeds, key: Key.feeds)
        write(state.folders, replacing: remote.folders, key: Key.folders)
        write(state.articles, replacing: remote.articles, key: Key.articles)
        write(state.settings, replacing: remote.settings, key: Key.settings)
    }

    private func write<V: Codable & Equatable>(_ value: [String: SyncEntry<V>],
                                              replacing old: [String: SyncEntry<V>],
                                              key: String) {
        guard value != old else { return }
        do {
            cloud.set(try SyncCoding.encode(value), forKey: key)
        } catch {
            logger.error("Publication impossible (\(key, privacy: .public)) : \(error.localizedDescription, privacy: .public)")
        }
    }
}
