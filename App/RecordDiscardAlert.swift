import SwiftUI

/// The Figma discard confirmation (`82:35`): a 300 × 184 glass alert over a
/// 22% scrim, with the recording sheet still visible behind it. This is a
/// modal confirmation, not a bottom sheet; the system owns the presentation,
/// and the card keeps the native glass surface.
struct RecordDiscardAlert: View {
  var onContinue: () -> Void
  var onDiscard: () -> Void

  @Environment(\.colorScheme) private var colorScheme
  @ScaledMetric(relativeTo: .headline) private var titleSize: CGFloat = 17
  @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 17
  @ScaledMetric(relativeTo: .headline) private var buttonSize: CGFloat = 17

  var body: some View {
    ZStack {
      Color.black.opacity(0.22)
        .ignoresSafeArea()

      VStack(alignment: .leading, spacing: 0) {
        Text("録音をやめますか？")
          .font(.system(size: min(titleSize, 30), weight: .semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, 8)

        Text("録音中の音声は保存されず、破棄されます。")
          .font(.system(size: min(bodySize, 30)))
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineSpacing(2.5)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.horizontal, 8)
          .padding(.top, 10)

        Color.clear
          .frame(height: 16)

        HStack(spacing: 8) {
          Button(action: onContinue) {
            Text("録音を続ける")
              .font(.system(size: min(buttonSize, 22), weight: .semibold))
              .foregroundStyle(MemoraPalette.actionLabel)
              .frame(maxWidth: .infinity, minHeight: 48)
              .background(MemoraPalette.action, in: Capsule())
              .contentShape(Capsule())
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("recording.discard.continue")

          Button(action: onDiscard) {
            Text("破棄する")
              .font(.system(size: min(buttonSize, 22), weight: .semibold))
              .foregroundStyle(MemoraPalette.danger)
              .frame(maxWidth: .infinity, minHeight: 48)
              .background(MemoraPalette.selection, in: Capsule())
              .contentShape(Capsule())
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("recording.discard.confirm")
        }
      }
      .padding(.horizontal, 14)
      .padding(.top, 22)
      .padding(.bottom, 14)
      .frame(maxWidth: .infinity, minHeight: 184, alignment: .topLeading)
      .containerRelativeFrame(.horizontal) { length, _ in
        min(300, max(0, length - 48))
      }
      .memoraGlass(in: RoundedRectangle(cornerRadius: 34), tint: colorScheme == .dark ? Color.black.opacity(0.55) : Color.white.opacity(0.85))
      .shadow(color: .black.opacity(0.25), radius: 24, y: 8)
      .accessibilityElement(children: .contain)
      .accessibilityLabel("録音をやめますか？")
    }
    .ignoresSafeArea()
    .presentationBackground(.clear)
  }
}
