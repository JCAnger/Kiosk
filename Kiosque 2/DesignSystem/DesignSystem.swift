import SwiftUI

/// Valeurs centralisées du design system : aucune couleur ni taille en dur dans les vues.
enum DS {

    // MARK: Couleurs (Asset Catalog, variantes claire et sombre)

    enum Palette {
        /// Pastel : réservé aux fonds et aux grandes surfaces, jamais au texte.
        static let pastelBlue = Color("PastelBlue")
        static let pastelGreen = Color("PastelGreen")
        /// Accents : boutons, liens, éléments interactifs et états positifs.
        static let accentBlue = Color("AccentBlue")
        static let accentGreen = Color("AccentGreen")
    }

    // MARK: Espacements (multiples de 8)

    enum Spacing {
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
        static let extraLarge: CGFloat = 32
    }

    // MARK: Rayons (style .continuous)

    enum Radius {
        static let card: CGFloat = 16
        static let button: CGFloat = 12
        /// Petites icônes (logos de flux).
        static let icon: CGFloat = 6
    }

    // MARK: Tailles

    enum Size {
        /// Zone tactile minimale recommandée.
        static let minHitTarget: CGFloat = 44
        static let feedIcon: CGFloat = 24
        static let pressedScale: CGFloat = 0.97
        /// Largeur de la colonne « Dernières actualités ».
        static let railWidth: CGFloat = 360
        /// Largeur de la colonne « Thèmes favoris ».
        static let favoritesWidth: CGFloat = 300
        /// Largeur minimale, en pixels, des images des actus proches avant de chercher mieux sur la page.
        static let relatedImageMinPixelWidth = 640
        /// Rapport largeur / hauteur des photos « Dans le même thème » (rectangle peu haut).
        static let relatedImageAspectRatio: CGFloat = 2
        static let unreadDot: CGFloat = 8
        /// Écran de démarrage : taille du logo, échelle de départ et durée d'affichage.
        static let splashLogo: CGFloat = 128
        /// Logo de l'onglet « À propos » des Réglages.
        static let aboutLogo: CGFloat = 80
        static let splashDuration: Duration = .seconds(2)
        /// Proportion du rayon des coins d'une icône d'app par rapport à son côté.
        static let iconCornerRatio: CGFloat = 0.225
        /// Opacités du fond et du contour d'une carte sélectionnée.
        static let selectionTint: Double = 0.14
        static let selectionBorder: Double = 0.45
    }

    // MARK: Animations

    enum Motion {
        static let smooth = Animation.smooth
        static let spring = Animation.spring(duration: 0.4, bounce: 0.15)
        /// Remplacement des mouvements par un simple fondu quand « Réduire les animations » est activé.
        static let fade = Animation.easeInOut(duration: 0.2)

        static func animation(_ base: Animation = spring, reduceMotion: Bool) -> Animation {
            reduceMotion ? fade : base
        }
    }
}

// MARK: - Fond de l'application

/// Dégradé très doux du bleu pastel vers le vert pastel, posé sur le fond système
/// pour que le verre des surfaces ait quelque chose à réfracter.
struct AppBackground: View {
    var body: some View {
        ZStack {
            #if os(macOS)
            Color(nsColor: .windowBackgroundColor)
            #else
            Color(uiColor: .systemBackground)
            #endif
            LinearGradient(
                colors: [DS.Palette.pastelBlue.opacity(0.55), DS.Palette.pastelGreen.opacity(0.55)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .ignoresSafeArea()
    }
}

// MARK: - Surfaces en verre

extension View {

    /// Surface translucide : Liquid Glass sur macOS 26 et plus, matériau fin en dessous.
    ///
    /// - Parameters:
    ///   - cornerRadius: rayon des coins, en style `.continuous`.
    ///   - interactive: active les réactions du verre au toucher (macOS 26 et plus).
    @ViewBuilder
    func glassSurface(cornerRadius: CGFloat = DS.Radius.card, interactive: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26, iOS 26, *) {
            self.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        } else {
            // Ombre douce et diffuse, jamais dure.
            self.background(.ultraThinMaterial, in: shape)
                .overlay(shape.strokeBorder(.white.opacity(0.18), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        }
    }
}

// MARK: - Retour visuel au toucher

/// Légère mise à l'échelle à la pression, sans effet brusque.
struct PressableStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? DS.Size.pressedScale : 1)
            .animation(DS.Motion.animation(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
