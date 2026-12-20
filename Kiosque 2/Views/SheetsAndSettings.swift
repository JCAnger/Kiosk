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
    /// Partagé avec `ReaderModePicker` : le même réglage que dans la barre latérale.
    @AppStorage("readerMode") private var readerMode: ReaderMode = .lecture

    @AppStorage("readerFont") private var font: ReaderFont = .system
    @AppStorage("readerSize") private var size: Double = 18
    @AppStorage("readerLine") private var lineHeight: Double = 1.6
    @AppStorage("autoFullText") private var autoFullText = true

    @AppStorage("refreshMinutes") private var refreshMinutes = 15
    @AppStorage("keepDays") private var keepDays = 30
    @AppStorage(CloudSyncService.enabledKey) private var iCloudSync = true

    /// Phrase d'état de la synchronisation iCloud.
    private var iCloudStatus: String {
        guard FileManager.default.ubiquityIdentityToken != nil else {
            return String(localized: "iCloud indisponible : connectez-vous dans les réglages du système.")
        }
        guard let date = store.lastCloudSync else { return String(localized: "En attente") }
        return String(localized: "Dernière synchronisation \(date.formatted(date: .omitted, time: .shortened))")
    }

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
                Section {
                    Picker("Langue des flux", selection: Bindable(store).language) {
                        ForEach(FeedLanguage.allCases) { Text($0.label).tag($0) }
                    }
                } header: {
                    Text("Langue")
                } footer: {
                    Text("Flux français ou flux anglais.")
                }
                Section("Thèmes favoris") {
                    ForEach(Theme.allCases) { theme in
                        Toggle(isOn: Binding(get: { store.isFavorite(theme) },
                                             set: { _ in store.toggleFavorite(theme) })) {
                            Label(theme.label, systemImage: theme.icon)
                        }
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
                Section("Mode de lecture") {
                    Picker("Mode par défaut", selection: $readerMode) {
                        ForEach(ReaderMode.allCases) { Text($0.label).tag($0) }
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
                    Picker("Date max de publication", selection: Bindable(store).maxAgeDays) {
                        ForEach(ArticleRules.maxAgeChoices, id: \.self) { days in
                            Text(days == 1 ? "1 jour" : "\(days) jours").tag(days)
                        }
                    }
                    Picker("Conserver les articles lus", selection: $keepDays) {
                        Text("7 jours").tag(7)
                        Text("30 jours").tag(30)
                        Text("90 jours").tag(90)
                        Text("Toujours").tag(0)
                    }
                }
                Section {
                    Toggle("Synchroniser avec iCloud", isOn: $iCloudSync)
                    if iCloudSync {
                        LabeledContent("État") { Text(iCloudStatus).foregroundStyle(.secondary) }
                    }
                } header: {
                    Text("iCloud")
                } footer: {
                    Text("Vos flux, dossiers, favoris, notes, articles lus et réglages sont partagés entre vos appareils. Le contenu des articles n’est pas synchronisé.")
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

            AboutSettings()
                .tabItem { Label("À propos", systemImage: "info.circle") }
        }
        // Réactiver la synchronisation la lance aussitôt.
        .onChange(of: iCloudSync) { _, isOn in
            if isOn { store.cloudSync?.scheduleSync() }
        }
        #if os(macOS)
        .frame(width: 520, height: 460)
        #endif
    }
}

// MARK: - À propos

/// Nom, version et slogan de l'app.
struct AboutSettings: View {
    /// Version lue dans l'Info.plist : « 1.0 (3) ».
    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "\(version) (\(build))"
    }

    var body: some View {
        Form {
            Section {
                VStack(spacing: DS.Spacing.small) {
                    Image("Logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: DS.Size.aboutLogo, height: DS.Size.aboutLogo)
                        .clipShape(RoundedRectangle(cornerRadius: DS.Size.aboutLogo * DS.Size.iconCornerRatio,
                                                    style: .continuous))
                        .accessibilityHidden(true)
                    Text(verbatim: AppInfo.name).font(.title2.bold())
                    Text("Toute l’actu, en un coup d’œil")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.Spacing.small)
                .accessibilityElement(children: .combine)
            }
            Section {
                LabeledContent("Version", value: versionText)
            }
        }
        .formStyle(.grouped)
    }
}

#Preview("À propos") {
    AboutSettings()
}
