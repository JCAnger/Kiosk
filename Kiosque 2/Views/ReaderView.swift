import SwiftUI
import WebKit

struct ReaderView: View {
    let articleID: String?
    /// Retour à la liste des résultats quand l'app est repliée en une seule colonne (iPhone).
    var showResults: (() -> Void)?

    @Environment(LibraryStore.self) private var store
    @Environment(SpeechReader.self) private var speech
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage("readerFont") private var font: ReaderFont = .system
    @AppStorage("readerSize") private var size: Double = 18
    @AppStorage("readerLine") private var lineHeight: Double = 1.6
    @AppStorage("autoFullText") private var autoFullText = true

    /// Partagé avec `ReaderModePicker`, qui peut se trouver dans la barre latérale.
    @AppStorage("readerMode") private var mode: ReaderMode = .lecture
    @State private var loadingFull = false
    @State private var showInspector = false
    /// Mis à jour d'après la taille de la zone : largeur supérieure à la hauteur = paysage.
    @State private var isLandscape = false
    /// Image de partage de la page, utilisée quand le flux ne donne pas de photo.
    @State private var pageImageURL: URL?

    var body: some View {
        Group {
            if let a = store.article(articleID) {
                content(a)
                    .task(id: a.id) { await loadFullTextIfNeeded(a.id) }
                    .task(id: a.id) { await loadPageImageIfNeeded(a) }
            } else {
                ContentUnavailableView("Aucun article sélectionné",
                                       systemImage: "newspaper",
                                       description: Text("Choisissez un article dans la liste."))
            }
        }
        .inspector(isPresented: $showInspector) {
            if let a = store.article(articleID) {
                InspectorView(articleID: a.id)
                    .inspectorColumnWidth(min: 240, ideal: 280, max: 360)
            }
        }
        // Le bouton « Résultats » remplace le bouton Retour du système, que les nombreux boutons
        // de la barre d'outils peuvent masquer sur iPhone.
        .navigationBarBackButtonHidden(isCompact && showResults != nil)
        // Changer d'article arrête la lecture de l'ancien.
        .onChange(of: articleID) { speech.stop() }
        .toolbar { toolbarContent }
    }

    private func content(_ a: Article) -> some View {
        VStack(spacing: 0) {
            reader(a)
            RelatedArticlesStrip(articles: visibleRelated(to: a))
        }
        .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { isLandscape = $0 }
    }

    /// Sur Mac, toutes les actus proches ; sur iPhone et iPad, 3 en portrait et 4 en paysage.
    private func visibleRelated(to a: Article) -> [Article] {
        let related = store.relatedArticles(to: a)
        #if os(macOS)
        return related
        #else
        let limit = isLandscape ? TopArticles.relatedCountLandscape : TopArticles.relatedCountPortrait
        return Array(related.prefix(limit))
        #endif
    }

    @ViewBuilder
    private func reader(_ a: Article) -> some View {
        ZStack(alignment: .top) {
            switch mode {
            case .lecture:
                WebView(source: .html(
                    ReaderHTML.build(article: a,
                                     source: store.feed(a.feedID)?.title ?? "",
                                     font: font, size: size, lineHeight: lineHeight,
                                     fallbackImageURL: pageImageURL),
                    a.link))
            case .web:
                if let link = a.link {
                    WebView(source: .url(link))
                } else {
                    ContentUnavailableView("Pas d’adresse pour cet article", systemImage: "link.badge.plus")
                }
            }
            if loadingFull && mode == .lecture {
                ProgressView("Chargement du texte intégral…")
                    .padding(10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 12)
            }
        }
    }

    private var isCompact: Bool { horizontalSizeClass == .compact }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if isCompact, let showResults {
            ToolbarItem(placement: .navigation) {
                Button(action: showResults) {
                    Label("Résultats", systemImage: "chevron.backward")
                }
            }
        }

        // Sur iPhone (largeur compacte), le sélecteur Lecture / Web est dans la barre latérale.
        if !isCompact {
            ToolbarItem(placement: .primaryAction) {
                if store.article(articleID) != nil { ReaderModePicker() }
            }
        }

        ToolbarItemGroup(placement: .primaryAction) {
            if let a = store.article(articleID) {
                Button { store.toggleStar(a.id) } label: {
                    Label("Favori", systemImage: a.isStarred ? "star.fill" : "star")
                }
                .help("Favori (⌘D)")

                speechButtons(for: a)

                Button { store.toggleReadLater(a.id) } label: {
                    Label("À lire plus tard", systemImage: a.isReadLater ? "clock.fill" : "clock")
                }
                .help("À lire plus tard (⇧⌘L)")

                if let link = a.link {
                    ShareLink(item: link) { Label("Partager", systemImage: "square.and.arrow.up") }
                    Button { SystemActions.open(link) } label: {
                        Label("Ouvrir dans le navigateur", systemImage: "safari")
                    }
                    .help("Ouvrir dans le navigateur (⌘O)")
                }

                Button { showInspector.toggle() } label: {
                    Label("Inspecteur", systemImage: "sidebar.trailing")
                }
                .help("Notes, mots-clés et informations")
            }
        }
    }

    // MARK: Lecture à voix haute

    /// Bouton lecture / pause / reprise, et bouton d'arrêt tant qu'une lecture est en cours.
    @ViewBuilder
    private func speechButtons(for article: Article) -> some View {
        let isActive = speech.activeArticleID == article.id
        let isSpeaking = speech.state == .speaking(articleID: article.id)

        Button {
            speech.toggle(article, fallbackLanguage: store.language == .english ? "en" : "fr")
        } label: {
            if isSpeaking {
                Label("Pause", systemImage: "pause.fill")
            } else if isActive {
                Label("Reprendre la lecture", systemImage: "play.fill")
            } else {
                Label("Lire à voix haute", systemImage: "speaker.wave.2")
            }
        }
        .help("Lire l’article à voix haute")

        if isActive {
            Button { speech.stop() } label: {
                Label("Arrêter la lecture", systemImage: "stop.fill")
            }
        }
    }

    /// Comme pour les listes : sans photo dans le flux, on cherche l'image de partage de la page.
    private func loadPageImageIfNeeded(_ article: Article) async {
        pageImageURL = nil
        guard article.imageURL == nil, let link = article.link else { return }
        let url = await ArticleImageService.shared.sharedImageURL(onPage: link)
        guard !Task.isCancelled else { return }
        pageImageURL = url
    }

    /// Mode « Lecture » automatique : si le flux ne contient qu'un extrait, on va chercher le texte complet.
    private func loadFullTextIfNeeded(_ id: String) async {
        guard autoFullText, let a = store.article(id), !a.fullTextFetched, let link = a.link else { return }
        let currentLength = HTML.plain(a.html ?? "").count
        guard currentLength < 1500 else { return }

        loadingFull = true
        defer { loadingFull = false }
        let html = await FeedService.shared.readable(link)
        store.update(id) {
            if let html { $0.html = html }
            $0.fullTextFetched = true
        }
    }
}

// MARK: - Sélecteur Lecture / Page web

struct ReaderModePicker: View {
    @AppStorage("readerMode") private var mode: ReaderMode = .lecture

    var body: some View {
        Picker("Mode", selection: $mode) {
            ForEach(ReaderMode.allCases) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)
    }
}

// MARK: - Actus proches

/// Bandeau sous l'article : trois vignettes d'actus récentes du même thème.
struct RelatedArticlesStrip: View {
    let articles: [Article]
    @Environment(LibraryStore.self) private var store
    /// Flux en attente de confirmation de suppression.
    @State private var feedToDelete: Feed?

    var body: some View {
        if !articles.isEmpty {
            VStack(alignment: .leading, spacing: DS.Spacing.small) {
                Text("Dans le même thème")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                HStack(alignment: .top, spacing: DS.Spacing.small) {
                    ForEach(articles) { tile($0) }
                }
            }
            .padding(DS.Spacing.medium)
            .background(.ultraThinMaterial)
            .confirmationDialog("Supprimer ce flux ?",
                                isPresented: Binding(get: { feedToDelete != nil },
                                                     set: { if !$0 { feedToDelete = nil } }),
                                presenting: feedToDelete) { feed in
                Button("Supprimer « \(feed.title) »", role: .destructive) { store.deleteFeed(feed.id) }
            } message: { _ in
                Text("Le flux et ses articles seront retirés du fil. Les articles marqués en favori sont conservés.")
            }
        }
    }

    private func tile(_ article: Article) -> some View {
        Button { store.selectedArticleID = article.id } label: {
            VStack(alignment: .leading, spacing: DS.Spacing.small / 2) {
                // Photo rectangulaire en haut : un `Color` sert de cadre, l'image le remplit en recadrant.
                Color.clear
                    .aspectRatio(DS.Size.relatedImageAspectRatio, contentMode: .fit)
                    .overlay {
                        ArticleImage(url: article.imageURL, pageURL: article.link,
                                     minPixelWidth: DS.Size.relatedImageMinPixelWidth)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.button, style: .continuous))
                // Titre en gras et sur plus de lignes, pour rester lisible dans une vignette étroite.
                Text(article.title)
                    .font(.headline)
                    .foregroundStyle(article.isRead ? .secondary : .primary)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                HStack(spacing: DS.Spacing.small / 2) {
                    if !article.isRead {
                        Circle().fill(DS.Palette.accentBlue).frame(width: DS.Size.unreadDot, height: DS.Size.unreadDot)
                    }
                    Text(store.feed(article.feedID)?.title ?? "").lineLimit(1)
                    Spacer(minLength: 0)
                    Text(article.date.relativeFR)
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(article.title)
        .contextMenu {
            ArticleMenu(article: article)
            if let feed = store.feed(article.feedID) {
                Divider()
                Button("Supprimer le flux « \(feed.title) »", role: .destructive) { feedToDelete = feed }
            }
        }
    }
}

// MARK: - Inspecteur (notes, mots-clés, infos)

struct InspectorView: View {
    let articleID: String
    @Environment(LibraryStore.self) private var store

    var body: some View {
        let a = store.article(articleID)

        Form {
            Section("Informations") {
                LabeledContent("Source", value: a.flatMap { store.feed($0.feedID)?.title } ?? "—")
                LabeledContent("Date", value: a?.date.formatted(date: .abbreviated, time: .shortened) ?? "—")
                if let author = a?.author, !author.contains("@") { LabeledContent("Auteur", value: author) }
            }
            Section("Mots-clés (séparés par des virgules)") {
                TextField("ex. économie, à relire", text: Binding(
                    get: { (store.article(articleID)?.tags ?? []).joined(separator: ", ") },
                    set: { value in
                        let tags = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                        store.update(articleID) { $0.tags = tags }
                    }))
            }
            Section("Note") {
                TextEditor(text: Binding(
                    get: { store.article(articleID)?.note ?? "" },
                    set: { value in store.update(articleID) { $0.note = value } }))
                    .frame(minHeight: 160)
                    .font(.body)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - WKWebView

#if canImport(AppKit)
typealias PlatformViewRepresentable = NSViewRepresentable
#else
typealias PlatformViewRepresentable = UIViewRepresentable
#endif

struct WebView: PlatformViewRepresentable {
    enum Source: Equatable {
        case html(String, URL?)
        case url(URL)
    }

    let source: Source

    func makeCoordinator() -> Coordinator { Coordinator() }

    private func makeWebView(context: Context) -> WKWebView {
        let view = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        view.navigationDelegate = context.coordinator
        #if canImport(AppKit)
        view.setValue(false, forKey: "drawsBackground")
        #else
        // Fond transparent pour laisser voir le fond de l'application.
        view.isOpaque = false
        view.backgroundColor = .clear
        #endif
        return view
    }

    private func update(_ view: WKWebView, context: Context) {
        if case .html = source { context.coordinator.isHTML = true } else { context.coordinator.isHTML = false }
        guard context.coordinator.current != source else { return }
        context.coordinator.current = source
        switch source {
        case .html(let html, let base): view.loadHTMLString(html, baseURL: base)
        case .url(let url): view.load(URLRequest(url: url))
        }
    }

    #if canImport(AppKit)
    func makeNSView(context: Context) -> WKWebView { makeWebView(context: context) }
    func updateNSView(_ view: WKWebView, context: Context) { update(view, context: context) }
    #else
    func makeUIView(context: Context) -> WKWebView { makeWebView(context: context) }
    func updateUIView(_ view: WKWebView, context: Context) { update(view, context: context) }
    #endif

    final class Coordinator: NSObject, WKNavigationDelegate {
        var current: Source?
        var isHTML = false

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            // En mode Lecture, un clic sur un lien s'ouvre dans le navigateur par défaut.
            if isHTML, navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
                SystemActions.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}
