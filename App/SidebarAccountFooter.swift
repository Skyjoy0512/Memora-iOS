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

  private var hasOwnName: Bool {
    !model.profile.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  /// The chosen picture, the face that goes with the name, or a silhouette
  /// until there is either.
  @ViewBuilder private var avatar: some View {
    if model.profile.avatarKind != .none {
      ProfileAvatar(profile: model.profile, size: 40)
        .clipShape(Circle())
    } else if hasOwnName {
      PersonAvatar(name: name, size: 40)
    } else {
      Image(icon: .person, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
    }
  }

  var body: some View {
    Button(action: onSettings) {
      HStack(spacing: MemoraSpacing.md) {
        avatar
          .frame(width: 40, height: 40)

        Text(name)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(1)

        Spacer(minLength: MemoraSpacing.sm)

        MemoraTapDrawing(name: "tap-settings", size: 22, trigger: settingsTaps) {
          Image(icon: .gearshape, size: 22)
            .foregroundStyle(MemoraPalette.textPrimary)
        }
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
      }
      .padding(.leading, MemoraSpacing.xxl)
      .padding(.trailing, MemoraSpacing.md)
      .frame(minHeight: MemoraSpacing.rowDetailedHeight)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .simultaneousGesture(TapGesture().onEnded { settingsTaps += 1 })
    .accessibilityLabel("設定")
    .accessibilityHint("プロフィール、AI、録音、外部連携を設定します")
    .accessibilityIdentifier("sidebar.settings")
    .background(MemoraPalette.secondaryBackground)
  }
}
