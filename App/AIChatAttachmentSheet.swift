import SwiftUI
import UIKit

struct AIChatAttachmentSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.openURL) private var openURL
  var researchSelected = false
  var onResearch: (() -> Void)?
  var onSelect: (AIComposerAttachmentAction) -> Void
  var onPaste: () -> Void
  @State private var showsAllSkills = false
  @State private var calendarGranted = CalendarService.access == .granted
  @State private var calendarSettingsAlert = false
  @State private var gmail = GmailService.shared
  @State private var gmailError: String?

  private var attachmentActions: [AIComposerAttachmentAction] {
    [.camera, .photo, .file, .audio]
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
        attachmentGrid
        webAndPasteCard
        librarySection
        skillsSection
        connectionsSection
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.top, MemoraSpacing.xl)
      .padding(.bottom, MemoraSpacing.xxl)
      .frame(maxWidth: MemoraSpacing.readingWidth)
      .frame(maxWidth: .infinity)
    }
    .scrollBounceBehavior(.basedOnSize)
    .background(MemoraPalette.background)
    .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.fraction(0.89), .large])
    .presentationDragIndicator(.visible)
    .presentationBackground(MemoraPalette.background)
    .sheet(isPresented: $showsAllSkills) {
      NavigationStack {
        SkillsView(isSheetRoot: true)
          .toolbar {
            ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
              ToolbarIconButton("閉じる", icon: .xmark) { showsAllSkills = false }
            }
          }
      }
    }
    .alert("カレンダーへのアクセス", isPresented: $calendarSettingsAlert) {
      Button("設定を開く") {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
      }
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("カレンダーへのアクセスは「設定」アプリで変更できます。")
    }
    .alert("Gmailとつなげませんでした", isPresented: Binding(get: { gmailError != nil }, set: { if !$0 { gmailError = nil } })) {
      Button("閉じる", role: .cancel) { gmailError = nil }
    } message: {
      Text(gmailError ?? "")
    }
    .onAppear { calendarGranted = CalendarService.access == .granted }
    .onChange(of: model.currentTeamID) { _, _ in dismiss() }
    .onChange(of: model.isRestoring) { _, restoring in if restoring { dismiss() } }
  }

  private var attachmentGrid: some View {
    let columns = Array(repeating: GridItem(.flexible(), spacing: MemoraSpacing.sm),
      count: typeSize.isAccessibilitySize ? 2 : 4)
    return LazyVGrid(columns: columns, spacing: MemoraSpacing.sm) {
      ForEach(attachmentActions) { action in
        Button {
          select(action)
        } label: {
          VStack(spacing: MemoraSpacing.sm) {
            Image(icon: action.icon, size: 24)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityHidden(true)
            Text(action.displayTitle)
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textPrimary)
              .lineLimit(2)
              .multilineTextAlignment(.center)
          }
          .frame(maxWidth: .infinity, minHeight: 88)
          .padding(.horizontal, MemoraSpacing.xs)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .buttonStyle(MemoraRowButtonStyle())
        .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        .accessibilityLabel(action.displayTitle)
      }
    }
  }

  private var webAndPasteCard: some View {
    VStack(spacing: 0) {
      if let onResearch {
        Toggle(isOn: Binding(get: { researchSelected }, set: { _ in onResearch() })) {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .gCircle, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .accessibilityHidden(true)
            Text("Web検索")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
        }
        .tint(MemoraPalette.textPrimary)
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(minHeight: 52)
        .accessibilityLabel("Webで検索")
        MemoraRowDivider()
          .padding(.horizontal, MemoraSpacing.lg)
      }
      Button {
        onPaste()
        dismiss()
      } label: {
        HStack(spacing: MemoraSpacing.md) {
          Image(icon: .docOnDoc, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
          Text("コピーした文を入れる")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: 0)
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityLabel("コピーした文を入れる")
    }
    .background(MemoraPalette.card)
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var librarySection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      sectionTitle("ライブラリから")
      Button {
        select(.mention)
      } label: {
        HStack(spacing: MemoraSpacing.md) {
          Image(icon: .folderBadgeQuestionmark, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityHidden(true)
          Text("議事録と資料を選ぶ")
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
          Spacer(minLength: MemoraSpacing.sm)
          MemoraDisclosureArrow()
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
        .background(MemoraPalette.card)
        .contentShape(Rectangle())
      }
      .buttonStyle(MemoraRowButtonStyle())
      .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .accessibilityLabel("議事録と資料を選ぶ")
    }
  }

  private var availableSkills: [MemoraSkill] {
    Array(model.skillCatalog.filter { !model.disabledSkillIDs.contains($0.id) }.prefix(2))
  }

  @ViewBuilder
  private var skillsSection: some View {
    let skills = availableSkills
    if !skills.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        HStack(alignment: .firstTextBaseline) {
          sectionTitle("スキル")
          Spacer(minLength: MemoraSpacing.sm)
          Button("すべて") {
            InteractionFeedback.shared.send(.tap)
            showsAllSkills = true
          }
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .accessibilityLabel("スキルをすべて見る")
        }
        .padding(.horizontal, MemoraSpacing.xs)
        VStack(spacing: 0) {
          ForEach(Array(skills.enumerated()), id: \.element.id) { index, skill in
            Button {
              chooseSkill(skill)
            } label: {
              HStack(alignment: .top, spacing: MemoraSpacing.md) {
                skillIcon(skill)
                  .frame(width: 22, height: 22)
                  .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                  Text(skill.name)
                    .font(MemoraTypography.body)
                    .foregroundStyle(MemoraPalette.textPrimary)
                  Text(skill.summary)
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
              }
              .padding(.horizontal, MemoraSpacing.lg)
              .padding(.vertical, MemoraSpacing.md)
              .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
              .contentShape(Rectangle())
            }
            .buttonStyle(MemoraRowButtonStyle())
            .accessibilityLabel(skill.name)
            .accessibilityValue(skill.summary)
            .accessibilityHint("入力欄にこのスキルを入れます。自動では送信しません。")
            if index < skills.count - 1 {
              MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
            }
          }
        }
        .background(MemoraPalette.card)
        .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      }
    }
  }

  private func skillIcon(_ skill: MemoraSkill) -> some View {
    let icon = AIPluginIcon.resolve(pluginID: "skill:" + skill.id, name: skill.name, iconIdentifier: skill.iconIdentifier)
    return Image(icon: icon.icon, size: 22)
      .foregroundStyle(MemoraPalette.textPrimary)
  }

  private var connectionsSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      sectionTitle("連携")
      VStack(spacing: 0) {
        calendarRow
        if gmailRowVisible {
          MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg)
          gmailRow
        }
      }
      .background(MemoraPalette.card)
      .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
  }

  private var calendarRow: some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: .calendar, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityHidden(true)
      Text("カレンダー")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      Toggle("カレンダー", isOn: Binding(get: { calendarGranted }, set: { newValue in
        if newValue {
          Task {
            _ = await CalendarService.requestAccess()
            calendarGranted = CalendarService.access == .granted
            if !calendarGranted { calendarSettingsAlert = true }
          }
        } else {
          calendarSettingsAlert = true
        }
      }))
      .labelsHidden()
      .tint(MemoraPalette.textPrimary)
      .accessibilityLabel("カレンダー")
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: 52)
  }

  private var gmailRowVisible: Bool {
    IntegrationCatalog.services.contains { $0.id == "gmail" }
  }

  private var gmailRow: some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: .envelope, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityHidden(true)
      Text("Gmail")
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: MemoraSpacing.sm)
      if gmail.isConnected {
        Text("接続済み")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      } else if gmail.isWorking {
        MemoraSpinner(size: 16)
      } else {
        Button("つなぐ") {
          InteractionFeedback.shared.send(.tap)
          connectGmail()
        }
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .accessibilityLabel("Gmailをつなぐ")
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: 52)
  }

  private func sectionTitle(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.secondary.weight(.semibold))
      .foregroundStyle(MemoraPalette.textPrimary)
      .padding(.horizontal, MemoraSpacing.xs)
      .accessibilityAddTraits(.isHeader)
  }

  private func select(_ action: AIComposerAttachmentAction) {
    onSelect(action)
    dismiss()
  }

  private func chooseSkill(_ skill: MemoraSkill) {
    InteractionFeedback.shared.send(.tap)
    model.appendComposerMention(pluginID: "skill:" + skill.id, label: skill.name)
    model.composerFocusRequest = UUID()
    dismiss()
  }

  private func connectGmail() {
    Task {
      do {
        try await gmail.connect()
      } catch GmailError.cancelled {
        // Closing Google's sheet is not a failure to report.
      } catch {
        gmailError = error.localizedDescription
      }
    }
  }
}
