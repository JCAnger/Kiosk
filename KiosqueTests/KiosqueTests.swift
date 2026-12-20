//
//  KiosqueTests.swift
//  KiosqueTests
//
//  Created by JC on 18/12/2026.
//

import Foundation
import Testing
@testable import Kiosque

struct DefaultSelectionTests {

    @Test func selectsFirstArticleWhenNothingIsSelected() {
        #expect(DefaultSelection.resolve(current: nil, visibleIDs: ["a", "b", "c"]) == "a")
    }

    @Test func keepsCurrentSelectionWhileItIsStillVisible() {
        #expect(DefaultSelection.resolve(current: "b", visibleIDs: ["a", "b", "c"]) == "b")
    }

    @Test func fallsBackToFirstArticleWhenSelectionDisappears() {
        #expect(DefaultSelection.resolve(current: "z", visibleIDs: ["a", "b"]) == "a")
    }

    @Test func selectsNothingWhenTheListIsEmpty() {
        #expect(DefaultSelection.resolve(current: "a", visibleIDs: []) == nil)
        #expect(DefaultSelection.resolve(current: nil, visibleIDs: []) == nil)
    }
}

struct DefaultFeedsCompletionTests {

    @Test func completesWhenNoVersionWasEverStored() {
        #expect(SuggestedFeed.needsDefaultsCompletion(storedVersion: 0))
    }

    @Test func completesWhenStoredVersionIsOlder() {
        #expect(SuggestedFeed.needsDefaultsCompletion(storedVersion: SuggestedFeed.defaultsVersion - 1))
    }

    @Test func doesNothingWhenVersionIsUpToDate() {
        #expect(!SuggestedFeed.needsDefaultsCompletion(storedVersion: SuggestedFeed.defaultsVersion))
    }
}

struct ReaderFontTests {

    private let nonApple = ["Helvetica", "Georgia", "Iowan", "Menlo", "Times", "Arial"]

    @Test func readerFontsOnlyReferenceAppleFamilies() {
        for font in ReaderFont.allCases {
            for name in nonApple {
                #expect(!font.css.contains(name), "\(font.label) cite \(name)")
            }
        }
    }

    @Test func serifReaderFontUsesTheSystemSerifKeyword() {
        #expect(ReaderFont.serif.css.hasPrefix("ui-serif"))
    }
}

struct RailThumbnailTests {

    @Test func railOffersExactlyTwoSizes() {
        #expect(RailThumbnail.allCases.count == 2)
    }

    @Test func compactUsesMediumThumbnailAndLargeUsesLargeThumbnail() {
        #expect(RailThumbnail.compact.cardThumbnail == .medium)
        #expect(RailThumbnail.large.cardThumbnail == .large)
    }

    @Test func largeThumbnailIsASquareBiggerThanMedium() {
        #expect(ThumbnailSize.large.side > ThumbnailSize.medium.side)
    }
}

struct ArticleRulesTests {

    private let feedA = UUID()
    private let feedB = UUID()

    private func article(_ id: String, feed: UUID, link: String?, date: Date = Date(),
                         read: Bool = false, starred: Bool = false, readLater: Bool = false) -> Article {
        Article(id: id, feedID: feed, title: id, link: link.flatMap(URL.init(string:)), author: nil,
                date: date, summary: "", html: nil, imageURL: nil,
                isRead: read, isStarred: starred, isReadLater: readLater)
    }

    // MARK: Date maximale

    @Test func articleOlderThanTheLimitIsExpired() {
        let now = Date()
        let cutoff = ArticleRules.cutoff(maxAgeDays: 7, now: now)
        let old = article("old", feed: feedA, link: nil, date: now.addingTimeInterval(-8 * 86_400))
        let recent = article("recent", feed: feedA, link: nil, date: now.addingTimeInterval(-6 * 86_400))
        #expect(ArticleRules.isExpired(old, cutoff: cutoff))
        #expect(!ArticleRules.isExpired(recent, cutoff: cutoff))
    }

    @Test func starredAndReadLaterArticlesNeverExpire() {
        let now = Date()
        let cutoff = ArticleRules.cutoff(maxAgeDays: 2, now: now)
        let longAgo = now.addingTimeInterval(-90 * 86_400)
        #expect(!ArticleRules.isExpired(article("s", feed: feedA, link: nil, date: longAgo, starred: true), cutoff: cutoff))
        #expect(!ArticleRules.isExpired(article("l", feed: feedA, link: nil, date: longAgo, readLater: true), cutoff: cutoff))
    }

    @Test func readUnreadStateDoesNotProtectAnOldArticle() {
        let now = Date()
        let cutoff = ArticleRules.cutoff(maxAgeDays: 2, now: now)
        let unreadOld = article("u", feed: feedA, link: nil, date: now.addingTimeInterval(-5 * 86_400), read: false)
        #expect(ArticleRules.isExpired(unreadOld, cutoff: cutoff))
    }

    // MARK: Clé de doublon

    private func key(_ string: String) -> String {
        guard let url = URL(string: string) else { return "" }
        return ArticleRules.duplicateKey(for: url)
    }

    @Test func keyIgnoresSchemeWwwFragmentAndTrailingSlash() {
        let base = key("https://lemonde.fr/politique/article/2026/12/18/titre.html")
        #expect(key("http://www.lemonde.fr/politique/article/2026/12/18/titre.html/") == base)
        #expect(key("https://www.lemonde.fr/politique/article/2026/12/18/titre.html#xtor") == base)
    }

    @Test func keyIgnoresTrackingParametersButKeepsOthers() {
        #expect(key("https://exemple.fr/a?utm_source=x&utm_medium=y") == key("https://exemple.fr/a"))
        #expect(key("https://exemple.fr/a?fbclid=123") == key("https://exemple.fr/a"))
        #expect(key("https://exemple.fr/a?id=1") != key("https://exemple.fr/a?id=2"))
    }

    // MARK: Dédoublonnage

    @Test func keepsOneCopyFromTheFirstAddedFeed() {
        let list = [
            article("b", feed: feedB, link: "https://exemple.fr/a"),
            article("a", feed: feedA, link: "https://www.exemple.fr/a/")
        ]
        let result = ArticleRules.deduplicated(list, feedOrder: [feedA: 0, feedB: 1])
        #expect(result.map(\.id) == ["a"])
    }

    @Test func removesArticlesOfTheSameFeedSharingTheSamePhoto() {
        let photo = URL(string: "https://exemple.fr/photo.jpg")
        var first = article("a", feed: feedA, link: "https://exemple.fr/a")
        var second = article("b", feed: feedA, link: "https://exemple.fr/b")
        var otherFeed = article("c", feed: feedB, link: "https://exemple.fr/c")
        first.imageURL = photo
        second.imageURL = photo
        otherFeed.imageURL = photo
        let result = ArticleRules.deduplicated([first, second, otherFeed], feedOrder: [feedA: 0, feedB: 1])
        #expect(result.map(\.id) == ["a", "c"])
    }

    @Test func keepsTheStarredCopyAndMergesReadState() {
        let list = [
            article("a", feed: feedA, link: "https://exemple.fr/a", read: true),
            article("b", feed: feedB, link: "https://exemple.fr/a", starred: true)
        ]
        let result = ArticleRules.deduplicated(list, feedOrder: [feedA: 0, feedB: 1])
        #expect(result.map(\.id) == ["b"])
        #expect(result.first?.isStarred == true)
        #expect(result.first?.isRead == true)
    }

    @Test func articlesWithoutAddressOrWithDifferentAddressesAreKept() {
        let list = [
            article("a", feed: feedA, link: nil),
            article("b", feed: feedB, link: nil),
            article("c", feed: feedA, link: "https://exemple.fr/c"),
            article("d", feed: feedA, link: "https://exemple.fr/d")
        ]
        let result = ArticleRules.deduplicated(list, feedOrder: [feedA: 0, feedB: 1])
        #expect(result.map(\.id) == ["a", "b", "c", "d"])
    }
}

struct SharedImageTests {

    private let page = URL(string: "https://www.exemple.fr/politique/article-1")!

    private func found(_ html: String) -> URL? {
        ArticleImageService.sharedImageURL(inHTML: html, base: page)
    }

    @Test func findsOpenGraphImageWhenPropertyComesFirst() {
        let html = #"<head><meta property="og:image" content="https://cdn.exemple.fr/a.jpg"></head>"#
        #expect(found(html) == URL(string: "https://cdn.exemple.fr/a.jpg"))
    }

    @Test func findsOpenGraphImageWhenContentComesFirst() {
        let html = #"<meta content="https://cdn.exemple.fr/b.jpg" property="og:image" />"#
        #expect(found(html) == URL(string: "https://cdn.exemple.fr/b.jpg"))
    }

    @Test func fallsBackToTwitterImage() {
        let html = #"<meta name="twitter:image" content="https://cdn.exemple.fr/c.jpg">"#
        #expect(found(html) == URL(string: "https://cdn.exemple.fr/c.jpg"))
    }

    @Test func resolvesRelativeAddressesAgainstThePage() {
        let html = #"<meta property="og:image" content="/img/d.jpg">"#
        #expect(found(html) == URL(string: "https://www.exemple.fr/img/d.jpg"))
    }

    @Test func decodesAmpersandsInTheAddress() {
        let html = #"<meta property="og:image" content="https://cdn.exemple.fr/e.jpg?w=800&amp;h=600">"#
        #expect(found(html) == URL(string: "https://cdn.exemple.fr/e.jpg?w=800&h=600"))
    }

    @Test func ignoresNonWebAddressesAndPagesWithoutImage() {
        #expect(found(#"<meta property="og:image" content="data:image/png;base64,AAAA">"#) == nil)
        #expect(found("<head><title>Sans image</title></head>") == nil)
    }
}

struct RelatedArticlesTests {
    private let sportFeed = UUID()
    private let otherSportFeed = UUID()
    private let techFeed = UUID()

    private func article(_ id: String, feed: UUID, hoursAgo: Double) -> Article {
        Article(id: id, feedID: feed, title: id, date: Date(timeIntervalSinceNow: -hoursAgo * 3_600), summary: "")
    }

    private var themes: [UUID: Theme] {
        [sportFeed: .sport, otherSportFeed: .sport, techFeed: .tech]
    }

    @Test func returnsThreeLatestOfSameThemeExcludingCurrent() {
        let current = article("current", feed: sportFeed, hoursAgo: 1)
        let all = [current,
                   article("a", feed: sportFeed, hoursAgo: 5),
                   article("b", feed: otherSportFeed, hoursAgo: 2),
                   article("c", feed: sportFeed, hoursAgo: 9),
                   article("d", feed: otherSportFeed, hoursAgo: 3),
                   article("tech", feed: techFeed, hoursAgo: 1)]
        let result = TopArticles.related(to: current, in: all, themeByFeed: themes, limit: 3)
        #expect(result.map(\.id) == ["b", "d", "a"])
    }

    @Test func returnsFiveArticlesByDefault() {
        let current = article("current", feed: sportFeed, hoursAgo: 1)
        let others = (1...8).map { article("a\($0)", feed: sportFeed, hoursAgo: Double($0 + 1)) }
        let result = TopArticles.related(to: current, in: [current] + others, themeByFeed: themes)
        #expect(result.map(\.id) == ["a1", "a2", "a3", "a4", "a5"])
    }

    @Test func returnsNothingWhenFeedHasNoTheme() {
        let current = article("current", feed: UUID(), hoursAgo: 1)
        let all = [current, article("a", feed: sportFeed, hoursAgo: 2)]
        #expect(TopArticles.related(to: current, in: all, themeByFeed: themes).isEmpty)
    }
}

struct FavoriteSectionsTests {

    private func section(_ theme: Theme) -> TopSection {
        TopSection(theme: theme, articles: [])
    }

    @Test func keepsOnlyFavoritesInTheirOwnOrder() {
        let sections = [section(.france), section(.tech), section(.sport)]
        let result = TopArticles.favoriteSections(sections, favorites: [.sport, .france])
        #expect(result.map(\.theme) == [.sport, .france])
    }

    @Test func omitsFavoritesWithoutArticles() {
        let result = TopArticles.favoriteSections([section(.tech)], favorites: [.sport, .tech])
        #expect(result.map(\.theme) == [.tech])
    }

    @Test func noFavoriteGivesNoSection() {
        #expect(TopArticles.favoriteSections([section(.tech)], favorites: []).isEmpty)
    }
}

struct LanguageFilterTests {

    private let french = URL(string: "https://www.lemonde.fr/rss/une.xml")!
    private let english = URL(string: "https://feeds.bbci.co.uk/news/world/rss.xml")!
    private let manual = URL(string: "https://exemple-ajoute-a-la-main.test/feed.xml")!

    @Test func frenchFeedIsShownOnlyInFrench() {
        #expect(SuggestedFeed.isShown(feedURL: french, in: .french))
        #expect(!SuggestedFeed.isShown(feedURL: french, in: .english))
    }

    @Test func englishFeedIsShownOnlyInEnglish() {
        #expect(SuggestedFeed.isShown(feedURL: english, in: .english))
        #expect(!SuggestedFeed.isShown(feedURL: english, in: .french))
    }

    @Test func manuallyAddedFeedIsShownInBothLanguages() {
        #expect(SuggestedFeed.isShown(feedURL: manual, in: .french))
        #expect(SuggestedFeed.isShown(feedURL: manual, in: .english))
    }
}

struct FeedCatalogTests {

    @Test func catalogHasNoDuplicateURLs() {
        let urls = SuggestedFeed.all.map(\.url)
        #expect(Set(urls).count == urls.count)
    }

    @Test func everyCatalogURLIsAValidHTTPSAddress() {
        for feed in SuggestedFeed.all {
            let url = URL(string: feed.url)
            #expect(url?.scheme == "https", "Adresse invalide : \(feed.title)")
            #expect(url?.host != nil, "Adresse sans hôte : \(feed.title)")
        }
    }

    @Test func themesFollowTheDeclaredOrderWithoutRepeats() {
        for language in FeedLanguage.allCases {
            let themes = SuggestedFeed.themes(for: language)
            #expect(Set(themes).count == themes.count)
            #expect(themes == Theme.allCases.filter { themes.contains($0) })
        }
    }

    @Test func eachLanguageHasAtLeastOneHundredPreinstalledFeeds() {
        for language in FeedLanguage.allCases {
            #expect(SuggestedFeed.defaults(for: language).count >= 100, "\(language.label)")
        }
    }

    @Test func everyThemeOfALanguageHasAtLeastOneDefaultFeed() {
        for language in FeedLanguage.allCases {
            let defaults = SuggestedFeed.defaults(for: language)
            for theme in SuggestedFeed.themes(for: language) {
                #expect(defaults.contains { $0.theme == theme }, "\(language.label) : aucun flux par défaut pour \(theme.label)")
            }
        }
    }

    @Test func everyDefaultURLExistsInTheCatalog() {
        let all = Set(SuggestedFeed.all.map(\.url))
        let missing = SuggestedFeed.defaultURLs.filter { !all.contains($0) }
        #expect(missing.isEmpty, "Absents du catalogue : \(missing)")
    }

    @Test func themeIsFoundFromAKnownFeedURL() throws {
        let franceinfo = try #require(URL(string: "https://www.francetvinfo.fr/titres.rss"))
        #expect(SuggestedFeed.theme(forURL: franceinfo) == .france)
        let unknown = try #require(URL(string: "https://exemple.fr/flux.xml"))
        #expect(SuggestedFeed.theme(forURL: unknown) == nil)
    }

    @Test func feedsInThemeOnlyReturnThatThemeAndLanguage() {
        for language in FeedLanguage.allCases {
            for theme in SuggestedFeed.themes(for: language) {
                let feeds = SuggestedFeed.feeds(in: theme, language: language)
                #expect(!feeds.isEmpty)
                #expect(feeds.allSatisfy { $0.theme == theme && $0.language == language })
            }
        }
    }

    @Test func bothLanguagesAreRepresentedInTheCatalog() {
        for language in FeedLanguage.allCases {
            #expect(SuggestedFeed.all.contains { $0.language == language })
        }
    }
}

struct FavoriteThemesTests {

    @Test func favoritesComeFirstAndKeepTheirRelativeOrder() {
        let ordered = Theme.favoritesFirst([.france, .monde, .tech, .sport], favorites: [.sport, .monde])
        #expect(ordered == [.monde, .sport, .france, .tech])
    }

    @Test func noFavoriteKeepsTheOriginalOrder() {
        let themes: [Theme] = [.tech, .france, .culture]
        #expect(Theme.favoritesFirst(themes, favorites: []) == themes)
    }

    @Test func favoritesAbsentFromTheListAreIgnored() {
        #expect(Theme.favoritesFirst([.france, .tech], favorites: [.people]) == [.france, .tech])
    }
}

struct GoogleNewsTests {

    @Test func everyTopicPointsToGoogleNewsInTheRequestedLanguage() {
        for topic in GoogleNews.topics {
            let french = topic.url(language: .french).absoluteString
            #expect(french.hasPrefix("https://news.google.com/rss"), "\(topic.label) : \(french)")
            #expect(french.contains("hl=fr&gl=FR&ceid=FR:fr"), "\(topic.label) : \(french)")
            let english = topic.url(language: .english).absoluteString
            #expect(english.contains("hl=en-US&gl=US&ceid=US:en"), "\(topic.label) : \(english)")
        }
    }

    @Test func englishSearchUsesTheEnglishEdition() throws {
        let url = try #require(GoogleNews.searchURL(for: "Apple", language: .english))
        #expect(url.absoluteString.contains("hl=en-US&gl=US&ceid=US:en"))
    }

    @Test func topicsHaveUniqueIdentifiers() {
        let ids = GoogleNews.topics.map(\.id)
        #expect(Set(ids).count == ids.count)
    }

    @Test func topStoriesTopicUsesTheRootFeed() {
        let top = GoogleNews.topics.first { $0.id == "top" }
        #expect(top?.url(language: .french).path == "/rss")
    }

    @Test func searchEncodesSpacesAndAccents() throws {
        let url = try #require(GoogleNews.searchURL(for: "élections européennes"))
        #expect(url.absoluteString.contains("q=%C3%A9lections%20europ%C3%A9ennes&"))
    }

    @Test func searchEncodesReservedCharactersSoTheyCannotInjectParameters() throws {
        let url = try #require(GoogleNews.searchURL(for: "R&D+IA=oui"))
        #expect(url.absoluteString.contains("q=R%26D%2BIA%3Doui&hl=fr"))
    }

    @Test func searchIgnoresSurroundingWhitespaceAndRejectsEmptyQueries() {
        #expect(GoogleNews.searchURL(for: "   \n ") == nil)
        #expect(GoogleNews.searchURL(for: "") == nil)
        #expect(GoogleNews.searchURL(for: "  foot  ")?.absoluteString.contains("q=foot&") == true)
    }

    @Test func searchQueryIsLimitedInLength() throws {
        let url = try #require(GoogleNews.searchURL(for: String(repeating: "a", count: 1_000)))
        let query = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "q" }?.value)
        #expect(query.count == GoogleNews.maxQueryLength)
    }
}

struct TopArticlesTests {

    private func article(_ id: String, feed: UUID, daysAgo: Double) -> Article {
        Article(id: id, feedID: feed, title: id, date: Date(timeIntervalSinceNow: -daysAgo * 86_400), summary: "")
    }

    @Test func overviewGroupsByThemeAndKeepsOnlyTheLatestOfEach() {
        let tech = UUID(), sport = UUID()
        let articles = (0..<5).map { article("t\($0)", feed: tech, daysAgo: Double($0)) }
            + [article("s0", feed: sport, daysAgo: 1)]

        let sections = TopArticles.sections(articles: articles,
                                            themeByFeed: [tech: .tech, sport: .sport],
                                            selected: nil)

        #expect(sections.map(\.theme) == [.tech, .sport])
        #expect(sections[0].articles.map(\.id) == ["t0", "t1", "t2"])
        #expect(sections[1].articles.map(\.id) == ["s0"])
    }

    @Test func selectedThemeShowsOnlyThatThemeWithMoreArticles() {
        let tech = UUID(), sport = UUID()
        let articles = (0..<12).map { article("t\($0)", feed: tech, daysAgo: Double($0)) }
            + [article("s0", feed: sport, daysAgo: 0)]

        let sections = TopArticles.sections(articles: articles,
                                            themeByFeed: [tech: .tech, sport: .sport],
                                            selected: .tech)

        #expect(sections.count == 1)
        #expect(sections[0].articles.count == TopArticles.forSingleTheme)
        #expect(sections[0].articles.first?.id == "t0")
    }

    @Test func explicitLimitOverridesTheDefaultCountPerTheme() {
        let tech = UUID(), sport = UUID()
        let articles = (0..<9).map { article("t\($0)", feed: tech, daysAgo: Double($0)) }
            + (0..<9).map { article("s\($0)", feed: sport, daysAgo: Double($0)) }

        let sections = TopArticles.sections(articles: articles,
                                            themeByFeed: [tech: .tech, sport: .sport],
                                            selected: nil,
                                            limitPerTheme: TopArticles.latestPerTheme)

        #expect(sections.count == 2)
        #expect(sections.allSatisfy { $0.articles.count == TopArticles.latestPerTheme })
    }

    @Test func feedsWithoutThemeAreIgnored() {
        let orphan = UUID()
        let sections = TopArticles.sections(articles: [article("a", feed: orphan, daysAgo: 0)],
                                            themeByFeed: [:],
                                            selected: nil)
        #expect(sections.isEmpty)
    }
}

struct ArticleSpeechTests {

    private func article(title: String, summary: String = "", html: String? = nil) -> Article {
        Article(id: "a", feedID: UUID(), title: title, date: Date(), summary: summary, html: html)
    }

    @Test func readsTitleThenBodyWithoutHTMLTags() {
        let text = ArticleSpeech.text(for: article(title: "Titre", html: "<p>Premier <b>paragraphe</b>.</p>"))
        #expect(text == "Titre. Premier paragraphe.")
    }

    @Test func doesNotDoubleThePunctuationAfterTheTitle() {
        let text = ArticleSpeech.text(for: article(title: "Vraiment ?", summary: "Oui."))
        #expect(text == "Vraiment ? Oui.")
    }

    @Test func fallsBackToTheSummaryWhenThereIsNoHTML() {
        let text = ArticleSpeech.text(for: article(title: "Titre", summary: "Résumé"))
        #expect(text == "Titre. Résumé")
    }

    @Test func readsOnlyTheTitleWhenThereIsNoBody() {
        #expect(ArticleSpeech.text(for: article(title: "Titre")) == "Titre")
    }

    @Test func doesNotTruncateLongArticles() {
        let body = String(repeating: "mot ", count: 5_000)
        let text = ArticleSpeech.text(for: article(title: "T", html: "<p>\(body)</p>"))
        #expect(!text.hasSuffix("…"))
        #expect(text.count > 15_000)
    }

    @Test func detectsTheLanguageOfTheText() {
        #expect(ArticleSpeech.languageCode(of: "Le gouvernement a annoncé de nouvelles mesures hier soir.", fallback: "en") == "fr")
        #expect(ArticleSpeech.languageCode(of: "The government announced new measures last night.", fallback: "fr") == "en")
    }

    @Test func usesTheFallbackLanguageWhenNothingCanBeDetected() {
        #expect(ArticleSpeech.languageCode(of: "", fallback: "fr") == "fr")
    }
}

// MARK: - Synchronisation iCloud

struct SyncMergeTests {

    private let t0 = Date(timeIntervalSince1970: 1_000_000)
    private let t1 = Date(timeIntervalSince1970: 2_000_000)
    private let t2 = Date(timeIntervalSince1970: 3_000_000)

    private func feed(_ title: String, folder: String? = nil) -> SyncFeed {
        SyncFeed(title: title, url: URL(string: "https://example.com/\(title)")!, siteURL: nil, folderName: folder, theme: nil)
    }

    private func entry<V: Codable & Equatable>(_ value: V?, _ date: Date) -> SyncEntry<V> {
        SyncEntry(value: value, modified: date)
    }

    private let key = "k"

    @Test func unchangedLocalItemTakesTheRemoteValue() {
        let base = [key: entry(feed("a"), t0)]
        let remote = [key: entry(feed("b"), t1)]
        let merged = SyncMerge.merge(base: base, local: [key: feed("a")], remote: remote, now: t2, first: false)
        #expect(merged[key]?.value?.title == "b")
    }

    @Test func localChangeIsPublishedWithTheCurrentDate() {
        let base = [key: entry(feed("a"), t0)]
        let merged = SyncMerge.merge(base: base, local: [key: feed("local")], remote: base, now: t2, first: false)
        #expect(merged[key]?.value?.title == "local")
        #expect(merged[key]?.modified == t2)
    }

    @Test func mostRecentChangeWinsWhenBothSidesChanged() {
        let base = [key: entry(feed("a"), t0)]
        let remote = [key: entry(feed("remote"), t2)]
        // Modification locale plus ancienne que la distante : la distante gagne.
        let older = SyncMerge.merge(base: base, local: [key: feed("local")], remote: remote, now: t1, first: false)
        #expect(older[key]?.value?.title == "remote")
        // Modification locale plus récente : la locale gagne.
        let newer = SyncMerge.merge(base: base, local: [key: feed("local")], remote: remote, now: Date(timeIntervalSince1970: 4_000_000), first: false)
        #expect(newer[key]?.value?.title == "local")
    }

    @Test func localDeletionBecomesATombstone() {
        let base = [key: entry(feed("a"), t0)]
        let merged = SyncMerge.merge(base: base, local: [:], remote: base, now: t2, first: false)
        #expect(merged[key]?.value == nil)
        #expect(merged[key]?.modified == t2)
    }

    @Test func remoteDeletionWinsOnTheFirstSync() {
        let remote = [key: entry(SyncFeed?.none, t1)]
        let merged = SyncMerge.merge(base: [:], local: [key: feed("a")], remote: remote, now: t2, first: true)
        #expect(merged[key]?.value == nil)
    }

    @Test func firstSyncPublishesLocalItemsWithoutPriority() {
        let merged = SyncMerge.merge(base: [:], local: [key: feed("a")], remote: [:], now: t2, first: true)
        #expect(merged[key]?.value?.title == "a")
        #expect(merged[key]?.modified == .distantPast)
    }

    @Test func articleAbsentFromTheDeviceKeepsTheRemoteStateAndChangesNothing() {
        let state = SyncArticleState(isRead: true, isStarred: false, isReadLater: false, note: nil, tags: nil)
        let remote = [key: entry(state, t1)]
        let plan = SyncMerge.plan(snapshot: SyncSnapshot(), base: SyncState(), remote: SyncState(articles: remote), now: t2)
        #expect(plan.merged.articles[key]?.value == state)
        #expect(plan.articleChanges.isEmpty)
        #expect(plan.newBase.articles[key] == nil)
    }

    @Test func articleStateAppliesOnceTheArticleArrives() {
        let state = SyncArticleState(isRead: true, isStarred: false, isReadLater: false, note: nil, tags: nil)
        let remote = SyncState(articles: [key: entry(state, t1)])
        var snapshot = SyncSnapshot()
        snapshot.presentArticleKeys = [key]
        let plan = SyncMerge.plan(snapshot: snapshot, base: SyncState(), remote: remote, now: t2)
        #expect(plan.articleChanges.count == 1)
        #expect(plan.articleChanges.first?.value == state)
    }

    @Test func articleKeyIgnoresTheDeviceSpecificFeedIdentifier() {
        let first = SyncKey.article(id: "\(UUID().uuidString)|https://example.com/news/1")
        let second = SyncKey.article(id: "\(UUID().uuidString)|https://example.com/news/1")
        let other = SyncKey.article(id: "\(UUID().uuidString)|https://example.com/news/2")
        #expect(first == second)
        #expect(first != other)
    }

    @Test func trimDropsOldTombstonesAndKeepsPreciousStatesLongest() {
        let old = t0
        let now = old.addingTimeInterval(SyncMerge.tombstoneLifetime + 1)
        let readOnly = SyncArticleState(isRead: true, isStarred: false, isReadLater: false, note: nil, tags: nil)
        let starred = SyncArticleState(isRead: true, isStarred: true, isReadLater: false, note: nil, tags: nil)
        var state = SyncState()
        state.feeds["gone"] = entry(SyncFeed?.none, old)
        state.articles["read"] = entry(readOnly, now.addingTimeInterval(-10))
        state.articles["star"] = entry(starred, now.addingTimeInterval(-20))

        let trimmed = state.trimmed(now: now, articleBudget: 60)
        #expect(trimmed.feeds["gone"] == nil)
        #expect(trimmed.articles["star"] != nil)
        #expect(trimmed.articles["read"] == nil)
    }
}

@MainActor
struct CloudSyncServiceTests {

    final class FakeCloud: CloudKeyValueStore {
        var isAvailable = true
        var storage: [String: Data] = [:]
        func data(forKey key: String) -> Data? { storage[key] }
        func set(_ data: Data, forKey key: String) { storage[key] = data }
        func synchronize() {}
    }

    /// Un appareil simulé : sa bibliothèque locale et son service, branchés sur le même faux iCloud.
    @MainActor
    final class Device {
        var snapshot = SyncSnapshot()
        let service: CloudSyncService

        init(cloud: FakeCloud) {
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("sync-\(UUID().uuidString).json")
            let box = Box()
            service = CloudSyncService(
                cloud: cloud, baseURL: url,
                readSnapshot: { box.device?.snapshot ?? SyncSnapshot() },
                apply: { plan in
                    guard let device = box.device else { return }
                    for change in plan.feedChanges { device.snapshot.feeds[change.key] = change.value }
                    for change in plan.articleChanges { device.snapshot.articles[change.key] = change.value }
                }
            )
            box.device = self
        }

        final class Box { weak var device: Device? }
    }

    private let feedKey = "https://example.com/rss"
    private let feed = SyncFeed(title: "Exemple", url: URL(string: "https://example.com/rss")!,
                                siteURL: nil, folderName: nil, theme: nil)

    @Test func aFeedAddedOnOneDeviceReachesTheOther() async {
        let cloud = FakeCloud()
        let phone = Device(cloud: cloud), tablet = Device(cloud: cloud)

        phone.snapshot.feeds[feedKey] = feed
        await phone.service.syncNow(now: Date(timeIntervalSince1970: 1_000))
        await tablet.service.syncNow(now: Date(timeIntervalSince1970: 2_000))

        #expect(tablet.snapshot.feeds[feedKey] == feed)
    }

    @Test func aFeedDeletedOnOneDeviceDisappearsFromTheOther() async {
        let cloud = FakeCloud()
        let phone = Device(cloud: cloud), tablet = Device(cloud: cloud)
        phone.snapshot.feeds[feedKey] = feed
        await phone.service.syncNow(now: Date(timeIntervalSince1970: 1_000))
        await tablet.service.syncNow(now: Date(timeIntervalSince1970: 2_000))

        phone.snapshot.feeds[feedKey] = nil
        await phone.service.syncNow(now: Date(timeIntervalSince1970: 3_000))
        await tablet.service.syncNow(now: Date(timeIntervalSince1970: 4_000))

        #expect(tablet.snapshot.feeds[feedKey] == nil)
    }

    @Test func aStarredArticleReachesTheOtherDevice() async {
        let cloud = FakeCloud()
        let phone = Device(cloud: cloud), tablet = Device(cloud: cloud)
        let articleKey = SyncKey.article(id: "\(UUID())|https://example.com/a")
        let starred = SyncArticleState(isRead: true, isStarred: true, isReadLater: false, note: nil, tags: nil)

        phone.snapshot.presentArticleKeys = [articleKey]
        tablet.snapshot.presentArticleKeys = [articleKey]
        phone.snapshot.articles[articleKey] = starred
        await phone.service.syncNow(now: Date(timeIntervalSince1970: 1_000))
        await tablet.service.syncNow(now: Date(timeIntervalSince1970: 2_000))

        #expect(tablet.snapshot.articles[articleKey] == starred)
    }

    @Test func nothingHappensWhenICloudIsUnavailable() async {
        let cloud = FakeCloud()
        cloud.isAvailable = false
        let phone = Device(cloud: cloud)
        phone.snapshot.feeds[feedKey] = feed

        await phone.service.syncNow(now: Date(timeIntervalSince1970: 1_000))

        #expect(cloud.storage.isEmpty)
    }

    @Test func aSecondSyncWithoutChangesPublishesNothingNew() async {
        let cloud = FakeCloud()
        let phone = Device(cloud: cloud)
        phone.snapshot.feeds[feedKey] = feed
        await phone.service.syncNow(now: Date(timeIntervalSince1970: 1_000))
        let published = cloud.storage

        await phone.service.syncNow(now: Date(timeIntervalSince1970: 2_000))

        #expect(cloud.storage == published)
    }
}
