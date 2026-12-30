import SwiftUI

struct RecorderStatusToolbarButton: View {
  @Environment(MemoraModel.self) private var model
  var compactWhenDisconnected = false

  var body: some View {
    let state = model.omiPairingManager.state
    let isConnected: Bool = if case .connected = state { true } else if case .lowBattery = state { true } else { false }
    let showsSmallNotice: Bool = if case .lost = state { true } else if case .lowBattery = state { true } else { false }
    let battery = isConnected ? model.omiPairingManager.batteryState.percentage : nil
    let status: String = switch state {
    case .idle, .remembered: "未接続"
    default: state.shortLabel
    }
    let batteryText: String? = battery.map { "\($0)%" }
    let labelTitle: String = switch state {
    case .lowBattery: status
    default: batteryText ?? status
    }
    Button {
      model.isRecorderConnectionPresented = true
    } label: {
      HStack(spacing: MemoraSpacing.xs) {
        ToolbarIconGlyph(icon: isConnected ? .dotRadiowavesLeftAndRight : .link)
        if !compactWhenDisconnected || showsSmallNotice {
          Text(labelTitle)
            .font(MemoraTypography.metadata.weight(.medium))
            .monospacedDigit()
            .lineLimit(1)
        }
      }
      .frame(minHeight: compactWhenDisconnected ? MemoraSpacing.touchTarget : MemoraIconMetrics.slot,
             alignment: .center)
      .contentShape(Circle())
    }
    .accessibilityLabel("デバイスの接続状態")
    .accessibilityValue(battery.map { "\(status)、バッテリー\($0)%" } ?? status)
    .accessibilityHint("デバイスの接続画面を開きます")
    .accessibilityIdentifier("recorder.toolbarStatus")
  }
}

/// The same recorder status entry inside the Library options menu.
struct RecorderStatusMenuButton: View {
  @Environment(MemoraModel.self) private var model

  var body: some View {
    let state = model.omiPairingManager.state
    let isConnected: Bool = if case .connected = state { true } else if case .lowBattery = state { true } else { false }
    let battery = isConnected ? model.omiPairingManager.batteryState.percentage : nil
    let status: String = switch state {
    case .idle, .remembered: "未接続"
    default: state.shortLabel
    }
    let value = battery.map { "\(status)、バッテリー\($0)%" } ?? status
    Button {
      InteractionFeedback.shared.send(.tap)
      model.isRecorderConnectionPresented = true
    } label: {
      Label("録音デバイス（\(status)）", icon: isConnected ? .dotRadiowavesLeftAndRight : .link)
    }
    .accessibilityLabel("録音デバイス、\(value)")
    .accessibilityHint("録音デバイスの接続画面を開きます")
    .accessibilityIdentifier("recorder.toolbarStatus")
  }
}
