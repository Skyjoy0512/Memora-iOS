import SwiftUI

/// Decisions, or what is still open: the statement, then why, on what terms,
/// who said it and when. The indentation is the one summaries always use.
struct NoteStatementList: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  var meetingID: UUID
  var statements: [String]
  var details: SummaryNoteDetails
  var pictures: [String: SummaryView]
  var tone: MemoraTone
  var speakers: [String]

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(statements.enumerated()), id: \.offset) { index, statement in
        VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
          row(statement)
          if let entry = details.entries[statement] {
            ForEach(Array(entry.reasons.enumerated()), id: \.offset) { _, reason in reasonRow(reason) }
            if let picture = pictures[statement] {
              SummaryViewBlock(view: picture, meetingID: meetingID, tone: tone, showsTitle: false)
                .padding(.leading, deepIndent)
                .padding(.vertical, MemoraSpacing.xs)
            }
            if !entry.sources.isEmpty { sources(entry.sources) }
          }
        }
        .padding(.vertical, MemoraSpacing.md)
        .memoraEnter()
        if index < statements.count - 1 {
          Rectangle()
            .fill(MemoraPalette.border)
            .frame(height: 1)
        }
      }
    }
  }

  private var indent: CGFloat { MemoraTypography.listIndent }
  private var deepIndent: CGFloat { indent + indent }

  private func row(_ statement: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Text("•")
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(width: indent - MemoraSpacing.sm, alignment: .leading)
        .accessibilityHidden(true)
      Text(InlineMarkdownEditor.attributed(statement))
        .fontWeight(.semibold)
        .foregroundStyle(MemoraPalette.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .font(MemoraTypography.readingBody)
  }

  private func reasonRow(_ reason: SummaryNoteDetails.Reason) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Image(icon: .arrowTurnDownRight, size: 16)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(width: indent - MemoraSpacing.sm)
        .accessibilityHidden(true)
      Text("\(reason.label)：\(reason.text)")
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineSpacing(MemoraSpacing.xxs)
        .fixedSize(horizontal: false, vertical: true)
    }
    .font(MemoraTypography.secondary)
    .padding(.leading, indent)
  }

  private func sources(_ sources: [SummaryNoteDetails.Source]) -> some View {
    HStack(spacing: MemoraSpacing.lg) {
      ForEach(sources) { source in
        Button {
          model.openTranscript(of: meetingID, at: source.segmentID)
        } label: {
          HStack(spacing: MemoraSpacing.xs + MemoraSpacing.xxs) {
            MeetingSpeakerFace(name: source.speaker, among: speakers, size: 22, photoData: photo(of: source.speaker))
            Text(MinutesDateFormat.clock(source.time))
              .font(MemoraTypography.metadata)
              .monospacedDigit()
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          .frame(minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(source.speaker)の発言、\(MinutesDateFormat.clock(source.time))")
        .accessibilityHint("文字起こしのその場所を開きます")
      }
    }
    .padding(.leading, deepIndent)
    // The buttons keep their full height without opening a gap in the list.
    .padding(.vertical, -MemoraSpacing.sm)
  }

  private func photo(of speaker: String) -> Data? {
    model.participants(in: meetingID).first { $0.name == speaker }?.photoData
  }
}
