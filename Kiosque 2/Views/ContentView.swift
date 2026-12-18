import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(LibraryStore.self) private var store
    @AppStorage("displayMode") private var mode: DisplayMode = .liste
    @AppStorage("thumbnailSize") private var thumb: ThumbnailSize = .medium

    var body: some View {
        @Bindable var store = store

        Group {
            if mode == .liste {
                NavigationSplitView {
                    SidebarView()
                        .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 320)
                } content: {
                    ArticleListView()
                        .navigationSplitViewColumnWidth(min: 320, ideal: 400, max: 560)
                } detail: {
                    HStack(spacing: 0) {
                        ReaderView(articleID: store.selectedArticleID)
                            .frame(maxWidth: .infinity)
                        favoritesColumn
                    }
                }
            } else {
                NavigationSplitView {
                    SidebarView()
                        .navigationSplitViewColumnWidth(min: 200, ideal: 240, max: 320)
                } detail: {
                    HStack(spacing: 0) {
                        ChronologieView()
                            .frame(maxWidth: .infinity)
                        favoritesColumn
                    }
                }
            }
        }
        .navigationTitle(store.title)
        .navigationSubtitle(subtitle)
        .searchable(text: $store.searchText, placement: .toolbar, prompt: "Rechercher")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Picker("Langue", selection: $store.language) {
                    ForEach(FeedLanguage.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .help("Flux français ou flux anglais")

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
