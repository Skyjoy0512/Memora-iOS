import SwiftUI

/// The last things heard, newest at the bottom and darkest, so a person can
/// see that the words are arriving. It shows nothing until there are words,
/// and VoiceOver reads the full transcript instead.
struct RecordingLatestWords: View {
  var service: RealtimeTranscriptionService
  private static let shownLines = 4

  var body: some View {
    let volatile = service.volatileText.trimmingCharacters(in: .whitespacesAndNewlines)
    let settled = service.history.lines.suffix(volatile.isEmpty ? Self.shownLines : Self.shownLines - 1).map(\.text)
    let words = settled + (volatile.isEmpty ? [] : [volatile])
    if !words.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        ForEach(Array(words.enumerated()), id: \.offset) { index, text in
          let isNewest = index == words.count - 1
          Text(text)
            .font(isNewest ? MemoraTypography.sectionHeading : MemoraTypography.body)
            .fontWeight(.regular)
            .foregroundStyle(isNewest ? AnyShapeStyle(MemoraPalette.textPrimary) : AnyShapeStyle(.memoraQuiet))
            .lineLimit(isNewest ? 3 : 2)
            .truncationMode(.head)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .multilineTextAlignment(.leading)
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityHidden(true)
    }
  }
}
