import SwiftUI

// MARK: - Icône d'un flux

/// Icône du site d'un flux, avec une icône système tant qu'elle n'est pas disponible.
struct FeedIconView: View {
    let host: String?
    @State private var image: PlatformImage?

    var body: some View {
        Group {
            if let image {
                Image(platformImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.icon, style: .continuous))
            } else {
                Image(systemName: "dot.radiowaves.up.forward")
                    .foregroundStyle(DS.Palette.accentBlue)
            }
        }
        .frame(width: DS.Size.feedIcon, height: DS.Size.feedIcon)
        .task(id: host) {
            guard let host, let data = await FaviconService.shared.iconData(forHost: host) else { return }
            image = PlatformImage(data: data)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Carte d'article

/// Carte de la colonne « liste » : vignette, titre, résumé, source et heure.
///
/// Les cartes ordinaires utilisent un matériau léger (peu coûteux) ; seul l'article
/// sélectionné reçoit l'effet verre, pour garder l'interface fluide sur de longues listes.
struct ArticleCard: View {
    let article: Article
    let feedTitle: String
    let thumb: ThumbnailSize
    let isSelected: Bool

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DS.Radius.card, style: .continuous)
    }

    var body: some View {
        content
            .padding(DS.Spacing.small + DS.Spacing.small / 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { background }
            .contentShape(shape)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Contenu

    private var content: some View {
        HStack(alignment: .top, spacing: DS.Spacing.small + DS.Spacing.small / 2) {
            if thumb != .none {
                ArticleImage(url: article.imageURL, pageURL: article.link)
                    .frame(width: thumb.side, height: thumb.side)
                    .clipShape(RoundedRectangle(cornerRadius: DS.Radius.button, style: .continuous))
            }
            text
        }
    }

    /// La grande vignette laisse de la hauteur au texte : une ligne de résumé de plus pour mieux juger l'article.
    private var summaryLineLimit: Int { thumb == .large ? 3 : 2 }

    private var text: some View {
        VStack(alignment: .leading, spacing: DS.Spacing.small / 2) {
            Text(article.title)
                .font(.headline)
                .foregroundStyle(article.isRead ? .secondary : .primary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            if !article.summary.isEmpty {
                Text(article.summary)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(summaryLineLimit)
            }

            HStack(spacing: DS.Spacing.small / 2) {
                if !article.isRead {
                    Circle().fill(DS.Palette.accentBlue).frame(width: DS.Size.unreadDot, height: DS.Size.unreadDot)
                }
                Text(feedTitle).lineLimit(1)
                Spacer(minLength: 0)
                if article.isStarred { Image(systemName: "star.fill").foregroundStyle(.yellow) }
                if article.isReadLater { Image(systemName: "clock.fill") }
                Text(article.date.relativeFR)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
        }
    }

    // MARK: Fond

    @ViewBuilder
    private var background: some View {
        if isSelected {
            Color.clear
                .glassSurface()
                .overlay(shape.fill(DS.Palette.accentBlue.opacity(DS.Size.selectionTint)))
                .overlay(shape.strokeBorder(DS.Palette.accentBlue.opacity(DS.Size.selectionBorder), lineWidth: 1))
        } else {
            shape.fill(.ultraThinMaterial)
        }
    }

    private var accessibilityText: String {
        var parts = [article.title, feedTitle, article.date.relativeFR]
        if !article.isRead { parts.append("non lu") }
        if article.isStarred { parts.append("favori") }
        return parts.joined(separator: ", ")
    }
}
