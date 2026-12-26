import SwiftUI

struct RecorderStatusToolbarButton: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.memoraToolbarControlSize) private var controlSize
  var compactWhenDisconnected = false

  var body: some View {
    let state = model.omiPairingManager.state
    let isConnected: Bool = if case .connected = state { true } else { false }
    let battery = isConnected ? model.omiPairingManager.batteryState.percentage : nil
    let status: String = switch state {
    case .idle, .remembered: "未接続"
    default: state.shortLabel
    }
    let batteryText: String? = battery.map { "\($0)%" }
    let labelTitle: String = batteryText ?? status
    let compactWidth: CGFloat? = compactWhenDisconnected ? controlSize : nil
    let labelHeight: CGFloat = compactWhenDisconnected ? controlSize : MemoraIconMetrics.slot
    Button {
      model.isRecorderConnectionPresented = true
    } label: {
      HStack(spacing: MemoraSpacing.xs) {
        ToolbarIconGlyph(icon: isConnected ? .dotRadiowavesLeftAndRight : .link)
        if !compactWhenDisconnected {
          Text(labelTitle)
            .font(MemoraTypography.metadata.weight(.medium))
            .monospacedDigit()
        }
      }
      .frame(width: compactWidth)
      .frame(minHeight: labelHeight, alignment: .center)
      .contentShape(Circle())
    }
    .accessibilityLabel("デバイスの接続状態")
    .accessibilityValue(battery.map { "\(status)、バッテリー\($0)%" } ?? status)
    .accessibilityHint("デバイスの接続画面を開きます")
    .accessibilityIdentifier("recorder.toolbarStatus")
  }
}
