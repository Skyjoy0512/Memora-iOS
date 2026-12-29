import SwiftUI

/// The records an answer was built from. Each answer surface keeps its own
/// container, navigation and glyphs, but the row itself reads the same way.
enum AIAnswerSourceViews {
  /// Names the record before its stored lines, so a spoken source says what it
  /// is without the visual header being repeated.
  static func spokenLabel(for source: AIChatSource) -> String {
    var parts = ["AIに渡した資料: \(source.title)"]
    parts.append(contentsOf: source.excerpts.map { MemoraFormat.duration($0.start) + "、" + $0.text })
    return parts.joined(separator: "、")
  }

  /// `12/18(金) 16:20` — the stored record time in the compact answer format.
  static func stamp(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "M/d(E) H:mm"
    return formatter.string(from: date)
  }

  /// `今日見ました` or the stored day, for a web source row.
  static func seen(_ date: Date) -> String {
    let calendar = Calendar.current
    if calendar.isDateInToday(date) { return "今日見ました" }
    if calendar.isDateInYesterday(date) { return "昨日見ました" }
    return MemoraFormat.shortDate(date) + "に見ました"
  }

  struct SectionTitle: View {
    var title: String

    var body: some View {
      Text(title)
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .padding(.horizontal, MemoraSpacing.xs)
        .accessibilityAddTraits(.isHeader)
    }
  }
}

extension AIAnswerSourceViews {
  /// A source row on a white card. `number` is shown only when the answer
  /// numbers its citations (web research).
  struct RecordRow: View {
    var title: String
    var dateText: String
    var number: Int? = nil
    var icon: MemoraIcon = .docRichtext
    var fileKind: MemoraFileKind? = nil
    var titleFont: Font = MemoraTypography.rowTitle

    @Environment(\.memoraAuroraActive) private var auroraActive
    var body: some View {
      HStack(spacing: MemoraSpacing.md) {
        if let number {
          Text("\(number)")
            .font(MemoraTypography.metadata)
            .foregroundStyle(memoraAuroraSecondary(auroraActive))
            .monospacedDigit()
            .frame(minWidth: MemoraSpacing.md, alignment: .leading)
        }
        Group {
          if let fileKind {
            MemoraFileIcon(kind: fileKind, size: 20)
          } else {
            Image(icon: icon, size: MemoraIconMetrics.glyph)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
        }
        .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(title)
            .font(titleFont)
            .foregroundStyle(MemoraPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
          Text(dateText)
            .font(MemoraTypography.metadata)
            .foregroundStyle(memoraAuroraSecondary(auroraActive))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        MemoraDisclosureArrow()
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.sm)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
      .contentShape(Rectangle())
    }
  }

  /// A record the answer was built from, on the colour of its folder.
  struct RecordCard: View {
    var title: String
    var dateText: String
    var number: Int?
    var tone: MemoraTone
    var symbol: String?

    var body: some View {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        Text(title)
          .font(MemoraTypography.rowTitle)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
          .frame(maxWidth: .infinity, alignment: .leading)
        Spacer(minLength: MemoraSpacing.xs)
        HStack(alignment: .bottom, spacing: MemoraSpacing.xs) {
          if let symbol {
            MemoraFolderGlyph(symbol: FolderIcon.resolve(symbol).rawValue, size: 28)
          } else {
            Image(icon: .waveform, size: 26).accessibilityHidden(true)
          }
          Spacer(minLength: 0)
          Text([number.map(String.init), dateText].compactMap { $0 }.joined(separator: " · "))
            .font(MemoraTypography.metadata)
            .foregroundStyle(.memoraQuiet)
            .multilineTextAlignment(.trailing)
        }
      }
      .padding(MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
      .memoraTone(tone, radius: MemoraRadius.source)
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.source, style: .continuous))
    }
  }

  /// A web result row, numbered to match the inline citation markers.
  struct WebRow: View {
    var source: WebResearchSource
    var number: Int?
    var showsDisclosureArrow = true

    @Environment(\.memoraAuroraActive) private var auroraActive
    var body: some View {
      HStack(spacing: MemoraSpacing.md) {
        if let number {
          Text("\(number)")
            .font(MemoraTypography.metadata)
            .foregroundStyle(memoraAuroraSecondary(auroraActive))
            .monospacedDigit()
            .frame(minWidth: MemoraSpacing.md, alignment: .leading)
        }
        Image(icon: .gCircle, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textPrimary)
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(source.title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
          Text((source.url.host ?? "Web") + " · " + AIAnswerSourceViews.seen(source.retrievedAt))
            .font(MemoraTypography.metadata)
            .foregroundStyle(memoraAuroraSecondary(auroraActive))
            .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if showsDisclosureArrow {
          MemoraDisclosureArrow()
        }
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.sm)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
      .contentShape(Rectangle())
    }
  }

  /// Rounded card that clips pressed row highlights to its corners.
  struct SourceCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        content()
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(MemoraPalette.card)
      .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
  }

  struct Header: View {
    var source: AIChatSource
    var icon: MemoraIcon
    var iconSize: CGFloat
    var spacing: CGFloat
    var fontWeight: Font.Weight
    var lineLimit: Int?
    var spacerMinLength: CGFloat?
    var trailingIcon: MemoraIcon
    var trailingIconSize: CGFloat

    var body: some View {
      HStack(spacing: spacing) {
        Image(icon: icon, size: iconSize)
        Text(source.title)
          .font(MemoraTypography.body.weight(fontWeight))
          .lineLimit(lineLimit)
        Spacer(minLength: spacerMinLength)
        Image(icon: trailingIcon, size: trailingIconSize)
      }
      .foregroundStyle(MemoraPalette.textPrimary)
    }
  }

  struct ExcerptRow: View {
    var excerpt: AIChatSource.Excerpt

    @Environment(\.memoraAuroraActive) private var auroraActive
    var body: some View {
      HStack(alignment: .top, spacing: MemoraSpacing.sm) {
        Text(MemoraFormat.duration(excerpt.start))
          .font(MemoraTypography.metadata.monospacedDigit())
          .foregroundStyle(memoraAuroraSecondary(auroraActive))
        Text(excerpt.text)
          .font(MemoraTypography.metadata)
          .foregroundStyle(memoraAuroraSecondary(auroraActive))
          .lineLimit(2)
        Spacer(minLength: 0)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
