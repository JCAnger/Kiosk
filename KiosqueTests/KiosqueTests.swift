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
