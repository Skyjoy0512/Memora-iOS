import SwiftUI

/// Changes an existing folder's symbol from its workspace menu. Selecting a
/// symbol saves it immediately; cancelling leaves the stored value untouched.
struct FolderIconPickerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var space: MemoraSpace
  @State private var failure = false
  @Namespace private var iconNamespace

  var body: some View {
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          header
          VStack(spacing: MemoraSpacing.lg) {
            FolderIconTile(symbol: FolderIcon.resolve(space.symbol).rawValue, tileSize: 96, iconSize: 56)
              .matchedGeometryEffect(id: "folderIcon.preview", in: iconNamespace)
              .memoraDrawIn(on: FolderIcon.resolve(space.symbol))
              .memoraEnter()
              .accessibilityLabel(FolderIcon.resolve(space.symbol).accessibilityName)
            Text(space.name)
              .font(MemoraTypography.sectionHeading)
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.center)
              .memoraEnter()
          }
          .frame(maxWidth: .infinity)
          .padding(.top, MemoraSpacing.md)

          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text("図柄")
              .font(MemoraTypography.secondary.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityAddTraits(.isHeader)
              .memoraEnter()
            FolderIconPicker(selection: Binding(
              get: { FolderIcon.resolve(space.symbol) },
              set: { icon in
                guard icon.rawValue != space.symbol else {
                  dismiss()
                  return
                }
                if model.setFolderSymbol(space.id, symbol: icon.rawValue) {
                  dismiss()
                } else {
                  failure = true
                }
              }
            ))
            .environment(\.folderIconNamespace, iconNamespace)
            .padding(.horizontal, MemoraSpacing.sm)
            .padding(.vertical, MemoraSpacing.md)
            .background(MemoraPalette.card,
                        in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
            .memoraEnter()
          }

          Text("図柄はライブラリのカードと行、フォルダの先頭に表示されます。")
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
    .alert("図柄を変更できませんでした", isPresented: $failure) {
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
      Text("フォルダの図柄")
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
