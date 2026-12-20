import SwiftUI

/// Écran de démarrage : logo, nom et slogan sur le fond de l'application.
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Passe à `false` quand l'écran doit disparaître (en fondu).
    @Binding var isPresented: Bool

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: DS.Spacing.medium) {
                Image("Logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: DS.Size.splashLogo, height: DS.Size.splashLogo)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Size.splashLogo * DS.Size.iconCornerRatio,
                                                style: .continuous))
                    .shadow(color: .black.opacity(0.15), radius: 16, y: 8)
                    .accessibilityHidden(true)
                Text(verbatim: AppInfo.name)
                    .font(.largeTitle.bold())
                    .foregroundStyle(.primary)
                Text("Toute l’actu, en un coup d’œil")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(DS.Spacing.large)
            .accessibilityElement(children: .combine)
        }
        // Visible dès la première image, sans fondu entrant : le chargement au lancement peut occuper
        // l'interface, et un fondu depuis 0 ferait disparaître l'écran avant qu'on ne le voie.
        .task {
            try? await Task.sleep(for: DS.Size.splashDuration)
            withAnimation(DS.Motion.animation(DS.Motion.smooth, reduceMotion: reduceMotion)) { isPresented = false }
        }
    }
}

#Preview("Clair") {
    SplashView(isPresented: .constant(true))
}

#Preview("Sombre") {
    SplashView(isPresented: .constant(true)).preferredColorScheme(.dark)
}
