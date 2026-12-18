import Foundation
import ImageIO
import os

/// Télécharge l'icône d'un site et la garde en cache (mémoire puis disque).
///
/// Les icônes sont demandées directement au site du flux, jamais à un service tiers,
/// pour ne pas révéler à un intermédiaire quels flux l'utilisateur suit.
actor FaviconService {
    static let shared = FaviconService()

    private static let candidatePaths = ["/apple-touch-icon.png", "/favicon.ico"]
    private static let requestTimeout: TimeInterval = 10
    private static let maxIconBytes = 512_000

    private let logger = Logger(subsystem: "Kiosque", category: "Favicon")
    private let directory: URL
    private var memory: [String: Data] = [:]
    /// Hôtes sans icône exploitable : on n'insiste pas avant le prochain lancement.
    private var unavailable: Set<String> = []

    init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        directory = base.appendingPathComponent("Favicons", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// - Parameter host: nom d'hôte du site, par exemple `www.lemonde.fr`.
    /// - Returns: les données de l'image, ou `nil` si le site n'en propose pas.
    func iconData(forHost host: String) async -> Data? {
        let key = host.lowercased()
        guard Self.isSafeFileName(key), !unavailable.contains(key) else { return nil }
        if let cached = memory[key] { return cached }

        let file = directory.appendingPathComponent(key + ".icon")
        if let stored = try? Data(contentsOf: file), Self.isImage(stored) {
            memory[key] = stored
            return stored
        }

        for path in Self.candidatePaths {
            guard let url = URL(string: "https://\(key)\(path)"), let data = await download(url) else { continue }
            memory[key] = data
            try? data.write(to: file, options: .atomic)
            return data
        }
        unavailable.insert(key)
        return nil
    }

    // MARK: - Détails

    private func download(_ url: URL) async -> Data? {
        let request = URLRequest(url: url, timeoutInterval: Self.requestTimeout)
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  data.count <= Self.maxIconBytes,
                  Self.isImage(data) else { return nil }
            return data
        } catch {
            logger.debug("Icône indisponible pour \(url.host() ?? "?", privacy: .public) : \(error.localizedDescription)")
            return nil
        }
    }

    /// L'hôte sert de nom de fichier : on refuse tout ce qui n'est pas un nom de domaine simple.
    private static func isSafeFileName(_ name: String) -> Bool {
        !name.isEmpty && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }
    }

    private static func isImage(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return false }
        return CGImageSourceGetCount(source) > 0
    }
}
