import SwiftUI

/// One piece of knowledge shown with its original. The excerpt is what was
/// quoted from the record; the time is only shown when the stored evidence has
/// a real position in the audio.
struct KnowledgeEvidenceRow: View {
  var evidence: KnowledgeEvidence
  var sourceTitle: String

  var body: some View {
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
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(sourceTitle)。\(evidence.excerpt)")
  }
}
