import SwiftUI

// MARK: - Ajouter un flux

/// Ajout par adresse : celle d'un flux RSS/Atom, ou simplement d'un site.
struct AddFeedSheet: View {
    @Environment(LibraryStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var input = ""
    @State private var folderID: UUID?
    @State private var busy = false
    @State private var errorText: String?

    private var canAdd: Bool { !input.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Ajouter un flux").font(.title2.bold())

            Text("Collez l’adresse d’un flux RSS/Atom, ou simplement celle d’un site : Kiosque cherche le flux automatiquement.")
                .foregroundStyle(.secondary)

            TextField("https://www.exemple.fr", text: $input)
                .textFieldStyle(.roundedBorder)
                .onSubmit(add)

            Picker("Dossier", selection: $folderID) {
                Text("Aucun").tag(UUID?.none)
                ForEach(store.folders) { Text($0.name).tag(UUID?.some($0.id)) }
            }

            if let errorText {
                Text(errorText).font(.callout).foregroundStyle(.red)
            }

            HStack {
                if busy { ProgressView().controlSize(.small) }
                Spacer()
                Button("Annuler", role: .cancel) { dismiss() }
                Button("Ajouter", action: add)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canAdd || busy)
            }
        }
        .padding(20)
        .frame(width: 460)
    }

    private func add() {
        guard !busy, canAdd else { return }
        busy = true
        errorText = nil
        Task {
            do {
                try await store.addFeed(from: input, folderID: folderID)
                dismiss()
            } catch {
                errorText = error.localizedDescription
            }
            busy = false
        }
    }
}

// MARK: - Nouveau dossier

struct AddFolderSheet: View {
    @Environment(LibraryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Nouveau dossier").font(.title3.bold())
            TextField("Nom du dossier", text: $name)
                .textFieldStyle(.roundedBorder)
                .onSubmit(create)
            HStack {
                Spacer()
                Button("Annuler", role: .cancel) { dismiss() }
                Button("Créer", action: create)
                    .keyboardShortcut(.defaultAction)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 360)
    }

    private func create() {
        store.addFolder(named: name)
        dismiss()
    }
}

// MARK: - Réglages (⌘,)

struct SettingsView: View {
    @Environment(LibraryStore.self) private var store

    @AppStorage("appearance") private var appearance: AppearanceMode = .system
    @AppStorage("tint") private var tint: TintChoice = .blue
    @AppStorage("displayMode") private var displayMode: DisplayMode = .liste
    @AppStorage("thumbnailSize") private var thumb: ThumbnailSize = .medium

    @AppStorage("readerFont") private var font: ReaderFont = .system
    @AppStorage("readerSize") private var size: Double = 18
    @AppStorage("readerLine") private var lineHeight: Double = 1.6
    @AppStorage("autoFullText") private var autoFullText = true

    @AppStorage("refreshMinutes") private var refreshMinutes = 15
    @AppStorage("keepDays") private var keepDays = 30

    var body: some View {
        TabView {
            Form {
                Section("Thème") {
                    Picker("Apparence", selection: $appearance) {
                        ForEach(AppearanceMode.allCases) { Text($0.label).tag($0) }
                    }
                    LabeledContent("Couleur d’accent") {
                        HStack(spacing: 8) {
                            ForEach(TintChoice.allCases) { choice in
                                Button { tint = choice } label: {
                                    Circle()
                                        .fill(choice.color)
                                        .frame(width: 22, height: 22)
                                        .overlay {
                                            if tint == choice {
                                                Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white)
                                            }
                                        }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                Section("Articles") {
                    Picker("Affichage par défaut", selection: $displayMode) {
                        ForEach(DisplayMode.allCases) { Text($0.label).tag($0) }
                    }
                    Picker("Vignettes", selection: $thumb) {
                        ForEach(ThumbnailSize.allCases) { Text($0.label).tag($0) }
                    }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("Affichage", systemImage: "paintbrush") }

            Form {
                Section("Typographie") {
                    Picker("Police", selection: $font) {
                        ForEach(ReaderFont.allCases) { Text($0.label).tag($0) }
                    }
                    LabeledContent("Taille : \(Int(size)) pt") {
                        Slider(value: $size, in: 14...26, step: 1).frame(width: 200)
                    }
                    LabeledContent("Interligne : \(String(format: "%.1f", lineHeight))") {
                        Slider(value: $lineHeight, in: 1.3...2.0, step: 0.1).frame(width: 200)
                    }
                }
                Section("Texte intégral") {
                    Toggle("Charger automatiquement l’article complet quand le flux ne donne qu’un extrait", isOn: $autoFullText)
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("Lecture", systemImage: "text.alignleft") }

            Form {
                Section("Actualisation") {
                    Picker("Actualiser", selection: $refreshMinutes) {
                        Text("Toutes les 5 minutes").tag(5)
                        Text("Toutes les 15 minutes").tag(15)
                        Text("Toutes les 30 minutes").tag(30)
                        Text("Toutes les heures").tag(60)
                        Text("Manuellement").tag(0)
                    }
                    Picker("Conserver les articles lus", selection: $keepDays) {
                        Text("7 jours").tag(7)
                        Text("30 jours").tag(30)
                        Text("90 jours").tag(90)
                        Text("Toujours").tag(0)
                    }
                }
                Section("Sauvegarde") {
                    HStack {
                        Button("Importer un fichier OPML…") { store.showImporter = true }
                        Button("Exporter mes flux (OPML)…") { store.showExporter = true }
                    }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label("Flux", systemImage: "dot.radiowaves.up.forward") }
        }
        .frame(width: 520, height: 380)
    }
}
