import SwiftUI

/// Lists the earlier versions of a hand-written page and opens one for reading
/// or restoring. The current content is not a row; restoring keeps it in history.
struct PageHistorySheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var documentID: UUID
  @State private var selected: DocumentPageRevision?

  var body: some View {
    let revisions = (model.document(id: documentID)?.pageRevisions ?? []).reversed()
    NavigationStack {
      Group {
        if revisions.isEmpty {
          MemoraEmptyState(
            illustration: .minutes,
            title: "変更履歴はありません",
            message: "ページを編集して閉じると、その前の版がここに残ります。")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(MemoraPalette.background)
        } else {
          MemoraList {
            ForEach(Array(revisions)) { revision in
              Button {
                selected = revision
              } label: {
                VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                  Text(revision.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? "無題のページ" : revision.title)
                    .font(MemoraTypography.body.weight(.medium))
                    .foregroundStyle(MemoraPalette.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                  Text(revision.savedAt.formatted(
                    Date.FormatStyle(date: .abbreviated, time: .shortened)
                      .locale(Locale(identifier: "ja_JP"))))
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                  if !revision.preview.isEmpty {
                    Text(revision.preview)
                      .font(MemoraTypography.secondary)
                      .foregroundStyle(MemoraPalette.textSecondary)
                      .lineLimit(2)
                      .multilineTextAlignment(.leading)
                  }
                }
                .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityHint(Text("この版を開きます"))
              }
              .buttonStyle(.plain)
            }
          }
        }
      }
      .navigationTitle("変更履歴")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
    .sheet(item: $selected) { revision in
      PageRevisionPreview(documentID: documentID, revision: revision)
    }
  }
}

private struct PageRevisionPreview: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var documentID: UUID
  var revision: DocumentPageRevision
  @State private var confirmsRestore = false
  @State private var restoreFailed = false

  var body: some View {
    NavigationStack {
      ScrollView {
        MarkdownDocumentView(markdown: revision.markdown, isLazy: true, hidesDocumentTitle: true)
          .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
          .padding(.horizontal, MemoraSpacing.screen)
          .padding(.vertical, MemoraSpacing.lg)
          .frame(maxWidth: .infinity, alignment: .center)
      }
      .background(MemoraPalette.background)
      .navigationTitle(revision.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        ? "変更履歴" : revision.title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          ToolbarIconButton("この版に戻す", icon: .arrowUturnBackward) { confirmsRestore = true }
        }
      }
      .confirmationDialog("この版に戻しますか？", isPresented: $confirmsRestore, titleVisibility: .visible) {
        Button("戻す", role: .destructive) {
          if model.restorePageRevision(documentID, revisionID: revision.id) {
            dismiss()
          } else {
            restoreFailed = true
          }
        }
        Button("やめる", role: .cancel) {}
      } message: {
        Text("現在の内容は変更履歴に残ります。")
      }
      .alert("戻せませんでした", isPresented: $restoreFailed) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("保存先の状態を確認して、もう一度お試しください。")
      }
    }
  }
}
