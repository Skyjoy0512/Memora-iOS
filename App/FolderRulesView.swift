import SwiftUI

/// The calendar series that file themselves into one folder. A rule is tied to
/// the calendar series, not to a title, so a different meeting with the same
/// name is never swept in.
struct FolderRulesView: View {
  @Environment(MemoraModel.self) private var model
  var folderID: UUID
  @State private var deleteTarget: MeetingAutoFilingRule?
  @State private var isAddingSeries = false

  var body: some View {
    let rules = model.filingRules(inFolder: folderID)
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 0) {
        if rules.isEmpty {
          MemoraEmptyState(
            illustration: .calendar,
            title: "自動追加はまだありません",
            message: "カレンダーの定例会を選ぶか、定例会の議事録をこのフォルダに移動すると、次回以降も自動で追加できます。",
            actionTitle: "カレンダーから追加",
            actionIcon: .calendarBadgePlus
          ) {
            isAddingSeries = true
          }
          .padding(.top, MemoraSpacing.section)
        } else {
          Text("このフォルダに保存される定例会")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.bottom, MemoraSpacing.sm)
          ForEach(rules) { rule in
            ruleRow(rule)
          }
          Text("自動追加は、カレンダーの同じ定例会から録音を始めたときにだけ働きます。保存先を手動で選ぶと、その指定が優先されます。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.top, MemoraSpacing.lg)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
      .padding(.horizontal, MemoraSpacing.screen)
      .padding(.top, MemoraSpacing.sm)
      .padding(.bottom, model.bottomContentClearance)
      .frame(maxWidth: .infinity)
    }
    .tracksRootTabScroll()
    .background(MemoraPalette.background)
    .navigationTitle("自動追加ルール")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false) {
        ToolbarIconButton("定例会を追加", icon: .calendarBadgePlus) {
          isAddingSeries = true
        }
        .accessibilityHint("カレンダーの定例会から選びます")
      }
    }
    .sheet(isPresented: $isAddingSeries) {
      AutoFilingSeriesPickerSheet(folderID: folderID)
    }
    .confirmationDialog(
      "この自動追加を解除しますか？",
      isPresented: Binding(
        get: { deleteTarget != nil },
        set: { if !$0 { deleteTarget = nil } }
      ),
      titleVisibility: .visible
    ) {
      Button("解除", role: .destructive) {
        if let rule = deleteTarget { model.removeAutoFilingRule(rule.id) }
        deleteTarget = nil
      }
      Button("やめる", role: .cancel) { deleteTarget = nil }
    } message: {
      Text("これまでに保存された議事録はそのまま残ります。次回以降の自動追加だけを止めます。")
    }
  }

  private func ruleRow(_ rule: MeetingAutoFilingRule) -> some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Image(icon: .calendar)
        .frame(width: ProjectLayout.iconSide, height: 24)
        .foregroundStyle(MemoraPalette.textSecondary)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(rule.title)
          .font(MemoraTypography.body.weight(.medium))
          .lineLimit(2)
        Text(detail(rule))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
        if !rule.isEnabled {
          Text("一時停止中")
            .font(MemoraTypography.metadata.weight(.medium))
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Menu {
        Button(rule.isEnabled ? "一時停止" : "再開",
               icon: rule.isEnabled ? .pauseFill : .play) {
          model.setAutoFilingRule(rule.id, isEnabled: !rule.isEnabled)
        }
        Button("解除", icon: .trash, role: .destructive) { deleteTarget = rule }
      } label: {
        Image(icon: .ellipsis)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .accessibilityLabel("\(rule.title)の自動追加")
      .tint(MemoraPalette.textPrimary)
    }
    .frame(minHeight: 56, alignment: .top)
    .padding(.vertical, MemoraSpacing.xs)
  }

  private func detail(_ rule: MeetingAutoFilingRule) -> String {
    var parts: [String] = []
    if let recurrence = rule.recurrenceSummary { parts.append(recurrence) }
    if let lastFiledAt = rule.lastFiledAt {
      parts.append("前回 \(MemoraFormat.shortDate(lastFiledAt))")
    }
    return parts.isEmpty ? "カレンダーの定例会" : parts.joined(separator: " · ")
  }
}
