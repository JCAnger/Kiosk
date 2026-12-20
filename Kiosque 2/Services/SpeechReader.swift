import AVFoundation
import NaturalLanguage
import Observation
import os

// MARK: - Texte à lire

/// Prépare le texte et la langue d'un article pour la lecture à voix haute.
enum ArticleSpeech {

    /// Titre puis texte brut de l'article. Le titre est suivi d'un point pour marquer une pause.
    ///
    /// - Parameter article: l'article à lire.
    /// - Returns: le texte complet, ou une chaîne vide s'il n'y a rien à lire.
    static func text(for article: Article) -> String {
        // Retirer les balises laisse des espaces avant la ponctuation (« mot . ») : on les efface.
        let body = HTML.summaryText(article.html ?? article.summary, limit: .max)
            .replacingOccurrences(of: "\\s+([.,)])", with: "$1", options: .regularExpression)
        let title = article.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let separator = title.last.map { ".!?…:".contains($0) } == true ? " " : ". "
        return [title, body].filter { !$0.isEmpty }.joined(separator: separator)
    }

    /// Code de langue (« fr », « en »…) du texte, ou `fallback` s'il ne se détecte pas.
    ///
    /// - Parameters:
    ///   - text: texte dont on cherche la langue.
    ///   - fallback: langue utilisée quand la détection n'aboutit pas.
    static func languageCode(of text: String, fallback: String) -> String {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(String(text.prefix(1_000)))
        return recognizer.dominantLanguage?.rawValue ?? fallback
    }
}

// MARK: - Lecteur

/// Lecture à voix haute d'un article, avec pause, reprise et arrêt.
///
/// Une seule lecture à la fois : en lancer une nouvelle arrête la précédente.
@MainActor
@Observable
final class SpeechReader: NSObject {

    enum State: Equatable {
        case idle
        case speaking(articleID: String)
        case paused(articleID: String)
    }

    private(set) var state: State = .idle

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private let logger = Logger(subsystem: "Kiosque", category: "Speech")

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Identifiant de l'article en cours de lecture ou en pause, s'il y en a un.
    var activeArticleID: String? {
        switch state {
        case .idle: return nil
        case .speaking(let id), .paused(let id): return id
        }
    }

    /// Lance la lecture, la met en pause ou la reprend selon l'état courant.
    ///
    /// - Parameters:
    ///   - article: article demandé.
    ///   - fallbackLanguage: code de langue si celle du texte n'est pas détectée.
    func toggle(_ article: Article, fallbackLanguage: String) {
        switch state {
        case .speaking(let id) where id == article.id:
            if synthesizer.pauseSpeaking(at: .word) { state = .paused(articleID: id) }
        case .paused(let id) where id == article.id:
            if synthesizer.continueSpeaking() { state = .speaking(articleID: id) }
        default:
            start(article, fallbackLanguage: fallbackLanguage)
        }
    }

    func stop() {
        guard state != .idle else { return }
        synthesizer.stopSpeaking(at: .immediate)
        state = .idle
        deactivateAudioSession()
    }

    // MARK: - Détails

    private func start(_ article: Article, fallbackLanguage: String) {
        synthesizer.stopSpeaking(at: .immediate)
        let text = ArticleSpeech.text(for: article)
        guard !text.isEmpty else { return }

        activateAudioSession()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = Self.voice(for: ArticleSpeech.languageCode(of: text, fallback: fallbackLanguage))
        state = .speaking(articleID: article.id)
        synthesizer.speak(utterance)
    }

    /// Voix du système pour une langue (« fr » donne par exemple « fr-FR »), `nil` pour la voix par défaut.
    private static func voice(for languageCode: String) -> AVSpeechSynthesisVoice? {
        if let exact = AVSpeechSynthesisVoice(language: languageCode) { return exact }
        return AVSpeechSynthesisVoice.speechVoices().first { $0.language.hasPrefix(languageCode) }
    }

    /// Sur iPhone et iPad, la lecture continue écran verrouillé et malgré le commutateur silencieux.
    private func activateAudioSession() {
        #if os(iOS)
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            logger.error("Session audio indisponible : \(error.localizedDescription, privacy: .public)")
        }
        #endif
    }

    private func deactivateAudioSession() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
}

// MARK: - AVSpeechSynthesizerDelegate

extension SpeechReader: AVSpeechSynthesizerDelegate {

    /// Fin naturelle de la lecture : on revient à l'état inactif.
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            guard self.state != .idle, !self.synthesizer.isSpeaking else { return }
            self.state = .idle
            self.deactivateAudioSession()
        }
    }
}
