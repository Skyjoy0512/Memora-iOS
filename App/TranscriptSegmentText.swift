import SwiftUI

/// One transcript line whose body can be corrected in place. The speaker and
/// time share the line above the quote, and only the line being played gets a
/// surface behind it.
struct TranscriptSegmentText: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  var meetingID: UUID
  var segment: TranscriptSegment
  var showsSpeaker: Bool
  var showsTime = true
  /// Highlighted while the recording is playing this line.
  var isActive = false
  /// Set when the line's time can be played from.
  var onSeek: ((TimeInterval) -> Void)?
  var onEditSpeaker: (() -> Void)?

  var body: some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
      : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm))
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      if showsSpeaker || showsTime {
        layout {
          if showsSpeaker { speakerSlot }
          if showsTime { timeSlot }
        }
      }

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
  /// Keep the 44 pt target while placing it beside the speaker label.
  @ViewBuilder
  private var timeSlot: some View {
    if let onSeek {
      Button {
        onSeek(segment.timestamp)
      } label: {
        timeText
          .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(MemoraFormat.duration(segment.timestamp)) から再生")
    } else {
      timeText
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
          .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint("話者名を編集します")
    } else {
      speakerLabel
        .frame(minHeight: MemoraSpacing.touchTarget, alignment: .leading)
    }
  }

  private var speakerLabel: some View {
    HStack(spacing: MemoraSpacing.xs) {
      Text(segment.speaker)
        .font(MemoraTypography.secondary.weight(.semibold))
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .fixedSize(horizontal: false, vertical: true)
      if !segment.speakerIsCertain {
        Image(icon: .questionmark, size: MemoraIconMetrics.accessory)
          .accessibilityHidden(true)
      }
    }
    .foregroundStyle(MemoraPalette.textPrimary)
  }
}
