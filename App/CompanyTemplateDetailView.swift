import SwiftUI
import QuickLook

struct CompanyTemplateDetailView: View {
  @Environment(MemoraModel.self) private var model
  var template: CompanyTemplate
  @State private var values: [String: String] = [:]
  @State private var output: URL?
  @State private var preview: URL?
  @State private var error: String?
  @State private var busy = false
  @State private var progressText = ""

  var body: some View {
    let current = model.companyTemplates.first { $0.id == template.id && $0.workspaceID == model.currentTeamID }
    MemoraForm {
      if let template = current {
        Section {
          Text(template.analysis.notice).font(.footnote)
          LabeledContent("形式", value: template.format.rawValue.uppercased())
          LabeledContent("バージョン", value: String(template.version))
          Button("テンプレートを再解析") {
            busy = true
            progressText = "端末内で再解析しています"
            Task {
              defer { busy = false }
              do { try await model.refreshCompanyTemplateAnalysis(template.id) }
              catch { self.error = error.memoraUserMessage }
            }
          }.disabled(busy)
        }
        if let profile = template.analysis.presentation {
          CompanyPresentationProfileView(profile: profile)
        } else if template.format == .pptx {
          Section { Text("ページとマスターの計測には、テンプレートを再解析してください。").font(.footnote).foregroundStyle(.secondary) }
        }
        Section {
          ForEach(template.analysis.placeholders, id: \.self) { name in
            TextField(name, text: Binding(get: { values[name] ?? "" }, set: { values[name] = $0 }), axis: .vertical)
          }
          Button("ファイルを生成", icon: .docRichtext) {
            busy = true
            progressText = "差し込んで検証しています"
            Task {
              defer { busy = false }
              do { output = try await model.generateCompanyDocument(templateID: template.id, title: template.name, values: Dictionary(uniqueKeysWithValues: template.analysis.placeholders.map { ($0, values[$0] ?? "") })) }
              catch { self.error = error.memoraUserMessage }
            }
          }
          .disabled(!template.analysis.isAvailable || busy)
          if busy { MemoraLoadingLabel(label: progressText, immediate: true) }
        } header: { MemoraFormHeader { Text("差し込み内容") } }
        if let output {
          Section {
            Button("プレビュー", icon: .docText) { preview = output }
            ShareLink(item: output) { Label("保存・共有", icon: .squareAndArrowUp) }
            Text("成果物に保存済みです。書式は元のファイルのままです。保存前に文字あふれと改ページを確認してください。").font(.footnote).foregroundStyle(.secondary)
          } header: { MemoraFormHeader { Text("生成したファイル") } }
        }
        Section {
          DisclosureGroup("解析したXML構造") {
            ForEach(Array(template.analysis.features.enumerated()), id: \.offset) { _, feature in Text(feature).font(MemoraTypography.metadata).textSelection(.enabled) }
          }
        }
      } else {
        Text("このワークスペースではテンプレートを使えません。")
      }
    }
    .tint(.primary)
    .navigationTitle(current?.name ?? "会社テンプレート").navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .quickLookPreview($preview)
    .onChange(of: model.currentTeamID) { output = nil; preview = nil; values = [:] }

    .alert("処理できませんでした", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) { Button("閉じる", role: .cancel) {} } message: { Text(error ?? "") }
  }
}
