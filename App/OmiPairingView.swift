import SwiftUI
import UIKit

/// The device connection flow. The Omi path is backed by
/// `OmiPairingManager`; the generic Bluetooth path is not implemented in this
/// build, so its card explains that instead of showing a fake scan.
struct OmiPairingView: View {
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  var manager: OmiPairingManager
  var isReview = false

  @State private var hasStartedScan = false
  @State private var showsHelp = false
  @State private var showsOtherDeviceNotice = false

  var body: some View {
    NavigationStack {
      Group {
        if isTroubleshooting {
          troubleshooting
        } else {
          mainScreen
            .navigationTitle(screenTitle)
        }
      }
      .navigationBarTitleDisplayMode(.inline)
      .navigationBarBackButtonHidden(true)
      .toolbar {
        ToolbarItem(placement: .principal) {
          Text(navigationTitleText)
            .font(.system(size: 18, weight: .medium))
        }
        ToolbarItem(placement: .topBarLeading) {
          ToolbarIconButton(backTitle, icon: .chevronLeft) { goBack() }
        }
      }
      .background(MemoraPalette.background)
    }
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
    }
    .onDisappear {
      if case .connected = manager.state { return }
      manager.cancelPairing()
    }
    .onChange(of: manager.state) { _, state in
      switch state {
      case .connected:
        hasStartedScan = true
        showsHelp = false
      case .scanning, .preparing, .connecting, .scanFinished:
        hasStartedScan = true
      default:
        break
      }
    }
    .alert("その他のデバイス", isPresented: $showsOtherDeviceNotice) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("Bluetoothレコーダーの直接接続はまだ対応していません。書き出した音声は、設定 › 録音と文字起こし › 外部レコーダーから取り込めます。")
    }
  }

  private var screenTitle: String {
    hasStartedScan ? "デバイスを接続" : "デバイスを選択"
  }

  private var navigationTitleText: String {
    isTroubleshooting ? "接続のヘルプ" : screenTitle
  }

  private var backTitle: LocalizedStringKey {
    hasStartedScan && !isConnected ? "戻る" : "閉じる"
  }

  @ViewBuilder
  private var mainScreen: some View {
    if isConnected, hasStartedScan {
      connected
    } else if hasStartedScan {
      searching
    } else {
      select
    }
  }

  private var select: some View {
    ScrollView {
      VStack(spacing: 12) {
        Button {
          InteractionFeedback.shared.send(.tap)
          hasStartedScan = true
          manager.startScanning()
        } label: {
          deviceCard(
            title: "Omi",
            detail: "Omiデバイスと接続",
            titleSize: 22
          ) {
            Image("DeviceOmiPendant")
              .resizable()
              .scaledToFit()
              .frame(width: 114, height: 100)
              .background(.white, in: RoundedRectangle(cornerRadius: 14))
              .clipShape(RoundedRectangle(cornerRadius: 14))
          }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("device.select.omi")

        Button {
          showsOtherDeviceNotice = true
        } label: {
          deviceCard(
            title: "その他のデバイス",
            detail: "Bluetoothで検索",
            titleSize: 18
          ) {
            Image("DeviceBluetoothGlyph")
              .renderingMode(.template)
              .resizable()
              .scaledToFit()
              .frame(width: 114, height: 100)
              .foregroundStyle(MemoraPalette.textPrimary)
          }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("device.select.other")
      }
      .padding(.horizontal, 24)
      .padding(.top, 12)
    }
    .background(MemoraPalette.background)
  }

  private func deviceCard<Visual: View>(
    title: String,
    detail: String,
    titleSize: CGFloat,
    @ViewBuilder visual: () -> Visual
  ) -> some View {
    HStack(spacing: 16) {
      VStack(alignment: .leading, spacing: 5) {
        Text(title)
          .font(.system(size: titleSize, weight: .medium))
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .minimumScaleFactor(0.8)
          .fixedSize(horizontal: false, vertical: true)
        Text(detail)
          .font(.system(size: 13))
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      visual()
        .frame(width: 114, height: 100)
    }
    .padding(.leading, 20)
    .padding(.trailing, 16)
    .padding(.vertical, 16)
    .frame(maxWidth: .infinity)
    .frame(minHeight: 132)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 22))
    .overlay {
      RoundedRectangle(cornerRadius: 22)
        .strokeBorder(MemoraPalette.border.opacity(0.8), lineWidth: 1)
    }
    .contentShape(RoundedRectangle(cornerRadius: 22))
  }

  private var searching: some View {
    ScrollView {
      VStack(spacing: 0) {
        rings
          .frame(height: 300)
          .padding(.top, 54)

        Text(searchTitle)
          .font(.system(size: 20, weight: .semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.center)
          .padding(.top, 45)

        Text(searchMessage)
          .font(.system(size: 14))
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.center)
          .lineSpacing(3)
          .padding(.top, 4)
          .padding(.horizontal, 24)

        if !manager.devices.isEmpty {
          VStack(spacing: 8) {
            ForEach(manager.devices) { device in
              Button {
                InteractionFeedback.shared.send(.selection)
                manager.connect(to: device)
              } label: {
                HStack(spacing: 12) {
                  Image("DeviceBluetoothGlyph")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 20)
                  Text(device.name)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(MemoraPalette.textPrimary)
                  Spacer(minLength: 8)
                  Text(signalLabel(for: device.signalStrength))
                    .font(.system(size: 12))
                    .foregroundStyle(MemoraPalette.textSecondary)
                }
                .padding(.horizontal, 16)
                .frame(height: 52)
                .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 14))
                .overlay {
                  RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(MemoraPalette.border, lineWidth: 1)
                }
                .contentShape(RoundedRectangle(cornerRadius: 14))
              }
              .buttonStyle(.plain)
            }
          }
          .padding(.horizontal, 24)
          .padding(.top, 22)
        }
      }
      .padding(.bottom, 24)
    }
    .background(MemoraPalette.background)
    .safeAreaInset(edge: .bottom) {
      VStack(spacing: 6) {
        Button {
          manager.cancelPairing()
          hasStartedScan = false
        } label: {
          Text("キャンセル")
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(MemoraPalette.selection, in: Capsule())
        }
        .buttonStyle(.plain)

        Button("デバイスが見つからない場合") {
          showsHelp = true
        }
        .font(.system(size: 13))
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minHeight: 32)
      }
      .padding(.horizontal, 24)
      .padding(.bottom, 10)
      .background(MemoraPalette.background)
    }
  }

  private var rings: some View {
    ZStack {
      ForEach([CGFloat(280), CGFloat(215), CGFloat(150), CGFloat(100)], id: \.self) { diameter in
        Circle()
          .stroke(MemoraPalette.border.opacity(0.65), lineWidth: 1)
          .frame(width: diameter, height: diameter)
      }

      Circle()
        .fill(MemoraPalette.card)
        .frame(width: 80, height: 80)
        .shadow(color: .black.opacity(0.08), radius: 12, y: 4)

      Image("DeviceBluetoothGlyph")
        .resizable()
        .scaledToFit()
        .frame(width: 76, height: 66)
    }
    .frame(maxWidth: .infinity)
  }

  private var connected: some View {
    VStack(spacing: 0) {
      Spacer().frame(height: 166)

      Circle()
        .fill(.black)
        .frame(width: 80, height: 80)
        .overlay {
          Image(icon: .checkmark, size: 30)
            .foregroundStyle(.white)
        }
        .accessibilityHidden(true)

      Text("接続が完了しました")
        .font(.system(size: 20, weight: .semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .padding(.top, 45)

      Text("\(connectedName) が Memora に接続されました。")
        .font(.system(size: 14))
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.top, 8)
        .multilineTextAlignment(.center)

      Spacer()

      Button {
        dismiss()
      } label: {
        Text("完了")
          .font(.system(size: 16, weight: .medium))
          .foregroundStyle(MemoraPalette.actionLabel)
          .frame(maxWidth: .infinity)
          .frame(height: 48)
          .background(MemoraPalette.action, in: Capsule())
      }
      .buttonStyle(.plain)
      .padding(.horizontal, 24)
      .padding(.bottom, 29)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(MemoraPalette.background)
  }

  private var isTroubleshooting: Bool {
    guard hasStartedScan else { return false }
    if showsHelp { return true }
    switch manager.state {
    case .failed, .bluetoothOff, .unauthorized, .unsupported:
      return true
    case .scanFinished:
      return manager.devices.isEmpty
    default:
      return false
    }
  }

  private var troubleshooting: some View {
    DeviceTroubleshootingView(
      heading: troubleshootingHeading,
      message: troubleshootingMessage,
      actionTitle: troubleshootingActionTitle,
      action: troubleshootingAction
    )
  }

  private var troubleshootingHeading: String {
    switch manager.state {
    case .bluetoothOff: "Bluetoothがオフです"
    case .unauthorized: "Bluetoothへのアクセスが必要です"
    case .unsupported: "この環境ではBluetoothを検索できません"
    case .failed: "接続できませんでした"
    default: "デバイスが見つからない場合"
    }
  }

  private var troubleshootingMessage: String {
    switch manager.state {
    case .bluetoothOff:
      "iPhoneの設定 › Bluetoothでオンにしてから、もう一度検索してください。"
    case .unauthorized:
      "設定からMemoraのBluetoothアクセスを許可してください。"
    case .unsupported:
      "Bluetooth接続はiPhone実機で利用できます。書き出した音声は、設定 › 録音と文字起こし › 外部レコーダーから取り込めます。"
    case .failed(let message):
      message
    default:
      "以下の項目を確認してから、もう一度デバイスを検索してください。"
    }
  }

  private var troubleshootingActionTitle: String {
    switch manager.state {
    case .unauthorized: "設定を開く"
    case .unsupported: "閉じる"
    default: "もう一度検索する"
    }
  }

  private func troubleshootingAction() {
    switch manager.state {
    case .unauthorized:
      if let url = URL(string: UIApplication.openSettingsURLString) {
        openURL(url)
      }
    case .unsupported:
      dismiss()
    default:
      showsHelp = false
      manager.startScanning()
    }
  }

  private var isConnected: Bool {
    if case .connected = manager.state { return true }
    return false
  }

  private var connectedName: String {
    if case .connected(let name) = manager.state { return name }
    return "Omi"
  }

  private var searchTitle: String {
    switch manager.state {
    case .connecting: "接続しています…"
    case .scanFinished where !manager.devices.isEmpty: "デバイスが見つかりました"
    default: "デバイスを探しています"
    }
  }

  private var searchMessage: String {
    switch manager.state {
    case .connecting: "しばらくお待ちください。"
    default: "接続するデバイスの電源を入れ、\niPhoneの近くに置いてください。"
    }
  }

  private func signalLabel(for strength: Int) -> String {
    switch strength {
    case (-55)...: "すぐ近く"
    case (-72)..<(-55): "近く"
    default: "少し離れています"
    }
  }

  private func goBack() {
    if hasStartedScan, !isConnected {
      manager.cancelPairing()
      hasStartedScan = false
      showsHelp = false
    } else {
      dismiss()
    }
  }
}
