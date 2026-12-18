import Foundation

struct ParsedItem: Sendable {
    var guid: String?
    var title = ""
    var link: URL?
    var author: String?
    var date: Date?
    var summaryHTML = ""
    var contentHTML: String?
    var imageURL: URL?
}

struct ParsedFeed: Sendable {
    var title = ""
    var siteURL: URL?
    var items: [ParsedItem] = []
}

/// Lit les flux RSS 2.0, RSS 1.0 (RDF) et Atom.
final class FeedXMLParser: NSObject, XMLParserDelegate {
    private var feed = ParsedFeed()
    private var item: ParsedItem?
    private var stack: [String] = []
    private var text = ""

    static func parse(_ data: Data) throws -> ParsedFeed {
        let handler = FeedXMLParser()
        let xml = XMLParser(data: data)
        xml.delegate = handler
        _ = xml.parse()
        if handler.feed.items.isEmpty && handler.feed.title.isEmpty { throw KiosqueError.notAFeed }
        return handler.feed
    }

    // MARK: XMLParserDelegate

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String]) {
        stack.append(elementName)
        text = ""
        let a = attributeDict

        switch elementName {
        case "item", "entry":
            item = ParsedItem()
        case "link":
            // Atom : <link href="…" rel="alternate">
            guard let href = a["href"], let url = URL(string: href) else { break }
            let rel = a["rel"] ?? "alternate"
            if rel == "alternate" {
                if item != nil {
                    if item?.link == nil { item?.link = url }
                } else if feed.siteURL == nil {
                    feed.siteURL = url
                }
            } else if rel == "enclosure", (a["type"] ?? "").hasPrefix("image") {
                setImageURLIfMissing(url)
            }
        case "enclosure":
            if let u = a["url"], let url = URL(string: u), (a["type"] ?? "").hasPrefix("image") {
                setImageURLIfMissing(url)
            }
        case "media:thumbnail":
            if let u = a["url"], let url = URL(string: u) { setImageURLIfMissing(url) }
        case "media:content":
            let isImage = a["medium"] == "image" || (a["type"] ?? "").hasPrefix("image")
            if isImage, let u = a["url"], let url = URL(string: u) { setImageURLIfMissing(url) }
        default:
            break
        }
    }

    /// Conserve la première image trouvée pour l'article en cours.
    private func setImageURLIfMissing(_ url: URL) {
        guard item != nil, item?.imageURL == nil else { return }
        item?.imageURL = url
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        text += String(data: CDATABlock, encoding: .utf8) ?? ""
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let parent = stack.dropLast().last
        stack.removeLast()
        defer { text = "" }

        if elementName == "item" || elementName == "entry" {
            if let finished = item { feed.items.append(finished) }
            item = nil
            return
        }

        if item != nil {
            let direct = parent == "item" || parent == "entry"
            switch elementName {
            case "title":
                if direct { item?.title = value }
            case "link":
                if direct, !value.isEmpty, item?.link == nil, let u = URL(string: value) { item?.link = u }
            case "guid", "id":
                if direct, !value.isEmpty { item?.guid = value }
            case "pubDate", "published", "dc:date", "updated":
                if let d = DateParser.parse(value), (item?.date == nil || elementName != "updated") { item?.date = d }
            case "description", "summary":
                if direct { item?.summaryHTML = value }
            case "content:encoded", "content":
                if direct { item?.contentHTML = value }
            case "dc:creator", "author":
                if direct, !value.isEmpty { item?.author = value }
            case "name":
                if parent == "author", !value.isEmpty { item?.author = value }
            default:
                break
            }
        } else {
            switch elementName {
            case "title":
                if (parent == "channel" || parent == "feed"), feed.title.isEmpty { feed.title = value }
            case "link":
                if parent == "channel", feed.siteURL == nil, !value.isEmpty { feed.siteURL = URL(string: value) }
            default:
                break
            }
        }
    }
}

// MARK: - Dates de flux

enum DateParser {
    private static let formatters: [DateFormatter] = [
        "EEE, dd MMM yyyy HH:mm:ss Z",
        "EEE, dd MMM yyyy HH:mm:ss zzz",
        "EEE, d MMM yyyy HH:mm:ss Z",
        "dd MMM yyyy HH:mm:ss Z",
        "EEE, dd MMM yyyy HH:mm Z",
        "yyyy-MM-dd'T'HH:mm:ssZ",
        "yyyy-MM-dd HH:mm:ss"
    ].map { format in
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = format
        return f
    }

    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    private static let isoFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    static func parse(_ s: String) -> Date? {
        if let d = iso.date(from: s) ?? isoFraction.date(from: s) { return d }
        for f in formatters { if let d = f.date(from: s) { return d } }
        return nil
    }
}

// MARK: - OPML

final class OPMLParser: NSObject, XMLParserDelegate {
    struct Entry {
        var title: String
        var xmlURL: URL
        var siteURL: URL?
        var folder: String?
    }

    private(set) var entries: [Entry] = []
    private var folderStack: [String?] = []

    static func parse(_ data: Data) -> [Entry] {
        let p = OPMLParser()
        let xml = XMLParser(data: data)
        xml.delegate = p
        _ = xml.parse()
        return p.entries
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes a: [String: String]) {
        guard elementName == "outline" else { return }
        let title = a["title"] ?? a["text"] ?? ""
        if let x = a["xmlUrl"] ?? a["xmlurl"], let url = URL(string: x) {
            entries.append(Entry(title: title, xmlURL: url,
                                 siteURL: (a["htmlUrl"] ?? a["htmlurl"]).flatMap { URL(string: $0) },
                                 folder: folderStack.compactMap { $0 }.last))
            folderStack.append(nil)
        } else {
            folderStack.append(title)
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "outline" { _ = folderStack.popLast() }
    }
}
