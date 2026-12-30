import SwiftUI

/// One pairing state: the exact looping drawing, a centred title and message,
/// one or two full-width actions, and an optional device list when several
/// recorders were found.
struct OmiPairingStateScreen: View {
  var drawing: String
  var title: String
  var message: String
  var primaryTitle: String?
  var primaryAction: (() -> Void)?
  var secondaryTitle: String?
  var secondaryAction: (() -> Void)?
  var devices: [OmiPairingManager.Device] = []
  var onConnect: (OmiPairingManager.Device) -> Void
  var signalLabel: (Int) -> String

  var body: some View {
    ScrollView {
      VStack(spacing: MemoraSpacing.xl) {
        Spacer(minLength: MemoraSpacing.section)
        MemoraLoopingDrawing(name: drawing)
          .frame(maxWidth: 220)
          .frame(maxWidth: .infinity)
          .accessibilityHidden(true)

        VStack(spacing: MemoraSpacing.sm) {
          Text(title)
            .memoraDrawingTitle()
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
          if !message.isEmpty {
            Text(message)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
              .multilineTextAlignment(.center)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)

        if !devices.isEmpty {
          VStack(spacing: MemoraSpacing.sm) {
            ForEach(devices) { device in
              Button {
                onConnect(device)
              } label: {
                HStack(spacing: MemoraSpacing.md) {
                  Text(device.name)
                    .font(MemoraTypography.body.weight(.medium))
                    .foregroundStyle(MemoraPalette.textPrimary)
                  Spacer(minLength: MemoraSpacing.sm)
                  Text(signalLabel(device.signalStrength))
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                }
                .padding(.horizontal, MemoraSpacing.lg)
                .frame(minHeight: 52)
                .background(MemoraPalette.card,
                            in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
              }
              .buttonStyle(MemoraRowButtonStyle())
            }
          }
          .frame(maxWidth: 360)
          .frame(maxWidth: .infinity)
        }

        Spacer(minLength: MemoraSpacing.section)

        VStack(spacing: MemoraSpacing.sm) {
          if let primaryTitle, let primaryAction {
            Button(primaryTitle, action: primaryAction)
              .buttonStyle(MemoraButtonStyle(height: 52))
          }
          if let secondaryTitle, let secondaryAction {
            Button(secondaryTitle, action: secondaryAction)
              .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 52))
          }
        }
        .frame(maxWidth: 360)
        .frame(maxWidth: .infinity)
      }
      .padding(.horizontal, MemoraSpacing.xxl)
      .frame(minHeight: 620, alignment: .top)
      .padding(.bottom, MemoraSpacing.lg)
    }
    .background(MemoraPalette.background)
  }
}
