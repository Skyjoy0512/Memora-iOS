import SwiftUI

struct ProjectRecordRow: View {
  var meeting: Meeting
  var showsReadyStatus = false
  var showsSourceIcon = true
  var reservesSelectionSpace = false
  var selectionState: Bool? = nil
  var minimumHeight: CGFloat = MemoraSpacing.rowDetailedHeight

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.xs))
      : AnyLayout(HStackLayout(alignment: .top, spacing: MemoraSpacing.md))
    let metadata = [MemoraFormat.relativeDate(meeting.createdAt), meeting.source.label]
      + (meeting.duration > 0 ? [MemoraFormat.duration(meeting.duration)] : [])
    return layout {
      if showsSourceIcon {
        Image(icon: meeting.source.icon, size: MemoraIconMetrics.glyph)
          .frame(width: MemoraIconMetrics.slot, height: MemoraIconMetrics.slot)
          .foregroundStyle(MemoraPalette.textSecondary)
          .accessibilityHidden(true)
      }
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(meeting.displayTitle)
          .font(MemoraTypography.body.weight(.medium))
          .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
          .fixedSize(horizontal: false, vertical: true)
        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          Text(metadata.joined(separator: " · "))
            .font(MemoraTypography.metadata)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
          // A swipe can still be settling when selection starts. Keep the
          // metadata's wrapping and the cell's measured height stable.
          if reservesSelectionSpace || selectionState != nil {
            Group {
              if selectionState == true {
                Image(icon: .checkmarkCircleFill, size: MemoraIconMetrics.glyph)
                  .foregroundStyle(MemoraPalette.textPrimary)
              } else {
                Color.clear
              }
            }
            .frame(width: MemoraIconMetrics.slot, height: MemoraIconMetrics.glyph)
            .accessibilityHidden(true)
          }
        }
        .foregroundStyle(MemoraPalette.textSecondary)
        if showsReadyStatus || meeting.status != .ready {
          MeetingStatusLabel(status: meeting.status)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .frame(minHeight: minimumHeight, alignment: .center)
    .fixedSize(horizontal: false, vertical: true)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }
}
