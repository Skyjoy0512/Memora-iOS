import SwiftUI

struct RecordPrivacySettingsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var target: RecordPrivacyTarget
  @State private var draft = RecordPrivacy()
  @State private var isSaving = false
  @State private var failure: String?

  init(meetingID: UUID) { target = .meeting(meetingID) }
  init(target: RecordPrivacyTarget) { self.target = target }

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          Picker("機密区分", selection: Binding {
            draft.classification
          } set: { classification in
            guard classification != draft.classification else { return }
            draft.classification = classification
            draft.revokeExternalPermissions()
          }) {
            ForEach(RecordPrivacy.Classification.allCases.filter {
              $0.rank >= model.minimumPrivacyClassification(for: target).rank
            }, id: \.self) { Text($0.title).tag($0) }
          }
          .disabled(!model.cloudReadingIsAvailable(for: target))
        } footer: {
          Text("未判定の記録は自動送信しません。顧客・医療・介護・未成年者の情報は慎重に扱ってください。")
        }
        Section {
          Toggle("クラウドAIでの利用", isOn: $draft.allowsCloudAI)
          Toggle("常駐AIによる自動アクセス", isOn: $draft.allowsAutomaticAgentAccess)
            .disabled(!draft.allowsCloudAI)
          if model.supportsWebhookPermission(target) {
            Toggle("Webhookの自動送信", isOn: $draft.allowsAutomaticWebhook)
          }
          if model.supportsTeamPermission(target) {
            Toggle(teamPermissionLabel, isOn: $draft.allowsTeamSharing)
          }
        } header: { SettingsSectionTitle("外部送信の許可") }
        .disabled(draft.classification == .unknown || !model.cloudReadingIsAvailable(for: target))
        Section {
          if case .person = target {
            Text("人物名と人物メモの利用を許可します。写真と連絡先IDは送信しません。関連する会議・タスク・メモの許可はそれぞれ別に確認します。人物名や人物メモの編集・統合で、この許可は解除されます。")
              .foregroundStyle(.secondary)
          } else {
            Text("今回だけクラウド要約を実行する送信確認とは別の設定です。過去の機密形式・用途による保護は一般テンプレートへの変更でも解除しません。声の特徴量は送信しません。")
              .foregroundStyle(.secondary)
          }
          if !model.cloudReadingIsAvailable(for: target) {
            Text("位置情報・自動検出した移動や滞在は外部AIへ送信しません。")
            Text("この記録の外部送信設定は閲覧のみです。")
              .foregroundStyle(.secondary)
          } else if case .person = target {} else if case .meeting = target {} else {
            Text("元の録音に関連する記録は、元の録音の許可も必要です。タスクの元の会議を変更すると、そのタスクの外部利用許可は解除されます。")
          }
          if let failure { Text(failure).foregroundStyle(.red) }
        }
      }
      .disabled(isSaving)
      .navigationTitle("プライバシーと外部送信")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("キャンセル") { dismiss() }.disabled(isSaving) }
        ToolbarItem(placement: .confirmationAction) {
          Button("保存") {
            isSaving = true
            Task {
              if await model.setRecordPrivacy(draft, target: target) { dismiss() }
              else { failure = "保存できませんでした。保存状態を確認して再試行してください。" }
              isSaving = false
            }
          }
          .disabled(isSaving || !model.cloudReadingIsAvailable(for: target))
        }
      }
      .onAppear { draft = model.privacy(for: target) ?? RecordPrivacy() }
    }
  }

  private var teamPermissionLabel: String {
    if case .journal = target { return "元の録音のチーム用パッケージに含める" }
    return "チーム共有"
  }
}
