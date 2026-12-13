import SwiftUI

/// The fixed footer: the person's profile (the single Settings entry) and the
/// new-chat action. Only the recent/chat list above it scrolls.
struct SidebarAccountFooter: View {
  @Environment(MemoraModel.self) private var model
  var onSettings: () -> Void
  var onNewChat: () -> Void

  private var initials: String {
    let name = model.profile.name.trimmingCharacters(in: .whitespacesAndNewlines)
    let fallback = model.account?.displayName ?? ""
    let source = name.isEmpty ? fallback : name
    guard let first = source.first else { return "M" }
    return String(first).uppercased()
  }

  var body: some View {
    HStack(spacing: 0) {
      Button(action: onSettings) {
        ZStack {
          if model.profile.avatarKind == .none {
            Circle().fill(MemoraPalette.selection)
            Text(initials)
              .font(.system(size: 18, weight: .bold))
              .foregroundStyle(MemoraPalette.textPrimary)
          } else {
            ProfileAvatar(profile: model.profile, size: 48)
          }
        }
        .frame(width: 48, height: 48)
        .clipShape(Circle())
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .overlay(alignment: .bottomTrailing) {
          Image(icon: .gearshape, size: 11)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(3)
            .background(.regularMaterial, in: Circle())
            .offset(x: 2, y: 2)
        }
        .contentShape(Circle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("プロフィールと設定")
      .accessibilityHint("設定を開きます")
      .accessibilityIdentifier("sidebar.settings")

      Spacer(minLength: 8)

      Button(action: onNewChat) {
        Text("新規チャット")
          .font(.system(size: 15, weight: .semibold))
          .foregroundStyle(MemoraPalette.actionLabel)
          .frame(width: 142, height: 48)
          .background(MemoraPalette.action, in: Capsule())
          .contentShape(Capsule())
      }
      .buttonStyle(.plain)
      .accessibilityHint("Ask AIで新しい会話を始めます")
      .accessibilityIdentifier("sidebar.newChat")
    }
    .padding(.leading, 21)
    .padding(.trailing, 24)
    .frame(height: 67)
    .background(.ultraThinMaterial)
    .overlay(alignment: .top) {
      Rectangle()
        .fill(MemoraPalette.border.opacity(0.35))
        .frame(height: 0.5)
    }
  }
}
