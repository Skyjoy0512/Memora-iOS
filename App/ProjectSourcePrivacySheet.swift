import SwiftUI

struct ProjectSourcePrivacySheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var source: ProjectSource
  @State private var privacy: RecordPrivacy

  init(source: ProjectSource) {
    self.source = source
    _privacy = State(initialValue: source.privacy)
  }

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          Picker("区分", selection: $privacy.classification) {
            ForEach(RecordPrivacy.Classification.allCases, id: \.self) { Text($0.title).tag($0) }
          }
          Toggle("クラウドAIへの送信を許可", isOn: $privacy.allowsCloudAI)
            .disabled(privacy.classification == .unknown)
        } footer: {
          MemoraFormFooter {
          Text("許可した資料の抽出本文を、質問や要約で選んだAIへ送信します。元の画像・音声・動画ファイルは送信しません。")

          }
        }
      }
      .navigationTitle("プライバシー").navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") {
            guard var current = model.source(id: source.id) else { return }
            privacy.updatedAt = .now
            current.privacy = privacy
            if model.storeProjectSource(current) { dismiss() }
          }
        }
      }
    }
  }
}
