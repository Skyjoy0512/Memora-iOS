import SwiftUI

/// One piece of knowledge shown with its original. The excerpt is what was
/// quoted from the record; the time is only shown when the stored evidence has
/// a real position in the audio. A row is tappable only when that position can
/// still be resolved in the original.
struct KnowledgeEvidenceRow: View {
  var evidence: KnowledgeEvidence
  var sourceTitle: String
  var onOpen: (() -> Void)? = nil

  var body: some View {
    if let onOpen {
      Button(action: onOpen) { content }
        .buttonStyle(.plain)
        .accessibilityHint("この発言の位置から音声を再生します")
    } else {
      content
    }
  }

  private var content: some View {
    HStack(alignment: .top, spacing: MemoraSpacing.sm) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(sourceTitle)
          .font(MemoraTypography.secondary.weight(.medium))
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
        Text(evidence.excerpt)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(3)
          .fixedSize(horizontal: false, vertical: true)
        HStack(spacing: MemoraSpacing.xs) {
          if let start = evidence.audioStartTime {
            Text(MemoraFormat.duration(start))
          }
          if let page = evidence.page {
            Text("p.\(page)")
          }
          if let recordedAt = evidence.recordedAt {
            Text(MemoraFormat.documentDate(recordedAt))
          }
        }
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
      }
      if onOpen != nil {
        Image(icon: .playFill, size: 13)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .accessibilityHidden(true)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(sourceTitle)。\(evidence.excerpt)")
  }
}
