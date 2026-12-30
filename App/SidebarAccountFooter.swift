import SwiftUI

/// The fixed footer: one account row that opens Settings. The gear sits at the
/// trailing edge, where a native settings entry belongs; starting a new chat
/// stays in Ask AI's own header.
struct SidebarAccountFooter: View {
  @Environment(MemoraModel.self) private var model
  var onSettings: () -> Void
  @State private var settingsTaps = 0

  private var name: String {
    let profile = model.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
    if !profile.isEmpty { return profile }
    let account = model.account?.displayName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return account.isEmpty ? "このiPhone" : account
  }

  var body: some View {
    Button(action: onSettings) {
      HStack(spacing: MemoraSpacing.md) {
        ZStack {
          if model.profile.avatarKind == .none {
            Circle().fill(.memoraChip)
            Image(icon: .person, size: 20)
              .foregroundStyle(MemoraPalette.textPrimary)
          } else {
            ProfileAvatar(profile: model.profile, size: 40)
          }
        }
        .frame(width: 40, height: 40)
        .clipShape(Circle())

        VStack(alignment: .leading, spacing: 0) {
          Text(name)
            .font(MemoraTypography.secondary.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(1)
          Text("設定")
            .font(MemoraTypography.metadata)
            .foregroundStyle(.memoraQuiet)
        }

        Spacer(minLength: MemoraSpacing.sm)

        MemoraTapDrawing(name: "tap-settings", size: 22, trigger: settingsTaps) {
          Image(icon: .gearshape, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
      }
      .padding(.leading, MemoraSpacing.lg)
      .padding(.trailing, MemoraSpacing.xs)
      .frame(height: MemoraSpacing.rowDetailedHeight)
      .memoraTone(.suna, radius: MemoraRadius.source)
      .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.source, style: .continuous))
    }
    .buttonStyle(.plain)
    .simultaneousGesture(TapGesture().onEnded { settingsTaps += 1 })
    .accessibilityLabel("設定")
    .accessibilityHint("プロフィール、AI、録音、外部連携を設定します")
    .accessibilityIdentifier("sidebar.settings")
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.sm)
    .background(MemoraPalette.secondaryBackground)
  }
}
