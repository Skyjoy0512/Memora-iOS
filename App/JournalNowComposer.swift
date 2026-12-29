import SwiftUI

/// The place to write on today's line: type, add a photo or speak. It opens the
/// same sheet as the evening questions.
struct JournalNowComposer: View {
  var open: (JournalWriteSheet.Start) -> Void

  var body: some View {
    HStack(spacing: 0) {
      Button {
        InteractionFeedback.shared.send(.tap)
        open(.text)
      } label: {
        Text("ひとことを書く")
          .font(MemoraTypography.body)
          .foregroundStyle(.memoraQuiet)
          .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
          .contentShape(Rectangle())
      }
      .accessibilityIdentifier("journal.now.write")
      icon("写真を足す", .photo, start: .photo)
      icon("話して書く", .mic, start: .voice)
    }
    .buttonStyle(.plain)
    .padding(.leading, MemoraSpacing.lg)
    .padding(.trailing, MemoraSpacing.xs)
    .memoraTone(.suna, radius: JournalRadius.dayCard)
  }

  private func icon(_ label: LocalizedStringKey, _ icon: MemoraIcon, start: JournalWriteSheet.Start) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      open(start)
    } label: {
      Image(icon: icon, size: MemoraIconMetrics.glyph)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
    }
    .accessibilityLabel(label)
  }
}
