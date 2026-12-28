import SwiftUI
import UIKit

struct AIUserMessageView: View {
  var text: String
  var attachmentName: String?
  var restoreInput: (() -> Void)?
  var isNew = false
  @ScaledMetric(relativeTo: .body) private var lineSpacing: CGFloat = 3

  var body: some View {
    HStack {
      Spacer(minLength: MemoraSpacing.touchTarget)
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        Text(text).font(MemoraTypography.body).lineSpacing(lineSpacing).textSelection(.enabled)
        if let attachmentName {
          HStack(spacing: MemoraSpacing.xs) {
            if let kind = MemoraFileKind(fileName: attachmentName) {
              MemoraFileIcon(kind: kind, size: 20)
            } else {
              Image(icon: .paperclip, size: 17)
            }
            Text(attachmentName)
          }
            .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .aiBubble()
      .contextMenu {
        Button("コピー", icon: .docOnDoc) { UIPasteboard.general.string = text }
        if let restoreInput {
          Button("入力欄に戻す", icon: .arrowUturnBackward, action: restoreInput)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .trailing)
    .memoraSentBubble(isNew: isNew)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("あなた：\(text)" + (attachmentName.map { "、添付：" + $0 } ?? ""))
  }
}
