import SwiftUI

/// Changes an existing folder's colour and symbol from its workspace menu.
/// Each choice is saved at once and shown in the preview above.
struct FolderIconPickerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var space: MemoraSpace
  @State private var failure = false

  private var live: MemoraSpace { model.space(id: space.id) ?? space }

  var body: some View {
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          header
          FolderLookPreview(name: live.name, symbol: FolderIcon.resolve(live.symbol),
                            tone: model.tone(for: live))
            .memoraEnter()

          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text("色")
              .font(MemoraTypography.secondary.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityAddTraits(.isHeader)
            FolderTonePicker(selection: Binding(
              get: { model.tone(for: live) },
              set: { tone in
                if !model.setFolderTone(live.id, tone: tone) { failure = true }
              }
            ))
            .padding(MemoraSpacing.sm)
            .memoraCard()
          }
          .memoraEnter()

          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text("図柄")
              .font(MemoraTypography.secondary.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityAddTraits(.isHeader)
              .memoraEnter()
            FolderIconPicker(selection: Binding(
              get: { FolderIcon.resolve(live.symbol) },
              set: { icon in
                guard icon.rawValue != live.symbol else { return }
                if !model.setFolderSymbol(space.id, symbol: icon.rawValue) { failure = true }
              }
            ))
            .padding(.horizontal, MemoraSpacing.sm)
            .padding(.vertical, MemoraSpacing.md)
            .background(MemoraPalette.card,
                        in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
            .memoraEnter()
          }

          Text("選ぶとすぐ変わります。ホーム、議事録、録音中、ウィジェットも同じ色になります。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.md)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
    }
    .memoraScreenEntrance()
    .alert("変更できませんでした", isPresented: $failure) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("保存先の状態を確認して、もう一度お試しください。")
    }
    .presentationDetents([.large])
    .presentationDragIndicator(.visible)
    .presentationBackground(MemoraPalette.background)
  }

  private var header: some View {
    ZStack {
      Text("色と図柄")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      HStack {
        Button {
          InteractionFeedback.shared.send(.tap)
          dismiss()
        } label: {
          Image(icon: .xmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
            .memoraGlass(in: Circle(), interactive: true, backed: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("閉じる")
        Spacer(minLength: MemoraSpacing.touchTarget)
      }
    }
  }
}
