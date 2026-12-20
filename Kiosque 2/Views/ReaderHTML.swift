import Foundation

/// Génère la page HTML du mode « Lecture » (typographie réglable, clair/sombre automatique).
enum ReaderHTML {

    static func build(article: Article, source: String, font: ReaderFont, size: Double, lineHeight: Double,
                       fallbackImageURL: URL? = nil) -> String {
        let body = article.html ?? "<p>\(HTML.escape(article.summary))</p>"

        var header = ""
        if let img = article.imageURL ?? fallbackImageURL, !body.contains(img.absoluteString) {
            header = "<img class=\"hero\" src=\"\(HTML.escape(img.absoluteString))\">"
        }

        let date = article.date.formatted(.dateTime.day().month(.wide).year().hour().minute().locale(Locale(identifier: "fr_FR")))
        var meta = [HTML.escape(source), date]
        if let author = article.author, !author.contains("@") { meta.insert(HTML.escape(author), at: 1) }

        return """
        <!doctype html>
        <html lang="fr"><head><meta charset="utf-8">
        <meta name="color-scheme" content="light dark">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
        :root { --fg:#1d1d1f; --sub:#6e6e73; --line:#d2d2d7; --link:#0062e0; --quote:#f5f5f7; }
        @media (prefers-color-scheme: dark) {
          :root { --fg:#f5f5f7; --sub:#a1a1a6; --line:#3a3a3c; --link:#6ca8ff; --quote:#2c2c2e; }
        }
        html { background: transparent; }
        body { font-family: \(font.css); font-size: \(Int(size))px; line-height: \(lineHeight);
               color: var(--fg); max-width: 720px; margin: 0 auto; padding: 36px 32px 80px; }
        h1 { font-size: 1.9em; line-height: 1.15; letter-spacing: -0.02em; margin: 0 0 10px; }
        .meta { color: var(--sub); font-size: 0.8em; margin-bottom: 26px; padding-bottom: 18px; border-bottom: 1px solid var(--line); }
        .hero { width: 100%; border-radius: 14px; margin-bottom: 22px; }
        img, video { max-width: 100%; height: auto; border-radius: 10px; }
        a { color: var(--link); text-decoration: none; }
        a:hover { text-decoration: underline; }
        blockquote { margin: 1.2em 0; padding: 0.4em 1.1em; background: var(--quote); border-left: 3px solid var(--line); border-radius: 8px; }
        figure { margin: 1.2em 0; } figcaption { color: var(--sub); font-size: 0.8em; }
        body *:not(pre):not(code) { font-family: inherit !important; }
        pre, code { font-family: ui-monospace, 'SF Mono', monospace; font-size: 0.9em; }
        </style></head>
        <body>
        <h1>\(HTML.escape(article.title))</h1>
        <div class="meta">\(meta.joined(separator: " · "))</div>
        \(header)
        \(body)
        </body></html>
        """
    }
}
