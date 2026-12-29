import SwiftUI

/// The switch and the monthly ceiling for drafts prepared after a meeting.
struct TaskDraftSettingsSection: View {
  @State private var center = TaskDraftCenter.shared
  @AppStorage(TaskDraftPreferences.monthlyLimitKey) private var monthlyLimit = TaskDraftPreferences.defaultLimit

  var body: some View {
    Section {
      Toggle(isOn: Binding(get: { center.choice == .on }, set: { center.choose($0 ? .on : .off) })) {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          Text("宿題の下書きを先に作る")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text("スライドや文書がいる宿題にだけ付けます")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .memoraFormRow()
      }
      .tint(MemoraPalette.switchOn)
      .accessibilityIdentifier("settings.taskDrafts")
      .memoraEnter()
      if center.choice == .on {
        Picker("クラウドで作る上限", selection: $monthlyLimit) {
          ForEach(TaskDraftPreferences.limits, id: \.self) { limit in
            Text("月\(limit)件").tag(limit)
          }
        }
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .memoraEnter()
      }
    } footer: {
      MemoraFormFooter {
        Text(center.choice == .on
          ? "今月は、クラウドで\(TaskDraftPreferences.madeThisMonth())件作りました。人に送ることはありません。"
          : "会議のあと、要約ができた時に作ります。人に送ることはありません。")
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }
}
