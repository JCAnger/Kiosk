import SwiftUI

@main
struct KiosqueApp: App {
    @State private var store = LibraryStore()
    @AppStorage("appearance") private var appearance: AppearanceMode = .system
    @AppStorage("tint") private var tint: TintChoice = .blue

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .tint(tint.color)
                .preferredColorScheme(appearance.scheme)
                .frame(minWidth: 1280, minHeight: 620)
                .task { await store.start() }
        }
        .windowToolbarStyle(.unified)
        .commands { KiosqueCommands(store: store) }

        Settings {
            SettingsView()
                .environment(store)
                .tint(tint.color)
                .preferredColorScheme(appearance.scheme)
        }
    }
}

struct KiosqueCommands: Commands {
    let store: LibraryStore

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("Ajouter un flux…") { store.showAddFeed = true }
                .keyboardShortcut("n")
            Button("Nouveau dossier…") { store.showAddFolder = true }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            Divider()
            Button("Importer des flux (OPML)…") { store.showImporter = true }
            Button("Exporter les flux (OPML)…") { store.showExporter = true }
        }

        CommandMenu("Flux") {
            Button("Actualiser tout") { Task { await store.refreshAll() } }
                .keyboardShortcut("r")
            Button("Tout marquer comme lu") { store.markAllRead(in: store.sidebar ?? .all) }
                .keyboardShortcut("k", modifiers: [.command, .shift])
        }

        CommandMenu("Article") {
            Button("Article suivant") { store.select(offset: 1) }
                .keyboardShortcut("]")
            Button("Article précédent") { store.select(offset: -1) }
                .keyboardShortcut("[")
            Divider()
            Button("Marquer comme lu / non lu") {
                if let id = store.selectedArticleID { store.toggleRead(id) }
            }
            .keyboardShortcut("u", modifiers: [.command, .shift])
            Button("Ajouter aux / retirer des favoris") {
                if let id = store.selectedArticleID { store.toggleStar(id) }
            }
            .keyboardShortcut("d")
            Button("À lire plus tard") {
                if let id = store.selectedArticleID { store.toggleReadLater(id) }
            }
            .keyboardShortcut("l", modifiers: [.command, .shift])
            Divider()
            Button("Ouvrir dans le navigateur") { store.openInBrowser(store.selectedArticleID) }
                .keyboardShortcut("o")
        }
    }
}
