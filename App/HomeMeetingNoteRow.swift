import SwiftUI

/// The compact meeting-note row from Home: the title and one quiet metadata
/// line (time · length · folder · status) separated only by a hairline, with
/// no leading source icon or trailing chevron. The whole row opens the record
/// and keeps the existing swipe/context actions from `HomeView`.
struct HomeMeetingNoteRow: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meeting: Meeting
  var folderName: String?
  var isNewArrival = false
  var highlighted = false
  @State private var hasEntered = false

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(meeting.displayTitle)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)

      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          metadataText(timeText)
          if let durationText { metadataText(durationText) }
          if let folderName, !folderName.isEmpty { folderLabel(folderName) }
          if meeting.status != .ready { MeetingStatusLabel(status: meeting.status) }
        }
      } else {
        HStack(spacing: MemoraSpacing.xs) {
          metadataText(timeText)
          if let durationText {
            metadataSeparator
            metadataText(durationText)
          }
          if let folderName, !folderName.isEmpty {
            metadataSeparator
            folderLabel(folderName)
          }
          if meeting.status != .ready {
            metadataSeparator
            MeetingStatusLabel(status: meeting.status)
          }
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, MemoraSpacing.md)
    .background {
      if highlighted {
        RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous)
          .fill(MemoraPalette.selection)
          .padding(.horizontal, -MemoraSpacing.sm)
      }
    }
    .offset(y: isNewArrival && !hasEntered ? -14 : 0)
    .scaleEffect(x: 1, y: isNewArrival && !hasEntered ? 0.6 : 1, anchor: .top)
    .opacity(isNewArrival && !hasEntered ? 0 : 1)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityHint("開きます")
    .onAppear {
      guard !hasEntered else { return }
      guard isNewArrival, !reduceMotion else { hasEntered = true; return }
      withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) {
        hasEntered = true
      }
    }
  }

  private func metadataText(_ value: String) -> some View {
    Text(value)
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
  }

  private var metadataSeparator: some View {
    Text("·")
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
      .accessibilityHidden(true)
  }

  private func folderLabel(_ name: String) -> some View {
    HStack(spacing: MemoraSpacing.xs) {
      Image(icon: .folder, size: MemoraIconMetrics.accessory)
        .foregroundStyle(MemoraPalette.textSecondary)
        .accessibilityHidden(true)
      Text(name)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineLimit(1)
        .fixedSize(horizontal: false, vertical: true)
    }
  }

  private var timeText: String {
    MemoraFormat.meetingTime(meeting.createdAt)
  }

  private var durationText: String? {
    meeting.duration > 0 ? MemoraFormat.durationLabel(meeting.duration) : nil
  }
}
