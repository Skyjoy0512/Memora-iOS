import SwiftUI

/// The compact meeting-note row from Home: the title and one quiet metadata
/// line (time · length · folder) separated only by a hairline, with no leading
/// source icon or trailing chevron. The whole row opens the record and keeps
/// the existing swipe/context actions from `HomeView`.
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

      let metadataLayout = typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.xxs))
        : AnyLayout(HStackLayout(spacing: MemoraSpacing.xs))
      metadataLayout {
        Text(timeAndDuration)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
        if let folderName, !folderName.isEmpty {
          HStack(spacing: MemoraSpacing.xxs) {
            Text("·")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
            Image(icon: .folder, size: MemoraIconMetrics.accessory)
              .foregroundStyle(MemoraPalette.textSecondary)
            Text(folderName).lineLimit(1)
          }
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        }
        if meeting.status != .ready {
          MeetingStatusLabel(status: meeting.status)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, MemoraSpacing.md)
    .padding(.horizontal, MemoraSpacing.sm)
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

  private var timeAndDuration: String {
    var parts = [MemoraFormat.meetingTime(meeting.createdAt)]
    if meeting.duration > 0 {
      parts.append(MemoraFormat.durationLabel(meeting.duration))
    }
    return parts.joined(separator: " · ")
  }
}
