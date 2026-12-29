import SwiftUI

/// The last two things heard, under the voice line, so a person can see that
/// the words are arriving without opening the transcript. It shows nothing
/// until there are words, and VoiceOver reads the full transcript instead.
struct RecordingLatestWords: View {
  var service: RealtimeTranscriptionService

  var body: some View {
    let volatile = service.volatileText.trimmingCharacters(in: .whitespacesAndNewlines)
    let settled = service.history.lines.suffix(volatile.isEmpty ? 2 : 1).map(\.text)
    let words = settled + (volatile.isEmpty ? [] : [volatile])
    if !words.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        ForEach(Array(words.enumerated()), id: \.offset) { index, text in
          Text(text)
            .font(MemoraTypography.body)
            .foregroundStyle(index == words.count - 1 ? AnyShapeStyle(MemoraPalette.textPrimary) : AnyShapeStyle(.memoraQuiet))
            .lineLimit(2)
            .truncationMode(.head)
        }
      }
      .multilineTextAlignment(.leading)
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityHidden(true)
    }
  }
}
