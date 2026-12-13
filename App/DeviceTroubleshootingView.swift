import SwiftUI

/// The device troubleshooting screen from Figma `74:29`. The four checks are
/// shown as one card; the bottom action retries the scan or opens the relevant
/// system setting when the manager reports a permission/Bluetooth problem.
struct DeviceTroubleshootingView: View {
  var heading: String
  var message: String
  var actionTitle: String = "もう一度検索する"
  var action: () -> Void
  var secondaryTitle: String?
  var secondaryAction: (() -> Void)?

  private let steps: [(String, String)] = [
    ("デバイスの電源を確認", "電源が入っていることを確認してください。"),
    ("iPhoneの近くに置く", "デバイスとの距離を近づけてください。"),
    ("Bluetoothを確認", "iPhoneのBluetoothをオンにし、Memoraへのアクセスを許可してください。"),
    ("デバイスを再起動", "他の端末との接続を解除し、再起動してからお試しください。")
  ]

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Text(heading)
          .font(.system(size: 20, weight: .semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .fixedSize(horizontal: false, vertical: true)

        Text(message)
          .font(.system(size: 14))
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineSpacing(3)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.top, 8)

        VStack(spacing: 0) {
          ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
            HStack(alignment: .top, spacing: 14) {
              Text("\(index + 1)")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(MemoraPalette.textSecondary)
                .frame(width: 26, height: 26)
                .background(MemoraPalette.secondaryBackground, in: Circle())

              VStack(alignment: .leading, spacing: 4) {
                Text(step.0)
                  .font(.system(size: 15, weight: .medium))
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text(step.1)
                  .font(.system(size: 13))
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .fixedSize(horizontal: false, vertical: true)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 19)
            .padding(.horizontal, 16)

            if index < steps.count - 1 {
              Divider().padding(.leading, 56)
            }
          }
        }
        .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 18))
        .overlay {
          RoundedRectangle(cornerRadius: 18)
            .strokeBorder(MemoraPalette.border, lineWidth: 1)
        }
        .padding(.top, 40)
      }
      .padding(.horizontal, 24)
      .padding(.top, 18)
      .padding(.bottom, 120)
    }
    .background(MemoraPalette.background)
    .navigationTitle("接続のヘルプ")
    .navigationBarTitleDisplayMode(.inline)
    .safeAreaInset(edge: .bottom) {
      VStack(spacing: 10) {
        Button(action: action) {
          Text(actionTitle)
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(MemoraPalette.actionLabel)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(MemoraPalette.action, in: Capsule())
        }
        .buttonStyle(.plain)

        if let secondaryTitle, let secondaryAction {
          Button(secondaryTitle, action: secondaryAction)
            .font(.system(size: 14))
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(minHeight: 32)
        }
      }
      .padding(.horizontal, 24)
      .padding(.bottom, 29)
      .background(MemoraPalette.background)
    }
  }
}
