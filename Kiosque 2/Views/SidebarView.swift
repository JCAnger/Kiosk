import SwiftUI

enum RenameTarget: Identifiable {
    case feed(UUID)
    case folder(UUID)
    var id: String {
        switch self {
        case .feed(let id): return "feed-\(id)"
        case .folder(let id): return "folder-\(id)"
        }
    }
}

struct SidebarView: View {
    @Environment(LibraryStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Quitte la barre latérale pour afficher les articles (iPhone, où elle occupe tout l'écran).
    var showArticles: (() -> Void)?
    @State private var renaming: RenameTarget?
    /// Sur iPhone et iPad, les réglages s'ouvrent dans une feuille (sur Mac : menu Kiosque > Réglages).
    @State private var showSettings = false

    var body: some View {
        @Bindable var store = store

        List(selection: $store.sidebar) {
            Section("Bibliothèque") {
                smart(.all, "Tous les articles", "tray.full")
                smart(.favoriteThemes, "Mes thèmes favoris", "star.square")
                smart(.today, "Aujourd’hui", "sun.max")
                smart(.unread, "Non lus", "circle.inset.filled")
                smart(.starred, "Favoris", "star")
                smart(.readLater, "À lire plus tard", "clock")
            }

            if !store.themesInUse.isEmpty {
                Section("Thèmes") {
                    ForEach(store.themesInUse) { theme in
                        Label {
                            HStack(spacing: DS.Spacing.small / 2) {
                                Text(theme.label)
                                if store.isFavorite(theme) {
                                    Image(systemName: "star.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.yellow)
                                        .accessibilityLabel("Thème préféré")
                                }
                            }
                        } icon: {
                            Image(systemName: theme.icon).foregroundStyle(DS.Palette.accentGreen)
                        }
                        .badge(store.unreadCount(for: .theme(theme)))
                        .tag(SidebarItem.theme(theme))
                        .contextMenu {
                            Button(store.isFavorite(theme) ? "Retirer des thèmes préférés" : "Ajouter aux thèmes préférés") {
                                store.toggleFavorite(theme)
                            }
                            Button("Tout marquer comme lu") { store.markAllRead(in: .theme(theme)) }
                        }
                    }
                }
            }

            // Sur iPhone, la barre du haut est trop étroite : le sélecteur de mode est ici.
            if horizontalSizeClass == .compact {
                Section("Affichage") {
                    ReaderModePicker()
                }
            }

            // Pas de liste à plat de tous les flux : des centaines de lignes avec icône ralentissent
            // la barre latérale. Les flux sont rangés dans des dossiers repliés par défaut.
            if !store.shownFolders.isEmpty {
                Section("Dossiers") {
                    ForEach(store.shownFolders) { folder in
                        DisclosureGroup {
                            ForEach(store.feeds(in: folder.id)) { feedRow($0) }
                        } label: {
                            Label(folder.name, systemImage: "folder")
                                .badge(store.unreadCount(for: .folder(folder.id)))
                                .tag(SidebarItem.folder(folder.id))
                                .contextMenu {
                                    Button("Renommer…") { renaming = .folder(folder.id) }
                                    Button("Tout marquer comme lu") { store.markAllRead(in: .folder(folder.id)) }
                                    Divider()
                                    Button("Supprimer le dossier", role: .destructive) { store.deleteFolder(folder.id) }
                                }
                        }
                    }
                }
            }

            #if !os(macOS)
            Section {
                Button { showSettings = true } label: {
                    Label("Réglages", systemImage: "gearshape")
                }
            }
            #endif
        }
        #if !os(macOS)
        .sheet(isPresented: $showSettings) {
            NavigationStack {
                SettingsView()
                    .navigationTitle("Réglages")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("OK") { showSettings = false }
                        }
                    }
            }
        }
        #endif
        .toolbar {
            if DeviceKind.isPhone, let showArticles {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: showArticles) {
                        Label("Voir les articles", systemImage: "chevron.right")
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
        .background { AppBackground().overlay(.ultraThinMaterial) }
        .safeAreaInset(edge: .bottom) { footer }
        .sheet(item: $renaming) { RenameSheet(target: $0) }
    }

    private func smart(_ item: SidebarItem, _ title: String, _ icon: String) -> some View {
        let hideBadge = item == .starred || item == .readLater
        return Label {
            Text(title)
        } icon: {
            Image(systemName: icon).foregroundStyle(DS.Palette.accentBlue)
        }
            .badge(hideBadge ? 0 : store.unreadCount(for: item))
            .tag(item)
    }

    private func feedRow(_ feed: Feed) -> some View {
        Label {
            Text(feed.title).lineLimit(1)
        } icon: {
            if let problem = store.feedErrors[feed.id] {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help(problem)
            } else {
                FeedIconView(host: (feed.siteURL ?? feed.url).host())
            }
        }
        .badge(store.unreadCount(for: .feed(feed.id)))
        .tag(SidebarItem.feed(feed.id))
        .contextMenu {
            Button("Actualiser ce flux") { Task { await store.refresh(feed: feed.id) } }
            Button("Tout marquer comme lu") { store.markAllRead(in: .feed(feed.id)) }
            Divider()
            Button("Renommer…") { renaming = .feed(feed.id) }
            Menu("Thème") {
                let current = store.theme(of: feed)
                ForEach(Theme.allCases) { theme in
                    Toggle(theme.label, isOn: Binding(
                        get: { current == theme },
                        set: { _ in store.setTheme(theme, forFeed: feed.id) }
                    ))
                }
            }
            Menu("Déplacer vers") {
                Button("Aucun dossier") { store.move(feed: feed.id, to: nil) }
                ForEach(store.folders) { folder in
                    Button(folder.name) { store.move(feed: feed.id, to: folder.id) }
                }
            }
            if let site = feed.siteURL {
                Button("Ouvrir le site") { SystemActions.open(site) }
            }
            Divider()
            Button("Supprimer le flux", role: .destructive) { store.deleteFeed(feed.id) }
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Menu {
                Button("Ajouter un flux…") { store.showAddFeed = true }
                Menu("Ajouter les flux préinstallés") {
                    ForEach(FeedLanguage.allCases) { language in
                        Button("\(language.label) (\(SuggestedFeed.defaults(for: language).count))") {
                            Task { await store.addDefaultFeeds(language: language) }
                        }
                    }
                }
                Button("Nouveau dossier…") { store.showAddFolder = true }
            } label: {
                Image(systemName: "plus")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Ajouter un flux ou un dossier")

            Spacer()

            if store.isRefreshing {
                ProgressView().controlSize(.small)
                Text("Actualisation…").font(.caption).foregroundStyle(.secondary)
            } else if let date = store.lastRefresh {
                Text("Mis à jour \(date.relativeFR)").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, DS.Spacing.medium)
        .padding(.vertical, DS.Spacing.small)
        .glassSurface(cornerRadius: DS.Radius.card)
        .padding(DS.Spacing.small)
    }
}

// MARK: - Renommer

struct RenameSheet: View {
    let target: RenameTarget
    @Environment(LibraryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Renommer").font(.title3.bold())
            TextField("Nom", text: $name)
                .textFieldStyle(.roundedBorder)
                .onSubmit(save)
            HStack {
                Spacer()
                Button("Annuler", role: .cancel) { dismiss() }
                Button("Enregistrer", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 360)
        .onAppear {
            switch target {
            case .feed(let id): name = store.feed(id)?.title ?? ""
            case .folder(let id): name = store.folders.first { $0.id == id }?.name ?? ""
            }
        }
    }

    private func save() {
        let clean = name.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return }
        switch target {
        case .feed(let id): store.rename(feed: id, to: clean)
        case .folder(let id): store.rename(folder: id, to: clean)
        }
        dismiss()
    }
}
