import SwiftUI

/// The topics the person chose to watch. A check is one explicit Brave search;
/// nothing runs on a schedule, and only the topic is sent.
struct ResearchWatchSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var topic = ""
  @State private var checkingID: UUID?
  @State private var errors: [UUID: String] = [:]
  @State private var diffs: [UUID: ResearchWatchDiff] = [:]

  private var hasKey: Bool { KeychainStore.has(WebResearchClient.keyName) }

  var body: some View {
    MemoraForm {
      Section {
        TextField("監視するテーマ（例: 生成AIの規制）", text: $topic, axis: .vertical)
        Button("追加") { add() }
          .disabled(topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
      } footer: {
        MemoraFormFooter {
        Text("登録したテーマは「更新を確認」を押したときだけWeb検索します。自動では検索せず、記録・添付・個人メモは送りません。検索はBraveの利用枠と料金の対象です。")

        }
      }

      if !hasKey {
        Section {
          Text("Web検索のAPIキーを登録すると確認できます。")
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
      }

      Section {
        if model.researchWatches.isEmpty {
          MemoraEmptyState(illustration: .telescope, title: "監視中のテーマはありません",
                           verticalPadding: 0)
            .listRowInsets(EdgeInsets(top: MemoraSpacing.xs, leading: 0,
                                      bottom: MemoraSpacing.xs, trailing: 0))
        }
        ForEach(model.researchWatches) { watch in
          watchRow(watch)
        }
      } header: {
        MemoraFormHeader {
          Text("監視中 \(model.researchWatches.count)件")
        }
      }
    }
    .navigationTitle("調査テーマ")
    .memoraBackButton()
    .navigationBarTitleDisplayMode(.inline)
  }

  private func add() {
    let cleaned = topic.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !cleaned.isEmpty, model.addResearchWatch(topic: cleaned) != nil else { return }
    topic = ""
    InteractionFeedback.shared.send(.success)
  }

  @ViewBuilder
  private func watchRow(_ watch: ResearchWatch) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(watch.topic)
        .font(.body)
        .fixedSize(horizontal: false, vertical: true)
      Text(watch.lastCheckedAt.map { "最終確認 \(MemoraFormat.documentDate($0))" } ?? "まだ確認していません")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
      HStack(spacing: MemoraSpacing.md) {
        Button(checkingID == watch.id ? "確認中…" : "更新を確認", icon: .arrowClockwise) {
          check(watch)
        }
        .disabled(!hasKey || checkingID != nil)
        Spacer(minLength: 0)
        Button("削除", role: .destructive) {
          model.removeResearchWatch(watch.id)
          diffs[watch.id] = nil
          errors[watch.id] = nil
        }
      }
      .font(.subheadline)
      if let diff = diffs[watch.id] {
        if diff.isEmpty {
          MemoraEmptyNote("前回から変わった資料はありません")
        } else {
          if !diff.added.isEmpty {
            Text("新しい資料 \(diff.added.count)件")
              .font(MemoraTypography.metadata.weight(.medium))
            ForEach(diff.added.prefix(3), id: \.url) { entry in
              Text("+ \(entry.title)")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .lineLimit(2)
            }
          }
          if !diff.removed.isEmpty {
            Text("前回から見つからない資料 \(diff.removed.count)件")
              .font(MemoraTypography.metadata.weight(.medium))
            ForEach(diff.removed.prefix(3), id: \.url) { entry in
              Text("− \(entry.title)")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .lineLimit(2)
            }
          }
        }
      }
      if let error = errors[watch.id] {
        Text(error)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.danger)
      }
    }.memoraFormRow()
    .padding(.vertical, MemoraSpacing.xxs)
  }

  private func check(_ watch: ResearchWatch) {
    guard checkingID == nil, hasKey else { return }
    checkingID = watch.id
    errors[watch.id] = nil
    Task {
      let diff = await model.checkResearchWatch(watch.id)
      checkingID = nil
      if let diff {
        diffs[watch.id] = diff
        InteractionFeedback.shared.send(diff.isEmpty ? .selection : .success)
      } else {
        errors[watch.id] = "確認できませんでした。APIキー・利用上限・インターネット接続を確認してください。"
      }
    }
  }
}
