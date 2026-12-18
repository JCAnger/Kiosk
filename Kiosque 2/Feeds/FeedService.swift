import Foundation

/// Accès réseau : téléchargement et lecture des flux, découverte, texte intégral.
actor FeedService {
    static let shared = FeedService()

    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.httpAdditionalHeaders = ["User-Agent": "Kiosque/1.0 (macOS)"]
        session = URLSession(configuration: config)
    }

    func data(from url: URL) async throws -> Data {
        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw KiosqueError.http(http.statusCode)
        }
        return data
    }

    func load(_ url: URL) async throws -> ParsedFeed {
        let data = try await data(from: url)
        return try FeedXMLParser.parse(data)
    }

    private func string(_ data: Data) -> String {
        String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
    }

    /// Accepte l'adresse d'un flux OU d'un site et retrouve le flux.
    func resolveFeedURL(_ url: URL) async throws -> URL {
        let data = try await data(from: url)
        let page = string(data)
        let head = page.prefix(2000).lowercased()
        if head.contains("<rss") || head.contains("<feed") || head.contains("<rdf:rdf") { return url }

        // <link rel="alternate" type="application/rss+xml" href="…">
        for m in HTML.regex("<link[^>]+>", in: page) {
            let tag = m[0]
            let lower = tag.lowercased()
            guard lower.contains("alternate"), lower.contains("rss") || lower.contains("atom") else { continue }
            if let href = HTML.regex("href\\s*=\\s*[\"']([^\"']+)[\"']", in: tag).first?[1],
               let found = URL(string: HTML.decode(href), relativeTo: url)?.absoluteURL {
                return found
            }
        }
        // Emplacements usuels
        for path in ["/feed", "/rss", "/rss.xml", "/feed.xml", "/atom.xml"] {
            guard let candidate = URL(string: path, relativeTo: url)?.absoluteURL,
                  let d = try? await self.data(from: candidate) else { continue }
            let start = String(data: Data(d.prefix(2000)), encoding: .utf8)?.lowercased() ?? ""
            if start.contains("<rss") || start.contains("<feed") { return candidate }
        }
        throw KiosqueError.noFeedFound
    }

    /// Texte intégral d'un article (nil si l'extraction échoue).
    func readable(_ url: URL) async -> String? {
        guard let data = try? await data(from: url) else { return nil }
        return HTML.extractReadable(string(data), base: url)
    }
}
