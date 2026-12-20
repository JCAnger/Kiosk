import SwiftUI
#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

// MARK: - Image multiplateforme

#if canImport(AppKit)
typealias PlatformImage = NSImage
#else
typealias PlatformImage = UIImage
#endif

extension Image {
    /// Crée une image SwiftUI à partir de l'image native de la plateforme (`NSImage` ou `UIImage`).
    init(platformImage: PlatformImage) {
        #if canImport(AppKit)
        self.init(nsImage: platformImage)
        #else
        self.init(uiImage: platformImage)
        #endif
    }
}

// MARK: - Informations de l'app

enum AppInfo {
    /// Nom affiché sous l'icône, lu dans l'Info.plist : il suit le réglage du projet.
    static var name: String {
        let info = Bundle.main.infoDictionary
        return info?["CFBundleDisplayName"] as? String
            ?? info?["CFBundleName"] as? String
            ?? "Kiosque"
    }
}

// MARK: - Appareil

enum DeviceKind {
    /// `true` sur iPhone seulement. La largeur compacte ne suffit pas : un iPad en multitâche
    /// peut aussi être compact, alors que la barre latérale y reste accessible autrement.
    @MainActor
    static var isPhone: Bool {
        #if canImport(UIKit) && !os(macOS)
        UIDevice.current.userInterfaceIdiom == .phone
        #else
        false
        #endif
    }
}

// MARK: - Actions système

enum SystemActions {
    /// Ouvre une adresse dans le navigateur par défaut.
    @MainActor
    static func open(_ url: URL) {
        #if canImport(AppKit)
        NSWorkspace.shared.open(url)
        #else
        UIApplication.shared.open(url)
        #endif
    }

    /// Copie un texte dans le presse-papiers.
    @MainActor
    static func copy(_ string: String) {
        #if canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(string, forType: .string)
        #else
        UIPasteboard.general.string = string
        #endif
    }
}
