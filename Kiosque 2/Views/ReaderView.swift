import SwiftUI
import WebKit

struct ReaderView: View {
    let articleID: String?

    @Environment(LibraryStore.self) private var store
    @AppStorage("readerFont") private var font: ReaderFont = .system
    @AppStorage("readerSize") private var size: Double = 18
    @AppStorage("readerLine") private var lineHeight: Double = 1.6
    @AppStorage("autoFullText") private var autoFullText = true

    @State private var mode: ReaderMode = .lecture
    @State private var loadingFull = false
    @State private var showInspector = false

    var body: some View {
        Group {
            if let a = store.article(articleID) {
                content(a)
                    .task(id: a.id) { await loadFullTextIfNeeded(a.id) }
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
        .toolbar { toolbarContent }
    }

    @ViewBuilder
    private func content(_ a: Article) -> some View {
        ZStack(alignment: .top) {
            switch mode {
            case .lecture:
                WebView(source: .html(
                    ReaderHTML.build(article: a,
                                     source: store.feed(a.feedID)?.title ?? "",
                                     font: font, size: size, lineHeight: lineHeight),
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

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItemGroup(placement: .primaryAction) {
            if let a = store.article(articleID) {
                Picker("Mode", selection: $mode) {
                    ForEach(ReaderMode.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)

                Button { store.toggleStar(a.id) } label: {
                    Label("Favori", systemImage: a.isStarred ? "star.fill" : "star")
                }
                .help("Favori (⌘D)")

                Button { store.toggleReadLater(a.id) } label: {
                    Label("À lire plus tard", systemImage: a.isReadLater ? "clock.fill" : "clock")
                }
                .help("À lire plus tard (⇧⌘L)")

                if let link = a.link {
                    ShareLink(item: link) { Label("Partager", systemImage: "square.and.arrow.up") }
                    Button { NSWorkspace.shared.open(link) } label: {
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

struct WebView: NSViewRepresentable {
    enum Source: Equatable {
        case html(String, URL?)
        case url(URL)
    }

    let source: Source

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let view = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        view.navigationDelegate = context.coordinator
        view.setValue(false, forKey: "drawsBackground")
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {
        if case .html = source { context.coordinator.isHTML = true } else { context.coordinator.isHTML = false }
        guard context.coordinator.current != source else { return }
        context.coordinator.current = source
        switch source {
        case .html(let html, let base): view.loadHTMLString(html, baseURL: base)
        case .url(let url): view.load(URLRequest(url: url))
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var current: Source?
        var isHTML = false

        func webView(_ webView: WKWebView,
                     decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            // En mode Lecture, un clic sur un lien s'ouvre dans le navigateur par défaut.
            if isHTML, navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url {
                NSWorkspace.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}
