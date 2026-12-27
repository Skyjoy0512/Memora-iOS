import SwiftUI

struct RecordPrivacySettingsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var target: RecordPrivacyTarget
  @State private var draft = RecordPrivacy()
  @State private var isSaving = false
  @State private var failure: String?

  init(meetingID: UUID) { target = .meeting(meetingID) }
  init(target: RecordPrivacyTarget) { self.target = target }

  private var canEditPermissions: Bool {
    draft.classification != .unknown && model.cloudReadingIsAvailable(for: target)
  }

  var body: some View {
    let allowedClassifications = RecordPrivacy.Classification.allCases.filter {
      $0.rank >= model.minimumPrivacyClassification(for: target).rank
    }
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          headerBlock
            .memoraEnter()

          Text("内容の区分")
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .padding(.horizontal, MemoraSpacing.xs)
            .padding(.top, MemoraSpacing.xxl)
            .accessibilityAddTraits(.isHeader)

          MemoraSectionPicker(
            items: allowedClassifications,
            selection: Binding(get: { draft.classification }, set: { classification in
              guard classification != draft.classification else { return }
              draft.classification = classification
              draft.revokeExternalPermissions()
            }),
            title: MinutesPrivacyLabel.title,
            compact: true,
            showsTrack: true
          )
          .disabled(!model.cloudReadingIsAvailable(for: target))
          .padding(.top, MemoraSpacing.md)
          .memoraEnter()

          Text("「まだ」の間は、自動では送りません。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, MemoraSpacing.xs)
            .padding(.top, MemoraSpacing.md)

          permissionsCard
            .padding(.top, MemoraSpacing.xl)
            .memoraEnter()

          notesBlock
            .padding(.top, MemoraSpacing.xl)
            .memoraEnter()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.top, MemoraSpacing.xs)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle("AIに送ってよいか")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }.disabled(isSaving)
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") { save() }
            .disabled(isSaving || !model.cloudReadingIsAvailable(for: target))
        }
      }
      .disabled(isSaving)
      .interactiveDismissDisabled(isSaving)
      .onAppear { draft = model.privacy(for: target) ?? RecordPrivacy() }
    }
    .memoraScreenEntrance()
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
  }

  private var headerBlock: some View {
    HStack(spacing: MemoraSpacing.xxl) {
      Image(icon: .lockShield, size: MinutesLayout.folderIcon)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MinutesLayout.folderTile, height: MinutesLayout.folderTile)
        .background(
          MemoraPalette.selection,
          in: RoundedRectangle(cornerRadius: MinutesLayout.folderTile * 0.28, style: .continuous)
        )
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(targetTitle)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
        Text(targetSubtitle)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(.horizontal, MemoraSpacing.xs)
    .frame(minHeight: 44)
  }

  private var permissionsCard: some View {
    VStack(spacing: 0) {
      permissionRow(
        title: "クラウドAIで使う",
        subtitle: "要約や質問の時に、文字だけ送る",
        isOn: $draft.allowsCloudAI
      )
      MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
      permissionRow(
        title: "決まった依頼で使う",
        subtitle: "決めた時間に動くAIが読む",
        isOn: $draft.allowsAutomaticAgentAccess
      )
      .disabled(!draft.allowsCloudAI)
      if model.supportsWebhookPermission(target) {
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        permissionRow(
          title: "ほかのサービスへ自動で送る",
          subtitle: "終わった時に、つないだ先へ",
          isOn: $draft.allowsAutomaticWebhook
        )
      }
      if model.supportsTeamPermission(target) {
        MemoraRowDivider(leadingInset: MemoraSpacing.lg, trailingInset: MemoraSpacing.lg)
        permissionRow(
          title: teamPermissionLabel,
          subtitle: nil,
          isOn: $draft.allowsTeamSharing
        )
      }
    }
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .disabled(!canEditPermissions)
  }

  private func permissionRow(
    title: String,
    subtitle: String?,
    isOn: Binding<Bool>
  ) -> some View {
    HStack(alignment: .center, spacing: MemoraSpacing.md) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
        if let subtitle {
          Text(subtitle)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityHidden(true)

      Toggle(title, isOn: isOn)
        .labelsHidden()
        .tint(MemoraPalette.action)
        .accessibilityLabel(title)
        .accessibilityHint(subtitle ?? "")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .frame(minHeight: MinutesLayout.cardRowMinHeight)
  }

  private var notesBlock: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Text("お客さま、医療、介護、未成年の人の話が入っている時は、送る前にもう一度見てください。声の特徴と場所の情報は、どの設定でも送りません。")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)

      if case .person = target {
        Text("人物名と人物メモの利用を許可します。写真と連絡先IDは送信しません。関連する会議・タスク・メモの許可はそれぞれ別に確認します。人物名や人物メモの編集・統合で、この許可は解除されます。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      } else {
        Text("今回だけクラウド要約を実行する送信確認とは別の設定です。過去の機密形式・用途による保護は一般テンプレートへの変更でも解除しません。声の特徴量は送信しません。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      if !model.cloudReadingIsAvailable(for: target) {
        Text("位置情報・自動検出した移動や滞在は外部AIへ送信しません。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
        Text("この記録の外部送信設定は閲覧のみです。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      } else if case .task = target {
        Text("元の録音に関連する記録は、元の録音の許可も必要です。タスクの元の会議を変更すると、そのタスクの外部利用許可は解除されます。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      if case .journal = target {
        Text("元の録音に関連する記録は、元の録音の許可も必要です。タスクの元の会議を変更すると、そのタスクの外部利用許可は解除されます。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      if let failure {
        Text(failure)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.danger)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .padding(.horizontal, MemoraSpacing.xs)
  }

  private var targetTitle: String {
    switch target {
    case .meeting(let id): model.meeting(id: id)?.displayTitle ?? "記録"
    case .person(let id): model.person(id: id)?.name ?? "人物"
    case .journal(let id): model.lifeLogEntries.first { $0.id == id }?.title ?? "記録"
    case .task(let id): model.tasks.first { $0.id == id }?.title ?? "タスク"
    }
  }

  private var targetSubtitle: String {
    switch target {
    case .meeting, .journal: "この記録だけの設定です"
    case .person: "この人物だけの設定です"
    case .task: "このタスクだけの設定です"
    }
  }

  private var teamPermissionLabel: String {
    if case .journal = target { return "元の録音のチーム用パッケージに含める" }
    return "チーム共有"
  }

  private func save() {
    isSaving = true
    Task {
      if await model.setRecordPrivacy(draft, target: target) { dismiss() }
      else { failure = "保存できませんでした。もう一度お試しください。" }
      isSaving = false
    }
  }
}
