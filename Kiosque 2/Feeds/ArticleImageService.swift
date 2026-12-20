import Foundation
import CoreGraphics
import ImageIO
import os

/// Télécharge les photos d'articles à la demande, au moment où elles vont apparaître à l'écran.
///
/// - Rien n'est téléchargé à l'actualisation des flux : seules les adresses sont connues.
/// - Une courte attente évite de lancer un téléchargement pour une ligne que l'on dépasse en
///   défilant vite ; si la ligne disparaît (tâche annulée), rien n'est téléchargé.
/// - Quand le flux ne donne pas de photo (près de la moitié des articles), on lit le début de la
///   page de l'article pour y trouver l'image de partage (`og:image`), toujours à l'apparition.
/// - Les images sont réduites à la taille d'affichage et gardées en mémoire : une ligne qui
///   réapparaît ne retélécharge ni ne redécode rien.
actor ArticleImageService {
    static let shared = ArticleImageService()

    /// Attente avant de télécharger, pour ignorer les lignes que l'on ne fait que traverser.
    private static let appearanceDelay: Duration = .milliseconds(150)
    private static let requestTimeout: TimeInterval = 15
    private static let maxDownloadBytes = 8_000_000
    /// Début de page lu pour trouver l'image de partage : elle est dans l'en-tête, jamais très loin.
    private static let maxPageBytes = 300_000
    private static let pageChunkBytes = 16_000
    /// Plus grand côté des images conservées, en pixels (assez pour la grande carte sur écran Retina).
    private static let maxPixelSize = 800
    private static let memoryLimitBytes = 96_000_000

    private let logger = Logger(subsystem: "Kiosque", category: "ArticleImage")
    private let cache = NSCache<NSURL, CGImage>()
    private let session: URLSession
    /// Image de partage trouvée par page d'article ; `nil` mémorisé quand la page n'en a pas,
    /// pour ne pas la relire à chaque apparition.
    private var pageImageURLs: [URL: URL?] = [:]

    init() {
        cache.totalCostLimit = Self.memoryLimitBytes
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = Self.requestTimeout
        configuration.urlCache = URLCache(memoryCapacity: 20_000_000, diskCapacity: 200_000_000)
        session = URLSession(configuration: configuration)
    }

    /// - Parameters:
    ///   - url: adresse de la photo donnée par le flux, si elle existe.
    ///   - pageURL: page de l'article, lue seulement si le flux ne donne pas de photo.
    /// - Returns: l'image réduite, ou `nil` si elle est indisponible ou si la demande a été annulée.
    func image(for url: URL?, pageURL: URL?, minPixelWidth: Int = 0) async -> CGImage? {
        if let url, let cached = cache.object(forKey: url as NSURL), cached.width >= minPixelWidth { return cached }

        try? await Task.sleep(for: Self.appearanceDelay)
        guard !Task.isCancelled else { return nil }

        let imageURL: URL?
        if let url {
            imageURL = url
        } else if let pageURL {
            imageURL = await sharedImageURL(onPage: pageURL)
        } else {
            imageURL = nil
        }
        guard let imageURL, !Task.isCancelled else { return nil }
        let feedImage = await load(imageURL)
        guard minPixelWidth > 0, (feedImage?.width ?? 0) < minPixelWidth, !Task.isCancelled,
              let pageURL else { return feedImage }

        // Les flux donnent souvent une miniature : l'image de partage de la page est en général bien plus grande.
        guard let sharedURL = await sharedImageURL(onPage: pageURL), sharedURL != imageURL, !Task.isCancelled,
              let sharedImage = await load(sharedURL),
              sharedImage.width > (feedImage?.width ?? 0) else { return feedImage }
        return sharedImage
    }

    // MARK: - Téléchargement

    private func load(_ url: URL) async -> CGImage? {
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        guard let data = await download(url), !Task.isCancelled else { return nil }
        let image = await Task.detached(priority: .utility) { Self.downsample(data) }.value
        if let image {
            cache.setObject(image, forKey: url as NSURL, cost: image.bytesPerRow * image.height)
        }
        return image
    }

    private func download(_ url: URL) async -> Data? {
        guard Self.isWebAddress(url) else { return nil }
        do {
            let (data, response) = try await session.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200, data.count <= Self.maxDownloadBytes else { return nil }
            return data
        } catch {
            if !Task.isCancelled {
                logger.debug("Photo indisponible (\(url.host() ?? "?", privacy: .public)) : \(error.localizedDescription)")
            }
            return nil
        }
    }

    // MARK: - Image de partage d'une page

    /// - Returns: l'image de partage (`og:image`) de la page, ou `nil` si elle n'en a pas.
    func sharedImageURL(onPage pageURL: URL) async -> URL? {
        if let known = pageImageURLs[pageURL] { return known }
        guard let head = await downloadPageStart(pageURL), !Task.isCancelled else { return nil }
        let found = Self.sharedImageURL(inHTML: head, base: pageURL)
        pageImageURLs[pageURL] = .some(found)
        return found
    }

    /// Lit le début de la page, et s'arrête à la fin de l'en-tête (`</head>`) pour ne pas tout télécharger.
    private func downloadPageStart(_ url: URL) async -> String? {
        guard Self.isWebAddress(url) else { return nil }
        do {
            let (bytes, response) = try await session.bytes(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            var buffer = Data()
            for try await byte in bytes {
                buffer.append(byte)
                if buffer.count % Self.pageChunkBytes == 0,
                   buffer.range(of: Data("</head>".utf8)) != nil { break }
                if buffer.count >= Self.maxPageBytes { break }
            }
            return String(decoding: buffer, as: UTF8.self)
        } catch {
            if !Task.isCancelled {
                logger.debug("Page indisponible (\(url.host() ?? "?", privacy: .public)) : \(error.localizedDescription)")
            }
            return nil
        }
    }

    /// Cherche `og:image` (ou `twitter:image`) dans les balises `<meta>` d'une page.
    ///
    /// - Parameters:
    ///   - html: début de la page.
    ///   - base: adresse de la page, pour résoudre une adresse d'image relative.
    nonisolated static func sharedImageURL(inHTML html: String, base: URL) -> URL? {
        let names = "og:image|og:image:url|og:image:secure_url|twitter:image|twitter:image:src"
        // La balise peut écrire `property` avant `content`, ou l'inverse.
        let patterns = [
            "<meta[^>]+(?:property|name)\\s*=\\s*[\"'](?:\(names))[\"'][^>]*?content\\s*=\\s*[\"']([^\"']+)[\"']",
            "<meta[^>]+content\\s*=\\s*[\"']([^\"']+)[\"'][^>]*?(?:property|name)\\s*=\\s*[\"'](?:\(names))[\"']"
        ]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                  let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
                  let range = Range(match.range(at: 1), in: html) else { continue }
            let raw = html[range].replacingOccurrences(of: "&amp;", with: "&")
            if let url = URL(string: raw, relativeTo: base)?.absoluteURL, isWebAddress(url) { return url }
        }
        return nil
    }

    // MARK: - Détails

    private nonisolated static func isWebAddress(_ url: URL) -> Bool {
        url.scheme == "https" || url.scheme == "http"
    }

    private nonisolated static func downsample(_ data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
