import SwiftUI

/// Names a new team. Its records are kept in the cloud and every member can
/// see and edit them; the personal workspace is untouched.
struct TeamCreateSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var name = ""
  @State private var isWorking = false
  @State private var errorMessage: String?
  @FocusState private var isNameFocused: Bool

  private var teamsAvailable: Bool {
    !(model.teamBackend is UnconfiguredTeamBackend)
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          MemoraLivingIllustration(illustration: .people, width: 210)
            .frame(maxWidth: .infinity)
            .padding(.top, MemoraSpacing.xl)
            .memoraEnter()

          Text("チームの名前")
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .padding(.top, MemoraSpacing.xxl)
            .memoraEnter()

          TextField("山の手スタジオ", text: $name)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .focused($isNameFocused)
            .submitLabel(.done)
            .onSubmit(create)
            .padding(.horizontal, MemoraSpacing.lg)
            .frame(minHeight: 52)
            .background(MemoraPalette.card,
                        in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
            .padding(.top, MemoraSpacing.md)
            .memoraEnter()

          infoCard
            .padding(.top, MemoraSpacing.xl)
            .memoraEnter()

          if !teamsAvailable {
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
              Text("準備中")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .padding(.horizontal, MemoraSpacing.sm)
                .padding(.vertical, MemoraSpacing.xxs)
                .background(MemoraPalette.selection, in: Capsule())
              Text("今はまだ作れません")
                .font(MemoraTypography.secondary)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, MemoraSpacing.xl)
            .memoraEnter()
          }

          if let errorMessage {
            VStack(alignment: .leading, spacing: MemoraSpacing.md) {
              Text(errorMessage)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.danger)
                .fixedSize(horizontal: false, vertical: true)
              if !model.hasTeamPlan {
                Button("プランを見る") {
                  dismiss()
                  model.isPaywallPresented = true
                }
                .font(MemoraTypography.secondary)
                .frame(minHeight: MemoraSpacing.touchTarget)
              }
            }
            .padding(.top, MemoraSpacing.lg)
          }
        }
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.bottom, MemoraSpacing.section)
      }
      .background(MemoraPalette.background)
      .scrollBounceBehavior(.basedOnSize)
      .navigationTitle("チームを作る")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        submitButton
          .padding(.horizontal, MemoraSpacing.xl)
          .padding(.top, MemoraSpacing.sm)
          .padding(.bottom, MemoraSpacing.sm)
          .background(MemoraPalette.background)
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .memoraScreenEntrance()
  }

  private var infoCard: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      infoRow(icon: .cloud, text: "チームのファイルはクラウドに置き、全員が見て直せます")
      MemoraRowDivider()
      infoRow(icon: .iphone, text: "個人のファイルは、このiPhoneに残ります")
      MemoraRowDivider()
      infoRow(icon: .creditcard, text: "チームプラン \(MemoraPlan.team.priceLabel)")
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func infoRow(icon: MemoraIcon, text: String) -> some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Image(icon: icon, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraIconMetrics.slot)
        .accessibilityHidden(true)
      Text(text)
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder
  private var submitButton: some View {
    if teamsAvailable {
      Button(action: create) {
        Group {
          if isWorking {
            MemoraSpinner(color: MemoraPalette.actionLabel)
          } else {
            Text("チームを作る")
          }
        }
        .frame(maxWidth: .infinity)
      }
      .buttonStyle(MemoraButtonStyle(height: 52))
      .disabled(trimmedName.isEmpty || isWorking)
    } else {
      Button {} label: {
        Text("チームを作る")
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(maxWidth: .infinity, minHeight: 52)
          .background(MemoraPalette.selection, in: Capsule())
      }
      .buttonStyle(.plain)
      .disabled(true)
      .accessibilityHint("チームの作成は、サービス接続後に利用できます。")
    }
  }

  private var trimmedName: String {
    name.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  private func create() {
    guard !trimmedName.isEmpty, !isWorking, teamsAvailable else { return }
    isWorking = true
    errorMessage = nil
    Task {
      do {
        try await model.createTeam(named: trimmedName)
        dismiss()
      } catch {
        errorMessage = error.memoraUserMessage
      }
      isWorking = false
    }
  }
}
