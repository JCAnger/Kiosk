import Foundation

/// Petits outils HTML/texte (sans dépendance externe).
enum HTML {

    // MARK: Expressions régulières

    static func regex(_ pattern: String, in s: String) -> [[String]] {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return [] }
        let ns = s as NSString
        return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).map { m in
            (0..<m.numberOfRanges).map { i in
                m.range(at: i).location == NSNotFound ? "" : ns.substring(with: m.range(at: i))
            }
        }
    }

    static func replace(_ pattern: String, in s: String, with template: String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return s }
        return re.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: (s as NSString).length), withTemplate: template)
    }

    // MARK: Texte

    static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static let named: [String: String] = [
        "&nbsp;": " ", "&lt;": "<", "&gt;": ">", "&quot;": "\"", "&apos;": "'",
        "&rsquo;": "’", "&lsquo;": "‘", "&ldquo;": "“", "&rdquo;": "”",
        "&laquo;": "«", "&raquo;": "»", "&hellip;": "…", "&ndash;": "–", "&mdash;": "—",
        "&eacute;": "é", "&egrave;": "è", "&agrave;": "à", "&ccedil;": "ç", "&ecirc;": "ê",
        "&euro;": "€"
    ]

    static func decode(_ s: String) -> String {
        guard s.contains("&") else { return s }
        var r = s
        // Entités numériques : &#233; et &#xE9;
        if let re = try? NSRegularExpression(pattern: "&#([xX]?)([0-9A-Fa-f]+);") {
            let ns = r as NSString
            let out = NSMutableString(string: r)
            for m in re.matches(in: r, range: NSRange(location: 0, length: ns.length)).reversed() {
                let isHex = ns.substring(with: m.range(at: 1)).lowercased() == "x"
                let digits = ns.substring(with: m.range(at: 2))
                if let code = UInt32(digits, radix: isHex ? 16 : 10), let scalar = Unicode.Scalar(code) {
                    out.replaceCharacters(in: m.range, with: String(Character(scalar)))
                }
            }
            r = out as String
        }
        for (k, v) in named { r = r.replacingOccurrences(of: k, with: v) }
        return r.replacingOccurrences(of: "&amp;", with: "&")   // en dernier
    }

    /// Texte brut d'un fragment HTML (une seule ligne, tronqué).
    static func summaryText(_ html: String, limit: Int) -> String {
        var s = replace("<(script|style)[^>]*>.*?</\\1>", in: html, with: " ")
        s = replace("<[^>]+>", in: s, with: " ")
        s = decode(s)
        s = replace("\\s+", in: s, with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
        if s.count > limit { s = String(s.prefix(limit)).trimmingCharacters(in: .whitespaces) + "…" }
        return s
    }

    static func plain(_ html: String) -> String { summaryText(html, limit: 10_000) }

    // MARK: Images

    static func firstImage(in html: String) -> URL? {
        for m in regex("<img[^>]+src\\s*=\\s*[\"']([^\"']+)[\"']", in: html) {
            let src = decode(m[1])
            if src.hasPrefix("data:") || src.lowercased().contains("pixel") || src.lowercased().hasSuffix(".gif") { continue }
            if let u = URL(string: src), u.scheme?.hasPrefix("http") == true { return u }
        }
        return nil
    }

    // MARK: Texte intégral (extraction simple, de type « mode lecture »)

    /// Approximation volontairement simple : garde les paragraphes, intertitres,
    /// citations, listes et figures du bloc <article> (ou <main>).
    static func extractReadable(_ page: String, base: URL) -> String? {
        var s = page
        for tag in ["script", "style", "nav", "aside", "footer", "form", "noscript", "svg", "iframe", "header", "button"] {
            s = replace("<\(tag)[\\s>].*?</\(tag)>", in: s, with: "")
        }
        var container = s
        let articles = regex("<article[\\s>].*?</article>", in: s).map { $0[0] }
        if let best = articles.max(by: { $0.count < $1.count }) {
            container = best
        } else if let main = regex("<main[\\s>].*?</main>", in: s).first {
            container = main[0]
        }

        var parts: [String] = []
        var textLength = 0
        for block in regex("<(p|h2|h3|blockquote|ul|ol|figure)(\\s[^>]*)?>.*?</\\1>", in: container) {
            let tag = block[1].lowercased()
            if tag == "figure" {
                if firstImage(in: block[0]) != nil { parts.append(block[0]) }
                continue
            }
            let plainText = plain(block[0])
            if plainText.count < 40 && tag != "h2" && tag != "h3" { continue }
            parts.append(block[0])
            textLength += plainText.count
        }
        guard textLength > 300 else { return nil }

        var html = parts.joined(separator: "\n")
        html = replace("\\sstyle\\s*=\\s*\"[^\"]*\"", in: html, with: "")
        html = replace("\\s(class|id|srcset|sizes|width|height)\\s*=\\s*\"[^\"]*\"", in: html, with: "")
        return absolutize(html, base: base)
    }

    /// Rend absolues les adresses src/href relatives.
    static func absolutize(_ html: String, base: URL) -> String {
        guard let re = try? NSRegularExpression(pattern: "(src|href)\\s*=\\s*\"([^\"]*)\"", options: [.caseInsensitive]) else { return html }
        let ns = html as NSString
        let out = NSMutableString(string: html)
        for m in re.matches(in: html, range: NSRange(location: 0, length: ns.length)).reversed() {
            let attr = ns.substring(with: m.range(at: 1))
            let value = ns.substring(with: m.range(at: 2))
            guard let url = URL(string: value, relativeTo: base)?.absoluteURL else { continue }
            out.replaceCharacters(in: m.range, with: "\(attr)=\"\(url.absoluteString)\"")
        }
        return out as String
    }
}
