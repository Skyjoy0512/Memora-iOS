import SwiftUI

/// The wearable that records meetings, drawn as an outline so it sits with the
/// rest of the app's line iconography instead of reading as a product advert.
/// Tapping opens the recorder hub that owns pairing, battery and audio import.
struct HomeDeviceRow: View {
  @Environment(MemoraModel.self) private var model

  var body: some View {
    let state = model.omiPairingManager.state
    let battery = isConnected(state) ? model.omiPairingManager.batteryState.percentage : nil

    Button {
      InteractionFeedback.shared.send(.tap)
      model.isRecorderConnectionPresented = true
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image("omi-pendant-line")
          .resizable()
          .scaledToFit()
          .frame(width: 76, height: 80)
          .foregroundStyle(MemoraPalette.textSecondary)
          .accessibilityHidden(true)

        VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
          Text(deviceName)
            .font(.headline)
            .foregroundStyle(MemoraPalette.textPrimary)
          Text(detail(state, battery: battery))
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineLimit(1)
        }

        Spacer(minLength: MemoraSpacing.sm)

        Image(icon: .chevronRight, size: 11)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("外部レコーダー")
    .accessibilityValue(accessibilityValue(state, battery: battery))
    .accessibilityHint("Omiの接続と音声の取り込みを開きます")
    .accessibilityIdentifier("home.recorder")
  }

  private var deviceName: String {
    if let details = model.omiPairingManager.details { return details.name }
    switch model.omiPairingManager.state {
    case .remembered(let name), .connected(let name):
      return name.isEmpty ? "Omi" : name
    default:
      return "Omi"
    }
  }

  private func detail(_ state: OmiPairingManager.ConnectionState, battery: Int?) -> String {
    if let battery { return "接続済み · バッテリー\(battery)%" }
    return "外部レコーダー · \(state.shortLabel)"
  }

  private func accessibilityValue(_ state: OmiPairingManager.ConnectionState, battery: Int?) -> String {
    if let battery { return "Omi、接続済み、バッテリー\(battery)%" }
    return "Omi、\(state.shortLabel)"
  }

  private func isConnected(_ state: OmiPairingManager.ConnectionState) -> Bool {
    if case .connected = state { return true }
    return false
  }
}
