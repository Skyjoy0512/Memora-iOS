import SwiftUI

/// One transcript line whose body can be corrected in place. Used by both the
/// detail's transcript section and the full transcript screen.
struct TranscriptSegmentText: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  var meetingID: UUID
  var segment: TranscriptSegment
  var showsSpeaker: Bool
  var showsTime = true
  var timeWidth: CGFloat = TranscriptTimeMetrics.compactColumnWidth
  /// Highlighted while the recording is playing this line.
  var isActive = false
  /// Set when the line's time can be played from.
  var onSeek: ((TimeInterval) -> Void)?
  var onEditSpeaker: (() -> Void)?

  var body: some View {
    let stacked = typeSize.isAccessibilitySize
    // Align the time with the first speaker line's baseline, even when a long
    // speaker name wraps to several lines. At accessibility sizes the time sits
    // above the speaker instead of competing for the same horizontal row.
    let layout = stacked
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.xs))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: MemoraSpacing.md))
    return layout {
      if showsTime { timeSlot }

      VStack(alignment: .leading, spacing: 0) {
        if showsSpeaker { speakerSlot }

        InlineMarkdownEditor(
          text: segment.text,
          placeholder: "タップして入力",
          font: MemoraTypography.readingBody,
          minHeight: 60,
          draftKey: "meeting.\(meetingID).transcript.\(segment.id)",
          allowsStructure: false,
          displayText: TranscriptReadability.cleaned(segment.text),
          onCommit: { text in
            await model.updateTranscriptSegment(meetingID: meetingID, segmentID: segment.id, text: text)
          }
        )
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.vertical, MemoraSpacing.xs)
    .padding(.horizontal, MemoraSpacing.sm)
    .background {
      if isActive {
        RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous)
          .fill(MemoraPalette.selection)
      }
    }
    .animation(reduceMotion ? nil : .smooth(duration: 0.2), value: isActive)
  }

  /// The time is tappable only when the recording can actually play from it.
  /// Both states reserve the same 44 pt slot and center the label vertically,
  /// matching the speaker slot so their text baselines align.
  @ViewBuilder
  private var timeSlot: some View {
    if let onSeek {
      Button {
        onSeek(segment.timestamp)
      } label: {
        timeText
          .frame(width: typeSize.isAccessibilitySize ? nil : timeWidth, alignment: .leading)
          .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(MemoraFormat.duration(segment.timestamp)) から再生")
    } else {
      timeText
        .frame(width: typeSize.isAccessibilitySize ? nil : timeWidth, alignment: .leading)
        .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
    }
  }

  private var timeText: some View {
    Text(MemoraFormat.duration(segment.timestamp))
      .font(MemoraTypography.metadata.monospacedDigit().weight(isActive ? .bold : .medium))
      .foregroundStyle(isActive ? MemoraPalette.textPrimary : MemoraPalette.textSecondary)
      .lineLimit(1)
      .fixedSize(horizontal: true, vertical: false)
  }

  @ViewBuilder
  private var speakerSlot: some View {
    if let onEditSpeaker {
      Button(action: onEditSpeaker) {
        speakerLabel
          .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint("話者名を編集します")
    } else {
      speakerLabel
        .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
    }
  }

  private var speakerLabel: some View {
    HStack(spacing: MemoraSpacing.xs) {
      Text(segment.speaker)
        .font(MemoraTypography.secondary.weight(.semibold))
        .fixedSize(horizontal: false, vertical: true)
      if !segment.speakerIsCertain {
        Image(icon: .questionmark, size: MemoraIconMetrics.accessory)
          .accessibilityHidden(true)
      }
    }
    .foregroundStyle(MemoraPalette.textPrimary)
  }
}
