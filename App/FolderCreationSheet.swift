import SwiftUI

/// Creates a folder at the root of the Library or inside the folder that is
/// open. Five levels are the practical limit; the sheet says so before the
/// person types rather than refusing after.
struct FolderCreationSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var parentID: UUID?
  var onCreated: (UUID) -> Void = { _ in }
  @State private var name = ""
  @State private var symbol: FolderIcon = .folder
  @State private var failure: String?
  @FocusState private var isNameFocused: Bool
  /// Nil until the person picks one, so a new folder starts with the least
  /// used colour and a subfolder with its parent's.
  @State private var chosenTone: MemoraTone?

  var body: some View {
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          header
          VStack(spacing: MemoraSpacing.xl) {
            FolderLookPreview(name: name.trimmingCharacters(in: .whitespacesAndNewlines),
                              symbol: symbol, tone: tone)
              .memoraEnter()
            TextField("フォルダ名", text: $name)
              .focused($isNameFocused)
              .font(MemoraTypography.sectionHeading)
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.center)
              .textInputAutocapitalization(.sentences)
              .submitLabel(.done)
              .onSubmit(create)
              .padding(.horizontal, MemoraSpacing.lg)
              .frame(maxWidth: .infinity, minHeight: 56)
              .background(MemoraPalette.card,
                          in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
              .accessibilityLabel("フォルダ名")
              .memoraEnter()
          }
          .frame(maxWidth: .infinity)
          .padding(.top, MemoraSpacing.lg)

          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text("色")
              .font(MemoraTypography.secondary.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityAddTraits(.isHeader)
            FolderTonePicker(selection: Binding(get: { tone }, set: { chosenTone = $0 }))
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
            FolderIconPicker(selection: $symbol)
              .padding(.horizontal, MemoraSpacing.sm)
              .padding(.vertical, MemoraSpacing.md)
              .background(MemoraPalette.card,
                          in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
              .memoraEnter()
          }

          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            Text("あとから「その他」で変更できます")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
            Text(placementMessage)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
            Text("フォルダには議事録・PDF・Web・ノート・成果物をまとめられます。")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
          .fixedSize(horizontal: false, vertical: true)

          if let failure {
            Label(failure, icon: .exclamationmarkTriangle)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.danger)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.md)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
      .scrollDismissesKeyboard(.interactively)
    }
    .memoraScreenEntrance()
    .presentationDetents([.large])
    .presentationDragIndicator(.visible)
    .presentationBackground(MemoraPalette.background)
    .task { isNameFocused = true }
  }

  private var header: some View {
    ZStack {
      Text("新しいフォルダ")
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
        .accessibilityLabel("やめる")
        Spacer(minLength: MemoraSpacing.touchTarget)
        Button(action: create) {
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.actionLabel)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .background(MemoraPalette.action, in: Circle())
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .opacity(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.35 : 1)
        .accessibilityLabel("作成")
      }
    }
  }

  private var tone: MemoraTone {
    chosenTone ?? parent.map { model.tone(for: $0) } ?? FolderToneAssigner.next(among: model.spaces)
  }

  private var parent: MemoraSpace? {
    parentID.flatMap { model.space(id: $0) }
  }

  private var remainingDepth: Int {
    let used = parentID.map { model.folderDepth($0) } ?? 0
    return MemoraModel.maximumFolderDepth - used - 1
  }

  private var placementMessage: String {
    if let parent {
      let remaining = max(0, remainingDepth)
      return remaining <= 0
        ? "「\(parent.name)」の中に作成します。これ以上深いフォルダは作成できません。"
        : "「\(parent.name)」の中に作成します。あと\(remaining)階層まで作成できます。"
    }
    return "ライブラリの一番上に作ります（あと\(max(0, remainingDepth))階層）"
  }

  private func create() {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    guard let id = model.addFolder(name: trimmed, parentID: parentID, symbol: symbol.rawValue,
                                   tone: chosenTone) else {
      failure = "フォルダを作成できませんでした。保存先と階層を確認してください。"
      InteractionFeedback.shared.send(.error)
      return
    }
    InteractionFeedback.shared.send(.success)
    onCreated(id)
    dismiss()
  }
}
