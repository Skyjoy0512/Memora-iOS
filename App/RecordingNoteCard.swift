import SwiftUI

/// The memo, open on the recording screen. It is the person's own: it is saved
/// with the note and used by the on-device summary, never read by others.
struct RecordingNoteCard: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @FocusState private var isFocused: Bool

  var body: some View {
    @Bindable var model = model
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      HStack {
        Text("メモ")
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        if isFocused {
          Button("閉じる") { isFocused = false }
            .buttonStyle(.plain)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
        } else {
          Text("自分だけ")
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .frame(minHeight: MemoraSpacing.section)
      TextField("気づいたことを書く", text: $model.recordingNote, axis: .vertical)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2...6 : 3...5)
        .focused($isFocused)
        .accessibilityLabel("録音中のメモ")
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraCard()
    .contentShape(Rectangle())
    .onTapGesture { isFocused = true }
  }
}
