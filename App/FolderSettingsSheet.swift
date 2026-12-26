import SwiftUI

/// One place for the folder's own settings: its name, symbol, pin, automatic
/// calendar filing, move and delete. The individual menu actions stay in the
/// workspace menu too.
struct FolderSettingsSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var space: MemoraSpace
  @State private var isIconPickerPresented = false
  @State private var isRenaming = false
  @State private var isMoving = false
  @State private var isDeleting = false
  @State private var isAddingSeries = false
  @State private var deletionFailure = false

  init(space: MemoraSpace) {
    _space = State(initialValue: space)
  }

  private var liveSpace: MemoraSpace {
    model.space(id: space.id) ?? space
  }

  var body: some View {
    let current = liveSpace
    ZStack {
      MemoraPalette.background.ignoresSafeArea()
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          header
          iconControl(current)
          nameAndPinCard(current)
          autoFilingSection
          moveAndDeleteCard
          if deletionFailure {
            Text("フォルダを削除できませんでした。保存先と画面の状態を確認して、もう一度お試しください。")
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.danger)
              .padding(.horizontal, MemoraSpacing.xs)
          }
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.md)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .frame(maxWidth: .infinity)
      }
    }
    .memoraScreenEntrance()
    .sheet(isPresented: $isIconPickerPresented) {
      FolderIconPickerSheet(space: liveSpace)
    }
    .sheet(isPresented: $isRenaming) {
      RenameSpaceSheet(space: liveSpace)
    }
    .sheet(isPresented: $isMoving) {
      MoveFolderSheet(folder: liveSpace)
    }
    .sheet(isPresented: $isAddingSeries) {
      AutoFilingSeriesPickerSheet(folderID: space.id)
    }
    .confirmationDialog("このフォルダを削除しますか？", isPresented: $isDeleting, titleVisibility: .visible) {
      Button("削除", role: .destructive) { deleteFolder() }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("中の議事録・資料・成果物は削除しません。サブフォルダとファイルは上の階層へ、一番上なら未分類へ移ります。")
    }
    .presentationDetents([.large])
    .presentationDragIndicator(.visible)
    .presentationBackground(MemoraPalette.background)
  }

  private var header: some View {
    ZStack {
      Text("フォルダの設定")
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
        Button {
          InteractionFeedback.shared.send(.tap)
          dismiss()
        } label: {
          Image(icon: .checkmark, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.actionLabel)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .background(MemoraPalette.action, in: Circle())
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("完了")
      }
    }
  }

  private func iconControl(_ current: MemoraSpace) -> some View {
    Button {
      InteractionFeedback.shared.send(.tap)
      isIconPickerPresented = true
    } label: {
      FolderIconTile(symbol: current.symbol, tileSize: 96, iconSize: 56)
        .memoraDrawIn(on: FolderIcon.resolve(current.symbol))
        .overlay(alignment: .bottomTrailing) {
          Image(icon: .pencil, size: 19)
            .foregroundStyle(MemoraPalette.actionLabel)
            .frame(width: 32, height: 32)
            .background(MemoraPalette.action, in: Circle())
            .offset(x: 4, y: 4)
        }
        .frame(maxWidth: .infinity)
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityLabel("図柄を変更")
    .memoraEnter()
  }

  private func nameAndPinCard(_ current: MemoraSpace) -> some View {
    VStack(spacing: 0) {
      Button {
        InteractionFeedback.shared.send(.tap)
        isRenaming = true
      } label: {
        HStack(spacing: MemoraSpacing.md) {
          Text("名前")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          Text(current.name)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityLabel("名前、\(current.name)")
      .accessibilityHint("名前を変更します")
      MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
      HStack(spacing: MemoraSpacing.md) {
        Text("ライブラリの上に固定")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        Toggle(isOn: Binding(
          get: { current.pinnedAt != nil },
          set: { pinned in
            InteractionFeedback.shared.send(.tap)
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.45).delay(pinned ? 0.4 : 0)) {
              if pinned { _ = model.pinSpace(current.id) }
              else { _ = model.unpinSpace(current.id) }
            }
          }
        )) {
          Text("ライブラリの上に固定")
        }
        .labelsHidden()
        .tint(MemoraPalette.textPrimary)
        .accessibilityLabel("ライブラリの上に固定")
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: 52)
    }
    .background(MemoraPalette.card,
                in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .memoraEnter()
  }

  private var autoFilingSection: some View {
    let rules = model.filingRules(inFolder: space.id)
    return VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text("自動で入れる会議")
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .padding(.horizontal, MemoraSpacing.xs)
        .accessibilityAddTraits(.isHeader)
        .memoraEnter()
      VStack(spacing: 0) {
        ForEach(Array(rules.enumerated()), id: \.element.id) { index, rule in
          ruleRow(rule)
          MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
          if index == rules.count - 1 { EmptyView() }
        }
        Button {
          InteractionFeedback.shared.send(.tap)
          isAddingSeries = true
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .plus, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityHidden(true)
            Text("カレンダーから選ぶ")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: 0)
          }
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: 52)
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityLabel("カレンダーから選ぶ")
      }
      .background(MemoraPalette.card,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .memoraEnter()
      Text("カレンダーの予定から録音を始めると、このフォルダに入ります。")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, MemoraSpacing.xs)
    }
  }

  private func ruleRow(_ rule: MeetingAutoFilingRule) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: .calendar, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(rule.title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
        Text(ruleDetail(rule))
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(2)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Toggle(isOn: Binding(
        get: { rule.isEnabled },
        set: { enabled in
          InteractionFeedback.shared.send(.selection)
          _ = model.setAutoFilingRule(rule.id, isEnabled: enabled)
        }
      )) {
        Text(rule.title)
      }
      .labelsHidden()
      .tint(MemoraPalette.textPrimary)
      .accessibilityLabel("\(rule.title)を自動で入れる")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .frame(minHeight: 68)
  }

  private func ruleDetail(_ rule: MeetingAutoFilingRule) -> String {
    var parts = [rule.recurrenceSummary ?? "カレンダーの定例会"]
    if rule.isEnabled {
      if let lastFiledAt = rule.lastFiledAt {
        parts.append("前回 \(MemoraFormat.shortDate(lastFiledAt))")
      }
    } else {
      parts.append("止めています")
    }
    return parts.joined(separator: " · ")
  }

  private var moveAndDeleteCard: some View {
    VStack(spacing: 0) {
      Button {
        InteractionFeedback.shared.send(.tap)
        isMoving = true
      } label: {
        HStack(spacing: MemoraSpacing.md) {
          Image(icon: .folder, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
          Text("別のフォルダの中へ移す")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          MemoraDisclosureArrow()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityLabel("別のフォルダの中へ移す")
      MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
      Button {
        InteractionFeedback.shared.send(.tap)
        isDeleting = true
      } label: {
        HStack(spacing: MemoraSpacing.sm) {
          Text("フォルダを削除")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.danger)
          Spacer(minLength: 0)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityLabel("フォルダを削除")
    }
    .background(MemoraPalette.card,
                in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .memoraEnter()
  }

  private func deleteFolder() {
    guard model.deleteFolder(space.id) else {
      deletionFailure = true
      InteractionFeedback.shared.send(.error)
      return
    }
    InteractionFeedback.shared.send(.success)
    dismiss()
    if model.libraryPath.last == .space(space.id) {
      model.libraryPath.removeLast()
    }
  }
}
