import SwiftUI

/// The fixed footer: one account row that opens Settings. The gear sits at the
/// trailing edge, where a native settings entry belongs; starting a new chat
/// stays in Ask AI's own header.
struct SidebarAccountFooter: View {
  @Environment(MemoraModel.self) private var model
  var onSettings: () -> Void

  private var initials: String {
    let name = model.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let fallback = model.account?.displayName ?? ""
    let source = name.isEmpty ? fallback : name
    guard let first = source.first else { return "M" }
    return String(first).uppercased()
  }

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
            Circle().fill(MemoraPalette.selection)
            Text(initials)
              .memoraFont(16, weight: .semibold)
              .foregroundStyle(MemoraPalette.textPrimary)
          } else {
            ProfileAvatar(profile: model.profile, size: 40)
          }
        }
        .frame(width: 40, height: 40)
        .clipShape(Circle())

        VStack(alignment: .leading, spacing: 1) {
          Text(name)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(MemoraPalette.textPrimary)
            .lineLimit(1)
          Text("設定")
            .font(.caption)
            .foregroundStyle(MemoraPalette.textSecondary)
        }

        Spacer(minLength: MemoraSpacing.sm)

        Image(icon: .gearshape, size: 18)
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
      }
      .padding(.leading, 20)
      .padding(.trailing, 12)
      .frame(height: 64)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("設定")
    .accessibilityHint("プロフィール、AI、録音、外部連携を設定します")
    .accessibilityIdentifier("sidebar.settings")
    .background(.ultraThinMaterial)
    .overlay(alignment: .top) {
      Rectangle()
        .fill(MemoraPalette.border.opacity(0.35))
        .frame(height: 0.5)
    }
  }
}
