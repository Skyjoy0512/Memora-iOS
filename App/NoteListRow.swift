import SwiftUI

/// The one note row on Home, in a folder, in Library search and on a person.
/// The title carries the date prefix; metadata, status and folder stay quiet;
/// only a finished summary shows its opening preview.
struct NoteListRow: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var meeting: Meeting
  var folderName: String?
  var folderTone: MemoraTone = .suna
  var isSelecting = false
  var isSelected = false
  var highlightQuery = ""
  var sharedBy: String?
  var isNewArrival = false
  var highlighted = false
  var onSelect: (() -> Void)? = nil
  var drawsSelectionBackground = true

  @State private var hasEntered = false

  var body: some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(HStackLayout(alignment: .top, spacing: MemoraSpacing.md))
      : AnyLayout(HStackLayout(alignment: .top, spacing: MemoraSpacing.md))
    layout {
      if isSelecting {
        selectionMark
      }
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        MemoraSearchHighlight.text(meeting.datedListTitle, query: highlightQuery)
          .font(MemoraTypography.body.weight(.bold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)

        Text(scheduleText)
          .font(MemoraTypography.fact)
          .foregroundStyle(secondaryColor)
          .fixedSize(horizontal: false, vertical: true)

        statusAndFolder
          .padding(.vertical, MemoraSpacing.xs)

        if let sharedBy {
          SharedOwnerBadge(ownerName: sharedBy)
        }

        if meeting.status == .ready, !meeting.shortSummaryPreview.isEmpty {
          MemoraSearchHighlight.text(meeting.shortSummaryPreview, query: highlightQuery)
            .font(MemoraTypography.secondary)
            .foregroundStyle(secondaryColor)
            .lineLimit(typeSize.isAccessibilitySize ? 4 : 2)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.vertical, MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background {
      if isSelected && isSelecting && drawsSelectionBackground {
        MemoraPalette.selection
          .padding(.horizontal, -MemoraSpacing.screen)
      }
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
    .accessibilityLabel(accessibilityText)
    .accessibilityValue(isSelecting ? (isSelected ? "選択済み" : "未選択") : "")
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    .accessibilityHint(isSelecting ? "タップして選択を切り替えます" : "開きます")
    .accessibilityAction(named: "選ぶ") {
      onSelect?()
    }
    .onAppear {
      guard !hasEntered else { return }
      guard isNewArrival, !reduceMotion else { hasEntered = true; return }
      withAnimation(reduceMotion ? nil : .easeOut(duration: 0.35)) {
        hasEntered = true
      }
    }
  }

  private var selectionMark: some View {
    Image(icon: isSelected ? .checkmarkCircleFill : .circle, size: MemoraIconMetrics.glyph)
      .foregroundStyle(isSelected ? MemoraPalette.textPrimary : MemoraPalette.listSecondary)
      .scaleEffect(isSelected ? 1.08 : 1)
      .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
      .padding(.top, -MemoraSpacing.md)
      .padding(.leading, -MemoraSpacing.md)
      .accessibilityHidden(true)
  }

  private var secondaryColor: Color {
    isSelected && isSelecting ? MemoraPalette.selectedListSecondary : MemoraPalette.listSecondary
  }

  private var scheduleText: String {
    var parts = ["\(MinutesDateFormat.shortDateTime(meeting.recordingDate))"]
    if meeting.duration > 0 { parts.append(MemoraFormat.durationLabel(meeting.duration)) }
    return parts.joined(separator: " · ")
  }

  @ViewBuilder private var statusAndFolder: some View {
    let status = statusPresentation
    let folder = folderName.flatMap { $0.isEmpty ? nil : $0 }
    if typeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        statusChip(status)
        if meeting.source == .appleWatch { watchLabel }
        if let folder { folderLabel(folder) }
      }
    } else {
      HStack(alignment: .center, spacing: MemoraSpacing.sm) {
        statusChip(status)
        if meeting.source == .appleWatch { watchLabel }
        if let folder { folderLabel(folder) }
      }
    }
  }

  private func statusChip(_ status: StatusPresentation) -> some View {
    HStack(spacing: MemoraSpacing.xs) {
      if status.showsSpinner {
        MemoraSpinner(size: 12, label: LocalizedStringKey(status.title), immediate: true)
      } else if let icon = status.icon {
        Image(icon: icon, size: 12)
          .accessibilityHidden(true)
      }
      Text(status.title)
        .font(MemoraTypography.metadata.weight(.medium))
        .lineLimit(1)
    }
    .foregroundStyle(status.color ?? MemoraPalette.statusChipText)
    .padding(.horizontal, MemoraSpacing.sm)
    .padding(.vertical, MemoraSpacing.xxs)
    .frame(minHeight: 24)
    .background(MemoraPalette.statusChipBackground,
                in: RoundedRectangle(cornerRadius: MemoraRadius.small, style: .continuous))
  }

  private var watchLabel: some View {
    Text("Apple Watch")
      .font(MemoraTypography.metadata)
      .foregroundStyle(secondaryColor)
      .lineLimit(1)
  }

  private func folderLabel(_ name: String) -> some View {
    HStack(spacing: MemoraSpacing.xs) {
      MemoraToneDot(tone: folderTone)
      Text(name)
        .font(MemoraTypography.metadata)
        .foregroundStyle(secondaryColor)
        .lineLimit(1)
    }
  }

  private var statusPresentation: StatusPresentation {
    switch meeting.status {
    case .ready:
      return StatusPresentation(title: "要約済み", icon: .checkmark)
    case .waitingForTranscription:
      return StatusPresentation(title: "文字起こし前")
    case .waitingForSummary:
      if let job = model.pendingSummaryJobs.first(where: { $0.meetingID == meeting.id }) {
        if job.requiresUserRetry == true {
          return StatusPresentation(title: "要約が止まりました", icon: .exclamationmarkTriangle,
                                    color: MemoraPalette.danger)
        }
        return StatusPresentation(title: "要約待ち", showsSpinner: true)
      }
      return StatusPresentation(title: "要約前")
    case .importing:
      return StatusPresentation(title: "取り込み中", showsSpinner: true)
    case .transcribing:
      return StatusPresentation(title: "文字起こし中", showsSpinner: true)
    case .organizing:
      return StatusPresentation(title: "要約中", showsSpinner: true)
    case .partialFailure:
      return StatusPresentation(title: "要約が止まりました", icon: .exclamationmarkTriangle,
                                color: MemoraPalette.danger)
    case .failed:
      let title = meeting.transcript.isEmpty ? "文字起こしが止まりました" : "要約が止まりました"
      return StatusPresentation(title: title, icon: .exclamationmarkTriangle,
                                color: MemoraPalette.danger)
    }
  }

  private var accessibilityText: String {
    var parts = [meeting.displayTitle, scheduleText]
    if let folderName, !folderName.isEmpty { parts.append(folderName) }
    parts.append(statusPresentation.title)
    if meeting.source == .appleWatch { parts.append("Apple Watch") }
    return parts.joined(separator: "、")
  }

  private struct StatusPresentation {
    var title: String
    var icon: MemoraIcon? = nil
    var color: Color? = nil
    var showsSpinner = false
  }
}
