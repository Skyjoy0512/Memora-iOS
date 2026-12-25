import SwiftUI

/// "前回からの変化": what this record changed against the one before it. The
/// section draws only the groups that have something in them, and a repeated
/// value is not a change. It is not a template: a record that changed nothing
/// shows nothing.
struct MeetingKnowledgeDiffSection: View {
  var diff: MeetingKnowledgeDiff
  var onOpenSource: (UUID, TimeInterval?) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      Label("前回からの変化", icon: .arrowLeftArrowRight)
        .font(MemoraTypography.rowTitle)

      group("新しく決まったこと", changes: diff.changes(of: [.newDecision])
        .sorted { $0.date > $1.date }, icon: .checkmarkCircle)
      group("変更されたこと", changes: diff.changes(of: [.changedDecision])
        .sorted { $0.date > $1.date }, icon: .arrowLeftArrowRight)
      group("解決した課題", changes: diff.changes(of: [.resolvedQuestion])
        .sorted { $0.date > $1.date }, icon: .checkmarkSeal)
      group("新しく出た未解決", changes: diff.changes(of: [.newOpenQuestion, .reopenedQuestion])
        .sorted { $0.date > $1.date }, icon: .questionmarkBubble)
      group("リスク", changes: diff.changes(of: [.newRisk])
        .sorted { $0.date > $1.date }, icon: .flag)
      group("継続している課題", changes: diff.changes(of: [.carriedQuestion]), icon: .circleDotted)
      group("新しいタスク", changes: diff.changes(of: [.newTask]), icon: .checklist)
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraCard()
    .accessibilityElement(children: .contain)
  }

  @ViewBuilder
  private func group(_ title: String, changes: [MeetingKnowledgeDiff.Change],
                     icon: MemoraIcon) -> some View {
    if !changes.isEmpty {
      VStack(alignment: .leading, spacing: 6) {
        Text("\(title) \(changes.count)")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.secondary)
        ForEach(changes) { change in
          row(change, icon: icon)
        }
      }
    }
  }

  @ViewBuilder
  private func row(_ change: MeetingKnowledgeDiff.Change, icon: MemoraIcon) -> some View {
    let content = HStack(alignment: .top, spacing: 8) {
      Image(icon: icon, size: 14)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(width: 18, height: 20, alignment: .center)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 2) {
        if change.subject != change.value {
          Text(change.subject)
            .font(.footnote.weight(.medium))
            .foregroundStyle(.primary)
            .lineLimit(2)
        }
        Text(change.value)
          .font(.footnote)
          .foregroundStyle(.primary)
          .fixedSize(horizontal: false, vertical: true)
        if let previous = change.previousValue, !previous.isEmpty {
          Text("以前：\(previous)")
            .font(MemoraTypography.metadata)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        if let reason = change.reason, !reason.isEmpty {
          Text("理由：\(reason)")
            .font(MemoraTypography.metadata)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      Spacer(minLength: 0)
      if change.sourceID != nil {
        Image(icon: .chevronRight, size: 12)
          .foregroundStyle(.tertiary)
          .accessibilityHidden(true)
      }
    }
    .contentShape(Rectangle())

    if let sourceID = change.sourceID {
      Button {
        onOpenSource(sourceID, change.audioStartTime)
      } label: {
        content
      }
      .buttonStyle(.plain)
      .accessibilityHint("この発言の記録を開きます")
    } else {
      content
    }
  }
}
