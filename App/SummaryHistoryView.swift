import SwiftUI

/// Every saved summary of one record, newest first. Shown as a sheet over the
/// record; the current summary is marked and each older one opens its detail.
struct SummaryHistoryView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var meetingID: UUID

  var body: some View {
    let meeting = model.meeting(id: meetingID)
    let versions = Array((meeting?.summaryVersions ?? []).reversed())
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          if versions.isEmpty {
            Text("保存された要約はまだありません。")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
              .padding(.vertical, MemoraSpacing.xl)
          } else {
            ForEach(Array(versions.enumerated()), id: \.element.id) { index, version in
              if index > 0 {
                MemoraRowDivider()
              }
              historyRow(version, isCurrent: version.id == meeting?.activeSummaryVersionID)
            }
          }
          Text("前の要約に戻しても、録音と文字起こし、タスクは変わりません。今の要約も残ります。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, MemoraSpacing.xxl)
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.md)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle("要約の履歴")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraScreenEntrance()
    .memoraSheet(MemoraSheetConfiguration(detents: [.fraction(0.64), .large]))
  }

  private func historyRow(_ version: TemplateSummary, isCurrent: Bool) -> some View {
    let title = version.templateID.flatMap(model.summaryChoice)?.title ?? "旧形式・手動編集"
    let date = MinutesDateFormat.shortDateTime(version.generatedAt)
    let meta = [date, version.modelInfo].filter { !$0.isEmpty }.joined(separator: " · ")
    return NavigationLink {
      SummaryHistoryDetailView(meetingID: meetingID, version: version)
    } label: {
      HStack(alignment: .center, spacing: MemoraSpacing.md) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text(title)
            .font(MemoraTypography.rowTitle)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
          Text(meta)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.leading)
        }
        Spacer(minLength: MemoraSpacing.sm)
        if isCurrent {
          Text("今の要約")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
        } else {
          MemoraDisclosureArrow()
        }
      }
      .padding(.vertical, MemoraSpacing.lg)
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .navigationLinkIndicatorVisibility(.hidden)
    .accessibilityElement(children: .combine)
    .accessibilityValue(isCurrent ? "今の要約" : "")
  }
}
