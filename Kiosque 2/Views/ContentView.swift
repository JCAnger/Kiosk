import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(LibraryStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage("displayMode") private var mode: DisplayMode = .liste
    @AppStorage("thumbnailSize") private var thumb: ThumbnailSize = .medium
    /// Colonne affichée quand l'app est repliée en une seule colonne (iPhone).
    @State private var compactColumn: NavigationSplitViewColumn = .sidebar

    var body: some View {
        @Bindable var store = store

        splitView
        .navigationTitle(store.title)
        #if os(macOS)
        .navigationSubtitle(subtitle)
        #endif
        .searchable(text: $store.searchText, placement: .toolbar, prompt: "Rechercher")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Picker("Affichage", selection: $mode) {
                    ForEach(DisplayMode.allCases) { m in
                        Label(m.label, systemImage: m.icon).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .help("Liste ou chronologie")

                Menu {
                    Picker("Vignettes", selection: $thumb) {
                        ForEach(ThumbnailSize.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Label("Vignettes", systemImage: "photo")
                }
                .help("Taille des vignettes")

                Picker("Filtre", selection: $store.filter) {
                    ForEach(ArticleFilter.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.menu)
                .help("Filtrer les articles")

                Button {
                    Task { await store.refreshAll() }
                } label: {
                    if store.isRefreshing {
                        ProgressView().controlSize(.small)
                    } else {
                        Label("Actualiser", systemImage: "arrow.clockwise")
                    }
                }
                .help("Actualiser tous les flux (⌘R)")

                Button {
                    store.markAllRead(in: store.sidebar ?? .all)
                } label: {
                    Label("Tout marquer comme lu", systemImage: "checkmark.circle")
                }
                .help("Tout marquer comme lu (⇧⌘K)")
            }
        }
        .onChange(of: store.selectedArticleID) { _, newValue in
            if let id = newValue { store.setRead(id, true) }
        }
        .onChange(of: store.sidebar) { _, _ in
            store.timelineOpen = false
            store.ensureSelection()
        }
        .onChange(of: store.articleOpenRequest) { compactColumn = .detail }
        .onAppear { store.ensureSelection() }
        .onChange(of: store.filter) { store.ensureSelection() }
        .onChange(of: store.searchText) { store.ensureSelection() }
        .onChange(of: store.articles.count) { store.ensureSelection() }
        .sheet(isPresented: $store.showAddFeed) { AddFeedSheet() }
        .sheet(isPresented: $store.showAddFolder) { AddFolderSheet() }
        .fileImporter(isPresented: $store.showImporter,
                      allowedContentTypes: [.xml, UTType(filenameExtension: "opml") ?? .xml]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            if let data = try? Data(contentsOf: url) {
                Task { await store.importOPML(data) }
            }
        }
        .fileExporter(isPresented: $store.showExporter,
                      document: OPMLDocument(data: store.exportOPML()),
                      contentType: .xml,
                      defaultFilename: "Kiosque-flux") { _ in }
        .alert("Erreur", isPresented: Binding(get: { store.lastError != nil },
                                              set: { if !$0 { store.lastError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.lastError ?? "")
        }
    }

    /// Découpage en colonnes ; extrait du `body` pour garder l'expression compilable rapidement.
    @ViewBuilder
    private var splitView: some View {
        if mode == .liste {
            NavigationSplitView(preferredCompactColumn: $compactColumn) {
                SidebarView(showArticles: { compactColumn = .content })
                    .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 320)
            } content: {
                ArticleListView()
                    .navigationSplitViewColumnWidth(min: 320, ideal: 400, max: 560)
            } detail: {
                detailColumns {
                    ReaderView(articleID: store.selectedArticleID, showResults: { compactColumn = .content })
                }
            }
        } else {
            NavigationSplitView(preferredCompactColumn: $compactColumn) {
                SidebarView(showArticles: { compactColumn = .detail })
                    .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 320)
            } detail: {
                detailColumns { ChronologieView() }
            }
        }
    }

    /// La colonne des favoris est réservée au Mac : elle n'apparaît ni sur iPhone ni sur iPad.
    private var showsFavoritesColumn: Bool {
        #if os(macOS)
        true
        #else
        false
        #endif
    }

    @ViewBuilder
    private func detailColumns<Main: View>(@ViewBuilder main: () -> Main) -> some View {
        if showsFavoritesColumn {
            HStack(spacing: 0) {
                main().frame(maxWidth: .infinity)
                favoritesColumn
            }
        } else {
            main()
        }
    }

    /// Colonne des thèmes favoris, à droite de la lecture (mode Liste) ou de la chronologie.
    private var favoritesColumn: some View {
        HStack(spacing: 0) {
            Divider()
            FavoriteThemesColumn()
                .frame(width: DS.Size.favoritesWidth)
        }
    }

    private var subtitle: String {
        let n = store.unreadCount(for: store.sidebar ?? .all)
        return n > 0 ? "\(n) non lu\(n > 1 ? "s" : "")" : "Tout est lu"
    }
}
