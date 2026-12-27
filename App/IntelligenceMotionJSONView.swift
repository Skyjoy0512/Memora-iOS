#if DEBUG
import SwiftUI
import UIKit

/// Exports the Lab configuration as stable JSON (including both Light and Dark
/// values) and restores a pasted configuration after the same range validation
/// the runtime uses.
struct IntelligenceMotionJSONView: View {
  var controller: IntelligenceMotionController
  @State private var exportText = ""
  @State private var importText = ""
  @State private var status: String?
  @State private var isError = false

  var body: some View {
    Form {
      Section {
        ScrollView {
          Text(exportText)
            .font(.system(.footnote, design: .monospaced))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 140, maxHeight: 240)
        .accessibilityLabel("書き出す調整値")
        HStack {
          Button("調整値をコピー", icon: .docOnDoc) {
            UIPasteboard.general.string = exportText
          }
          Spacer(minLength: MemoraSpacing.md)
          ShareLink(item: exportText) {
            Label("共有", icon: .squareAndArrowUp)
          }
        }
      } header: {
        Text("書き出し")
      } footer: {
        MemoraFormFooter {
          Text("両方の外観の調整値を含みます。画面録画と調整値を対応付けて保存できます。")
        }
      }

      Section {
        TextEditor(text: $importText)
          .font(.system(.footnote, design: .monospaced))
          .frame(minHeight: 140)
          .accessibilityLabel("読み込む調整値")
        Button("クリップボードから貼り付け", icon: .docOnDoc) {
          if let text = UIPasteboard.general.string {
            importText = text
          }
        }
        Button("調整値を適用", icon: .checkmark) {
          apply()
        }
        if let status {
          Text(status)
            .font(.footnote)
            .foregroundStyle(isError ? MemoraPalette.danger : MemoraPalette.textSecondary)
        }
      } header: {
        Text("取り込み")
      } footer: {
        MemoraFormFooter {
          Text("書き出した調整値を貼り付けて復元します。範囲外の値は読み込みません。")
        }
      }
    }
    .navigationTitle("調整値")
    .navigationBarTitleDisplayMode(.inline)
    .onAppear { refreshExport() }
  }

  private func refreshExport() {
    exportText = (try? controller.configuration.jsonString()) ?? ""
  }

  private func apply() {
    do {
      let decoded = try IntelligenceMotionConfiguration.decode(json: importText)
      controller.updateConfiguration { $0 = decoded }
      refreshExport()
      status = "設定を復元しました。"
      isError = false
    } catch {
      status = error.memoraUserMessage
      isError = true
    }
  }
}
#endif
