import SwiftUI

/// Vue « Chronologie » : trois tailles de cartes (une, moyennes, petites)
/// + colonne de droite défilante avec une vignette sur chaque article.
struct ChronologieView: View {
    @Environment(LibraryStore.self) private var store
    @AppStorage("railThumbnail") private var railThumb: RailThumbnail = .compact
    @AppStorage("railTab") private var railTab: RailTab = .latest
    @AppStorage("openThemes") private var openThemesRaw = ""

    var body: some View {
        let items = store.visibleArticles

        HStack(spacing: 0) {
            Group {
                if store.timelineOpen, store.selectedArticleID != nil {
                    ReaderView(articleID: store.selectedArticleID)
                        .toolbar {
                            ToolbarItem(placement: .navigation) {
                                Button { store.timelineOpen = false } label: {
                                    Label("Retour", systemImage: "chevron.left")
                                }
                            }
                        }
                } else if store.feeds.isEmpty {
                    EmptyLibraryView()
                } else if items.isEmpty {
                    ContentUnavailableView("Aucun article", systemImage: "tray")
                } else {
                    cards(items)
                }
            }
            .frame(maxWidth: .infinity)

            Divider()

            rail(items)
                .frame(width: DS.Size.railWidth)
        }
    }

    private func open(_ a: Article) {
        store.selectedArticleID = a.id
        store.timelineOpen = true
    }

    private func source(_ a: Article) -> String { store.feed(a.feedID)?.title ?? "" }

    // MARK: Cartes

    private func cards(_ items: [Article]) -> some View {
        let medium = Array(items.dropFirst().prefix(6))
        let small = Array(items.dropFirst(7).prefix(40))
        let columns = [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18)]

        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "fr_FR"))).uppercased())
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(store.title).font(.largeTitle.bold())
                }

                if let hero = items.first {
                    Button { open(hero) } label: { HeroCard(article: hero, source: source(hero)) }
                        .buttonStyle(.plain)
                }

                LazyVGrid(columns: columns, spacing: 22) {
                    ForEach(medium) { a in
                        Button { open(a) } label: { MediumCard(article: a, source: source(a)) }
                            .buttonStyle(.plain)
                    }
                }

                if !small.isEmpty {
                    Text("Plus d’actualités").font(.title3.bold())
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(small) { a in
                            Button { open(a) } label: { SmallCard(article: a, source: source(a)) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    // MARK: Colonne de droite

    /// Colonne de droite : deux tailles de vignette, chaque carte affichant
    /// image, titre, résumé, source et heure.
    private func rail(_ items: [Article]) -> some View {
        VStack(spacing: 0) {
            railHeader
            // Un `List` s'appuie sur la table native de macOS : toutes les lignes sont dans la liste,
            // mais chacune n'est construite (et son image chargée) que lorsqu'elle va apparaître,
            // puis elle est recyclée en défilant.
            List {
                switch railTab {
                case .latest:
                    ForEach(items) { railRow($0) }
                case .top:
                    topContent
                case .themes:
                    themesContent
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .background(AppBackground())
    }

    /// Ligne de la colonne : la carte, sans séparateur ni fond de ligne.
    private func railRow(_ a: Article) -> some View {
        railCard(a)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(rowInsets)
    }

    private var rowInsets: EdgeInsets {
        EdgeInsets(top: DS.Spacing.small / 2, leading: DS.Spacing.small,
                   bottom: DS.Spacing.small / 2, trailing: DS.Spacing.small)
    }

    private func railCard(_ a: Article) -> some View {
        Button { open(a) } label: {
            ArticleCard(article: a,
                        feedTitle: source(a),
                        thumb: railThumb.cardThumbnail,
                        isSelected: a.id == store.selectedArticleID)
        }
        .buttonStyle(PressableStyle())
        .contextMenu { ArticleMenu(article: a) }
    }

    /// Onglet « Les plus lus » : une section par thème, ou les 10 premiers du thème choisi.
    @ViewBuilder
    private var topContent: some View {
        let sections = store.topSections
        if sections.isEmpty {
            ContentUnavailableView("Aucun article", systemImage: "flame",
                                   description: Text("Ajoutez des flux classés par thème pour voir une sélection ici."))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        } else {
            ForEach(sections) { section in
                Section {
                    ForEach(section.articles) { railRow($0) }
                } header: {
                    Label(section.theme.label, systemImage: section.theme.icon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.isHeader)
                }
            }
        }
    }

    /// Onglet « Par thème » : une ligne par thème, qu'on déplie pour voir ses derniers articles.
    /// Plusieurs thèmes peuvent être ouverts en même temps.
    @ViewBuilder
    private var themesContent: some View {
        let sections = store.latestByTheme
        if sections.isEmpty {
            ContentUnavailableView("Aucun thème", systemImage: "rectangle.stack",
                                   description: Text("Ajoutez des flux classés par thème pour les retrouver ici."))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
        } else {
            ForEach(sections) { section in
                DisclosureGroup(isExpanded: expansion(of: section.theme)) {
                    ForEach(section.articles) { railRow($0) }
                } label: {
                    Label(section.theme.label, systemImage: section.theme.icon)
                        .font(.headline)
                        .foregroundStyle(DS.Palette.accentBlue)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(rowInsets)
            }
        }
    }

    /// Les thèmes ouverts sont mémorisés d'un lancement à l'autre (liste de noms séparés par des virgules).
    private func expansion(of theme: Theme) -> Binding<Bool> {
        Binding(
            get: { openThemes.contains(theme.rawValue) },
            set: { isOpen in
                var open = openThemes
                if isOpen { open.insert(theme.rawValue) } else { open.remove(theme.rawValue) }
                openThemesRaw = open.sorted().joined(separator: ",")
            }
        )
    }

    private var openThemes: Set<String> {
        Set(openThemesRaw.split(separator: ",").map(String.init))
    }

    private var railHeader: some View {
        VStack(spacing: DS.Spacing.small) {
            Picker("Liste", selection: $railTab) {
                ForEach(RailTab.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack(spacing: DS.Spacing.small) {
                Circle().fill(DS.Palette.accentGreen).frame(width: DS.Size.unreadDot, height: DS.Size.unreadDot)
                Text(store.title).font(.headline).lineLimit(1)
                Spacer()
                Picker("Taille des vignettes", selection: $railThumb) {
                    ForEach(RailThumbnail.allCases) { size in
                        Label(size.label, systemImage: size.icon).tag(size)
                    }
                }
                .pickerStyle(.segmented)
                .labelStyle(.iconOnly)
                .labelsHidden()
                .fixedSize()
                .help("Taille des vignettes")
            }
        }
        .padding(DS.Spacing.medium)
    }
}

// MARK: - Cartes

struct HeroCard: View {
    let article: Article
    let source: String

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            ArticleImage(url: article.imageURL, pageURL: article.link).frame(height: 340)
            VStack(alignment: .leading, spacing: 6) {
                Text("À LA UNE · \(source.uppercased()) · \(article.date.relativeFR.uppercased())")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
                Text(article.title)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
            }
            .padding(16)
            .frame(maxWidth: 520, alignment: .leading)
            .background(.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(16)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .contentShape(Rectangle())
    }
}

struct MediumCard: View {
    let article: Article
    let source: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ArticleImage(url: article.imageURL, pageURL: article.link)
                .aspectRatio(16 / 10, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text("\(source) · \(article.date.relativeFR)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(article.title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(article.isRead ? .secondary : .primary)
                .multilineTextAlignment(.leading)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct SmallCard: View {
    let article: Article
    let source: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(source) · \(article.date.relativeFR)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(article.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(article.isRead ? .secondary : .primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
            }
            Spacer(minLength: 0)
            ArticleImage(url: article.imageURL, pageURL: article.link)
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
    }
}
