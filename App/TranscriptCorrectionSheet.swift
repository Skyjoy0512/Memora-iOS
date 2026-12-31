import SwiftUI

/// After one word is corrected: the other places it was heard the same way,
/// and whether later recordings should get it right by themselves.
struct TranscriptCorrectionSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var meetingID: UUID
  var change: TranscriptWordChange
  @State private var excluded: Set<UUID> = []
  @State private var remembers = true
  @State private var showsAll = false
  @State private var isSaving = false
  @State private var didFail = false

  private static let shownLines = 3

  var body: some View {
    let others = TranscriptWordChange.segments(
      in: model.meeting(id: meetingID)?.transcript ?? [], containing: change.heard, except: change.segmentID)
    let chosen = others.filter { !excluded.contains($0.id) }
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
            Text(change.heard)
              .font(MemoraTypography.noteTitle)
              .strikethrough()
              .foregroundStyle(MemoraPalette.textSecondary)
              .accessibilityLabel("直す前、\(change.heard)")
            Text(change.correct)
              .memoraCalmTitle(30)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityLabel("直したあと、\(change.correct)")
          }
          .fixedSize(horizontal: false, vertical: true)

          if !others.isEmpty { list(others) }

          Toggle(isOn: $remembers) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("次の録音からも直す")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Text("用語集に「\(change.correct)」を入れます")
                .font(MemoraTypography.secondary)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
          }
          .tint(MemoraPalette.switchOn)
          .accessibilityIdentifier("transcript.correction.remember")

          if didFail {
            Text("直せませんでした。もう一度お試しください。")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.danger)
          }
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .background(MemoraPalette.background)
      .safeAreaInset(edge: .bottom, spacing: 0) {
        HStack(spacing: MemoraSpacing.md) {
          if !others.isEmpty {
            Button("ここだけ") { save([]) }
              .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 52))
          }
          Button { save(chosen.map(\.id)) } label: {
            // The line that was just edited is already right; it still counts.
            Text(others.isEmpty ? "これでいい" : "\(chosen.count + 1)か所を直す").frame(maxWidth: .infinity)
          }
          .buttonStyle(MemoraButtonStyle(height: 52))
          .accessibilityIdentifier("transcript.correction.save")
        }
        .disabled(isSaving)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.md)
        .background(MemoraPalette.background)
      }
      .navigationTitle("言葉を直す")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraScreenEntrance()
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
  }

  private func list(_ others: [TranscriptSegment]) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text("同じ言葉がほかに\(others.count)か所")
        .font(MemoraTypography.sectionHeading)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      VStack(alignment: .leading, spacing: 0) {
        ForEach(showsAll ? others : Array(others.prefix(Self.shownLines))) { segment in
          Toggle(isOn: Binding(
            get: { !excluded.contains(segment.id) },
            set: { if $0 { excluded.remove(segment.id) } else { excluded.insert(segment.id) } }
          )) {
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              MemoraSearchHighlight.text(excerpt(segment.text), query: change.heard)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(2)
              Text("\(MinutesDateFormat.clock(segment.timestamp)) \(segment.speaker)")
                .font(MemoraTypography.fact)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
          }
          .tint(MemoraPalette.switchOn)
          .padding(.vertical, MemoraSpacing.md)
          if segment.id != others.last?.id { MemoraRowDivider() }
        }
        if !showsAll, others.count > Self.shownLines {
          Button("あと\(others.count - Self.shownLines)か所") { showsAll = true }
            .buttonStyle(.plain)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
            .contentShape(Rectangle())
        }
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.vertical, MemoraSpacing.xs)
      .memoraCard()
    }
  }

  /// Starts near the word, so it is seen without opening the line.
  private func excerpt(_ text: String) -> String {
    guard let range = text.range(of: change.heard),
          text.distance(from: text.startIndex, to: range.lowerBound) > 14 else { return text }
    return "…" + text[text.index(range.lowerBound, offsetBy: -10)...]
  }

  private func save(_ segmentIDs: [UUID]) {
    isSaving = true
    didFail = false
    Task {
      let stored = await model.correctTranscriptWord(change, in: meetingID, segmentIDs: Set(segmentIDs), remembers: remembers)
      isSaving = false
      guard stored else { didFail = true; return }
      InteractionFeedback.shared.send(.success)
      dismiss()
    }
  }
}
