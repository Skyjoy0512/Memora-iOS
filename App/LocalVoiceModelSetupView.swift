import SwiftUI

struct LocalVoiceModelSetupView: View {
  @Environment(\.dismiss) private var dismiss
  @State private var store = LocalVoiceModelStore.shared
  var onStart: (() -> Void)?

  var body: some View {
    MemoraForm {
      if !store.isInstalled && !store.isDownloading {
        Section {
          MemoraSetupHeader(illustration: .download, title: "端末内モデルを取得",
                            message: "会話はこのiPhone内で処理します。初回のモデル取得にはインターネット接続が必要です。")
            .listRowBackground(MemoraToneFill(tone: .suna))
            .listRowSeparator(.hidden)
        }
      }
      Section {
        LabeledContent("会話モデル", value: LocalVoiceModel.name)
        LabeledContent("保存容量", value: "約1.33 GB")
        LabeledContent("状態", value: store.isInstalled ? "導入済み" : store.isVerifying ? "検証中" : store.isDownloading ? "ダウンロード中" : "未導入")
      } footer: {
        MemoraFormFooter {
        Text("APIキーは不要です。日本語の音声認識と読み上げは端末内の音声機能を使います。")

        }
      }
      Section {
        if store.isDownloading {
          if store.isVerifying {
            MemoraLoadingLabel(label: "モデルを検証しています…", immediate: true)
          } else {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              HStack {
                Text("ダウンロード中")
                Spacer(minLength: MemoraSpacing.sm)
                Text(store.progress, format: .percent.precision(.fractionLength(0)))
              }
              MemoraJarProgress(value: store.progress, label: "ダウンロード")
            }
          }
          Button("ダウンロードをやめる", role: .cancel) { store.cancel() }
        } else if !store.isInstalled {
          Button("モデルをダウンロード（約1.33 GB）") { store.install() }
            .accessibilityIdentifier("live.model.download")
        } else if let onStart {
          Button("Liveを開始", action: onStart)
            .accessibilityIdentifier("live.model.start")
        }
        if let message = store.errorMessage {
          Text(message).foregroundStyle(.secondary)
        }
      } footer: {
        MemoraFormFooter {
        if !store.isInstalled { Text("Wi-Fiでのダウンロードをおすすめします。途中で閉じてもダウンロードは続きます。") }

        }
      }
      Section {
        Link("モデルの情報とライセンス", destination: URL(string: "https://huggingface.co/Qwen/Qwen3.5-2B")!)
      }
    }
    .navigationTitle("ローカル音声会話")
    .navigationBarTitleDisplayMode(.inline)
    .onChange(of: store.isInstalled) { _, installed in
      if installed { InteractionFeedback.shared.send(.success) }
    }
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
        ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
      }
    }
  }
}
