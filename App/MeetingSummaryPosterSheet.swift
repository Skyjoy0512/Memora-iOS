import SwiftUI
import UIKit

struct MeetingSummaryPosterSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var snapshot: MeetingSummaryPosterSnapshot
  @State private var image: UIImage?
  @State private var showsText = false
  @State private var isEnlarged = false
  @State private var failure: String?
  @State private var confirmsExport = false
  @State private var isSharing = false
  @State private var exportURL: URL?
  @State private var availableWidth: CGFloat = 320
  @State private var document: MeetingInfographic?

  var body: some View {
    let isCurrent = snapshot.isCurrent(in: model)
    NavigationStack {
      Group {
        if !isCurrent {
          MemoraEmptyState(
            illustration: .error,
            title: "要約またはアクセス状態が変わりました",
            message: "閉じてから、現在の要約で作り直してください。"
          )
        } else {
          VStack(spacing: 12) {
            Picker("表示", selection: $showsText) {
              Text("画像").tag(false)
              Text("全文").tag(true)
            }
            .pickerStyle(.segmented).padding(.horizontal)
            if showsText {
              ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                  Text(snapshot.title).font(MemoraTypography.editorialTitle.bold())
                  if let document { MeetingInfographicEvidenceView(document: document) }
                  MarkdownDocumentView(markdown: snapshot.summary, isLazy: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(20)
                .textSelection(.enabled)
              }
            } else if let image {
              ScrollView([.horizontal, .vertical]) {
                Image(uiImage: image).resizable().scaledToFit()
                  .frame(width: isEnlarged ? 720 : min(720, availableWidth))
                  .accessibilityLabel("\(snapshot.title)の1枚サマリー。全文タブで図解の内容・根拠と本文を読めます")
                  .accessibilityIdentifier("summary.poster.image")
                  .padding(.horizontal, 16)
              }
              Button(isEnlarged ? "全体を表示" : "拡大して読む") { isEnlarged.toggle() }
                .frame(minHeight: 44)
              Text("端末内で画像化・\(Int(image.size.width * image.scale)) × \(Int(image.size.height * image.scale)) PNG\n図解の解釈・抜粋は、条件や根拠を含む全文もご確認ください。")
                .font(MemoraTypography.metadata).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .padding(.horizontal)
            } else if let failure {
              MemoraEmptyState(
                illustration: .error,
                title: "画像を作成できませんでした",
                message: LocalizedStringKey(failure),
                actionTitle: "もう一度試す",
                actionIcon: .arrowClockwise
              ) { render() }
            } else {
              MemoraLoadingLabel(label: "画像を作成しています", immediate: true).frame(maxHeight: .infinity)
            }
          }
          .padding(.bottom)
        }
      }
      .navigationTitle("1枚サマリー")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          Button {
            confirmsExport = true
          } label: {
            ToolbarIconGlyph(icon: .squareAndArrowUp)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .contentShape(Circle())
          }
          .buttonStyle(.plain)
          .disabled(image == nil || !isCurrent)
          .accessibilityLabel("PNGを共有・保存")
          .accessibilityIdentifier("summary.poster.export")
        }
      }
      .background {
        GeometryReader { proxy in
          Color.clear.onAppear { availableWidth = max(240, proxy.size.width - 32) }
            .onChange(of: proxy.size.width) { _, width in availableWidth = max(240, width - 32) }
        }
      }
      .task { await Task.yield(); render() }
      .onChange(of: isCurrent) { _, current in
        if !current { image = nil; isSharing = false; confirmsExport = false; cleanUp() }
      }
      .confirmationDialog("要約を画像として共有・保存しますか？", isPresented: $confirmsExport, titleVisibility: .visible) {
        Button("共有先・保存先を選ぶ") { export() }
        Button("やめる", role: .cancel) {}
      } message: {
        Text("要約の抜粋または本文に基づく図解が画像に含まれます。機密情報や共有範囲を確認してください。自動送信はしません。")
      }
      .sheet(isPresented: $isSharing, onDismiss: cleanUp) {
        if let exportURL, snapshot.isCurrent(in: model) {
          ActivityView(items: [exportURL], onComplete: { _ in isSharing = false })
        }
      }
      .alert("画像を書き出せませんでした", isPresented: Binding(get: { failure != nil && image != nil }, set: { if !$0 { failure = nil } })) {
        Button("閉じる", role: .cancel) { failure = nil }
      } message: { Text(failure ?? "") }
      .onDisappear(perform: cleanUp)
    }
  }

  private func render() {
    guard !Task.isCancelled, snapshot.isCurrent(in: model) else { return }
    failure = nil
    do {
      let infographic = MeetingInfographicSample.resolve(snapshot)
      image = try MeetingSummaryPosterRenderer.render(MeetingSummaryPosterContent(
        title: snapshot.title, date: snapshot.createdAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ja_JP"))), summary: snapshot.summary), infographic: infographic,
        tone: model.meeting(id: snapshot.meetingID).map { model.tone(for: $0) } ?? .suna)
      document = infographic
    } catch { failure = "本文は残っています。もう一度お試しください。" }
  }

  private func export() {
    guard snapshot.isCurrent(in: model), let image else { return }
    cleanUp()
    do { exportURL = try MeetingSummaryPosterRenderer.export(image); isSharing = true }
    catch { failure = "画像を保存できませんでした。空き容量を確認して、もう一度お試しください。" }
  }

  private func cleanUp() {
    if let exportURL { ArtifactExportFile.removeTemporary([exportURL]) }
    exportURL = nil
  }
}
