import SwiftUI
import UIKit

/// The device connection flow. Every pairing state uses its own looping
/// drawing: ready, search, found, many, connecting, done, none, fail, off,
/// locked, lost and low battery. No example data is shown outside DEBUG.
struct OmiPairingView: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  var manager: OmiPairingManager
  var isReview = false

  @State private var hasStartedScan = false
  @State private var showsHelp = false
  @State private var showsOtherDeviceNotice = false
  @State private var hasCelebrated = false

  var body: some View {
    NavigationStack {
      Group {
        if isTroubleshooting {
          troubleshooting
        } else if shouldShowStateScreen {
          stateScreen
        } else {
          select
        }
      }
      .navigationTitle(navigationTitleText)
      .navigationBarTitleDisplayMode(.inline)
      .navigationBarBackButtonHidden(true)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .topBarLeading) {
          ToolbarIconButton(backTitle, icon: showsCloseIcon ? .xmark : .chevronLeft) { goBack() }
        }
      }
      .background(MemoraPalette.background)
    }
    .memoraScreenEntrance()
    .presentationDetents([.large])
    .presentationDragIndicator(.hidden)
    .onAppear {
      if isReview {
        switch manager.state {
        case .idle, .remembered:
          hasStartedScan = false
        default:
          hasStartedScan = true
        }
      }
      celebrateIfConnected()
    }
    .onDisappear {
      switch manager.state {
      case .connected, .lowBattery, .lost: return
      default: manager.cancelPairing()
      }
    }
    .onChange(of: manager.state) { _, state in
      switch state {
      case .connected:
        hasStartedScan = true
        showsHelp = false
        celebrateIfConnected()
      case .scanning, .preparing, .connecting, .scanFinished, .failed, .bluetoothOff,
           .unauthorized, .unsupported, .lost, .lowBattery:
        hasStartedScan = true
      case .idle, .remembered:
        break
      }
    }
    .alert("その他のデバイス", isPresented: $showsOtherDeviceNotice) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("Bluetoothレコーダーの直接接続はまだ対応していません。書き出した音声は、設定 › 録音 › 録音デバイスから取り込めます。")
    }
  }

  private var shouldShowStateScreen: Bool {
    if !hasStartedScan { return false }
    switch manager.state {
    case .idle, .remembered:
      return false
    default:
      return true
    }
  }

  private var screenTitle: String {
    hasStartedScan ? "デバイスを接続" : "デバイスを選択"
  }

  private var navigationTitleText: String {
    isTroubleshooting ? "接続のヘルプ" : screenTitle
  }

  private var backTitle: LocalizedStringKey {
    showsCloseIcon ? "閉じる" : "戻る"
  }

  private var showsCloseIcon: Bool {
    if isConnected || isLowBattery { return true }
    return !hasStartedScan
  }

  private func celebrateIfConnected() {
    guard isConnected, !hasCelebrated else { return }
    hasCelebrated = true
    InteractionFeedback.shared.send(.success)
  }

  private var select: some View {
    ScrollView {
      VStack(spacing: MemoraSpacing.md) {
        Button {
          InteractionFeedback.shared.send(.tap)
          hasStartedScan = true
          manager.startScanning()
        } label: {
          deviceCard(
            title: "Omi",
            detail: "Omiデバイスと接続"
          ) {
            MemoraLivingIllustration(illustration: .omi, width: 124)
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityIdentifier("device.select.omi")

        Button {
          showsOtherDeviceNotice = true
        } label: {
          deviceCard(
            title: "その他のデバイス",
            detail: "Bluetoothで検索"
          ) {
            MemoraLivingIllustration(illustration: .nearby, width: 124)
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityIdentifier("device.select.other")
      }
      .padding(.horizontal, MemoraSpacing.xxl)
      .padding(.top, MemoraSpacing.md)
    }
    .background(MemoraPalette.background)
  }

  private func deviceCard<Visual: View>(
    title: String,
    detail: String,
    @ViewBuilder visual: () -> Visual
  ) -> some View {
    HStack(spacing: MemoraSpacing.lg) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(title)
          .memoraCalmTitle(24)
          .lineLimit(2)
          .minimumScaleFactor(0.8)
          .fixedSize(horizontal: false, vertical: true)
        Text(detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      visual()
        .frame(width: 124, height: 100)
    }
    .padding(.leading, MemoraSpacing.xl)
    .padding(.trailing, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.lg)
    .frame(maxWidth: .infinity)
    .frame(minHeight: 150)
    .memoraTone(.suna)
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var stateScreen: some View {
    let state = pairingState
    return OmiPairingStateScreen(
      drawing: state.drawing,
      title: state.title,
      message: state.message,
      primaryTitle: state.primaryTitle,
      primaryAction: state.primaryAction,
      secondaryTitle: state.secondaryTitle,
      secondaryAction: state.secondaryAction,
      devices: state.allowsDeviceList ? manager.devices : [],
      onConnect: { device in
        InteractionFeedback.shared.send(.selection)
        manager.connect(to: device)
      },
      signalLabel: signalLabel(for:)
    )
  }

  private struct PairingPresentation {
    var drawing: String
    var title: String
    var message: String
    var primaryTitle: String?
    var primaryAction: (() -> Void)?
    var secondaryTitle: String?
    var secondaryAction: (() -> Void)?
    var allowsDeviceList = false
  }

  private var pairingState: PairingPresentation {
    let devices = manager.devices
    switch manager.state {
    case .preparing:
      return PairingPresentation(drawing: "pair-ready",
        title: "Bluetoothの準備をしています", message: "少し待ってください",
        primaryTitle: nil, primaryAction: nil, secondaryTitle: nil, secondaryAction: nil)
    case .scanning:
      if devices.count == 1, let device = devices.first {
        return foundPresentation(device)
      }
      if devices.count > 1 {
        return manyPresentation(devices)
      }
      return PairingPresentation(drawing: "pair-search",
        title: "録音機を探しています", message: "電源を入れて、iPhoneの近くに置いてください",
        primaryTitle: nil, primaryAction: nil,
        secondaryTitle: "やめる", secondaryAction: { stopScanning() })
    case .scanFinished:
      if devices.count == 1, let device = devices.first {
        return foundPresentation(device)
      }
      if devices.count > 1 {
        return manyPresentation(devices)
      }
      return PairingPresentation(drawing: "pair-none",
        title: "録音機が見つかりません", message: "電源が入っているか、近くにあるかを確かめてください",
        primaryTitle: "もう一度探す", primaryAction: { manager.startScanning() },
        secondaryTitle: nil, secondaryAction: nil)
    case .connecting(let name):
      return PairingPresentation(drawing: "pair-connecting",
        title: "\(name)とつないでいます", message: "そのまま近くに置いてください",
        primaryTitle: nil, primaryAction: nil,
        secondaryTitle: "やめる", secondaryAction: { stopScanning() })
    case .connected(let name):
      return PairingPresentation(drawing: "pair-done",
        title: "つながりました", message: "\(name)で録音できます",
        primaryTitle: "完了", primaryAction: { dismiss() },
        secondaryTitle: nil, secondaryAction: nil)
    case .failed:
      return PairingPresentation(drawing: "pair-fail",
        title: "つながりませんでした", message: "ほかの機器とつながっている時は、先に切ってください",
        primaryTitle: "もう一度つなぐ", primaryAction: { manager.startScanning() },
        secondaryTitle: nil, secondaryAction: nil)
    case .bluetoothOff:
      return PairingPresentation(drawing: "pair-off",
        title: "Bluetoothがオフです", message: "iPhoneの設定でオンにしてください",
        primaryTitle: "もう一度探す", primaryAction: { manager.startScanning() },
        secondaryTitle: nil, secondaryAction: nil)
    case .unauthorized:
      return PairingPresentation(drawing: "pair-locked",
        title: "Bluetoothの許可が必要です", message: "設定で、MemoraのBluetoothをオンにしてください",
        primaryTitle: "設定を開く", primaryAction: { openSettings() },
        secondaryTitle: nil, secondaryAction: nil)
    case .lost(let name):
      return PairingPresentation(drawing: "pair-lost",
        title: "\(name)との接続が切れました", message: "近くに戻すと、またつながります",
        primaryTitle: "もう一度つなぐ", primaryAction: { manager.startScanning() },
        secondaryTitle: nil, secondaryAction: nil)
    case .lowBattery(let name):
      return PairingPresentation(drawing: "pair-battery",
        title: "\(name)の電池が少なくなっています", message: "録音の前に充電してください",
        primaryTitle: nil, primaryAction: nil, secondaryTitle: nil, secondaryAction: nil)
    case .unsupported:
      return PairingPresentation(drawing: "pair-off",
        title: "この環境ではBluetoothを検索できません",
        message: "Bluetooth接続はiPhone実機で利用できます。書き出した音声は、設定 › 録音 › 録音デバイスから取り込めます。",
        primaryTitle: "閉じる", primaryAction: { dismiss() },
        secondaryTitle: nil, secondaryAction: nil)
    case .idle, .remembered:
      return PairingPresentation(drawing: "pair-search",
        title: "録音機を探しています", message: "電源を入れて、iPhoneの近くに置いてください",
        primaryTitle: nil, primaryAction: nil,
        secondaryTitle: "やめる", secondaryAction: { stopScanning() })
    }
  }

  private func foundPresentation(_ device: OmiPairingManager.Device) -> PairingPresentation {
    PairingPresentation(drawing: "pair-found",
      title: "\(device.name)が見つかりました", message: "すぐ近くにあります",
      primaryTitle: "つなぐ", primaryAction: { manager.connect(to: device) },
      secondaryTitle: nil, secondaryAction: nil)
  }

  private func manyPresentation(_ devices: [OmiPairingManager.Device]) -> PairingPresentation {
    PairingPresentation(drawing: "pair-many",
      title: "\(devices.count)台見つかりました", message: "つなぐものを選んでください",
      primaryTitle: nil, primaryAction: nil, secondaryTitle: nil, secondaryAction: nil,
      allowsDeviceList: true)
  }

  private func stopScanning() {
    manager.cancelPairing()
    hasStartedScan = false
    showsHelp = false
  }

  private func openSettings() {
    if let url = URL(string: UIApplication.openSettingsURLString) {
      openURL(url)
    }
  }

  private var isTroubleshooting: Bool {
    if showsHelp { return true }
    if case .unsupported = manager.state { return hasStartedScan }
    return false
  }

  private var troubleshooting: some View {
    DeviceTroubleshootingView(
      heading: "デバイスが見つからない場合",
      message: "以下の項目を確認して、もう一度デバイスを検索してください。",
      actionTitle: "もう一度検索する",
      action: {
        showsHelp = false
        manager.startScanning()
      }
    )
  }

  private func signalLabel(for strength: Int) -> String {
    switch strength {
    case (-55)...: "すぐ近く"
    case (-72)..<(-55): "近く"
    default: "少し離れています"
    }
  }

  private var isConnected: Bool {
    if case .connected = manager.state { return true }
    return false
  }

  private var isLowBattery: Bool {
    if case .lowBattery = manager.state { return true }
    return false
  }

  private func goBack() {
    if hasStartedScan, !isConnected, !isLowBattery {
      if case .lost = manager.state {
        dismiss()
        return
      }
      stopScanning()
    } else {
      dismiss()
    }
  }
}
