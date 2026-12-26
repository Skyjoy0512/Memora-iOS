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
  @State private var hasCelebrated = false

  var body: some View {
    NavigationStack {
      Group {
        if isTroubleshooting {
          troubleshooting
        } else {
          mainScreen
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
      if case .connected = manager.state { return }
      manager.cancelPairing()
    }
    .onChange(of: manager.state) { _, state in
      switch state {
      case .connected:
        hasStartedScan = true
        showsHelp = false
        celebrateIfConnected()
      case .scanning, .preparing, .connecting, .scanFinished:
        hasStartedScan = true
      default:
        break
      }
    }
    .alert("その他のデバイス", isPresented: $showsOtherDeviceNotice) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("Bluetoothレコーダーの直接接続はまだ対応していません。書き出した音声は、設定 › 録音 › 録音デバイスから取り込めます。")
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
    isConnected || !hasStartedScan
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
            Image("DeviceOmiPendant")
              .resizable()
              .scaledToFit()
              .frame(width: 114, height: 100)
              .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
              .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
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
            Image("DeviceBluetoothGlyph")
              .renderingMode(.template)
              .resizable()
              .scaledToFit()
              .frame(width: 114, height: 100)
              .foregroundStyle(MemoraPalette.textPrimary)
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
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .minimumScaleFactor(0.8)
          .fixedSize(horizontal: false, vertical: true)
        Text(detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      visual()
        .frame(width: 114, height: 100)
    }
    .padding(.leading, MemoraSpacing.xl)
    .padding(.trailing, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.lg)
    .frame(maxWidth: .infinity)
    .frame(minHeight: 132)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private var searching: some View {
    GeometryReader { proxy in
      ScrollView {
        VStack(spacing: 0) {
          Spacer(minLength: MemoraSpacing.section)

          MemoraLivingIllustration(illustration: .device)
            .frame(maxWidth: 232)
            .memoraEnter()

          Text(searchTitle)
            .memoraDrawingTitle()
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.center)
            .memoraTitleReveal()
            .accessibilityAddTraits(.isHeader)
            .padding(.top, MemoraSpacing.xl)

          Text(searchMessage)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .multilineTextAlignment(.center)
            .lineSpacing(MemoraSpacing.xs)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, MemoraSpacing.xs)
            .memoraEnter()

          if !manager.devices.isEmpty {
            VStack(spacing: MemoraSpacing.sm) {
              ForEach(manager.devices) { device in
                Button {
                  InteractionFeedback.shared.send(.selection)
                  manager.connect(to: device)
                } label: {
                  HStack(spacing: MemoraSpacing.md) {
                    Image("DeviceBluetoothGlyph")
                      .resizable()
                      .scaledToFit()
                      .frame(width: 22, height: 20)
                      .foregroundStyle(MemoraPalette.textPrimary)
                    Text(device.name)
                      .font(MemoraTypography.body.weight(.medium))
                      .foregroundStyle(MemoraPalette.textPrimary)
                    Spacer(minLength: MemoraSpacing.sm)
                    Text(signalLabel(for: device.signalStrength))
                      .font(MemoraTypography.metadata)
                      .foregroundStyle(MemoraPalette.textSecondary)
                  }
                  .padding(.horizontal, MemoraSpacing.lg)
                  .frame(height: 52)
                  .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
                  .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
                }
                .buttonStyle(MemoraRowButtonStyle())
              }
            }
            .padding(.top, MemoraSpacing.xl)
          }

          Spacer(minLength: MemoraSpacing.section)

          VStack(spacing: MemoraSpacing.sm) {
            Button {
              manager.cancelPairing()
              hasStartedScan = false
            } label: {
              Text("やめる")
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(SettingsWhiteButtonStyle(height: 48))

            Button("デバイスが見つからない場合") {
              showsHelp = true
            }
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .frame(minHeight: MemoraSpacing.touchTarget)
          }
          .memoraEnter()
        }
        .frame(minHeight: proxy.size.height, alignment: .top)
        .padding(.horizontal, MemoraSpacing.xxl)
        .padding(.bottom, MemoraSpacing.sm)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
    .background(MemoraPalette.background)
  }

  private var connected: some View {
    VStack(spacing: 0) {
      Spacer(minLength: MemoraSpacing.section)

      MemoraDoneFlower(width: 232)
        .memoraEnter()

      Text("接続できました")
        .memoraDrawingTitle()
        .foregroundStyle(MemoraPalette.textPrimary)
        .multilineTextAlignment(.center)
        .memoraTitleReveal()
        .accessibilityAddTraits(.isHeader)
        .padding(.top, MemoraSpacing.xl)

      Text("\(connectedName) が Memora に接続されました")
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, MemoraSpacing.sm)
        .memoraEnter()

      Spacer(minLength: MemoraSpacing.section)

      Button {
        dismiss()
      } label: {
        Text("完了")
          .frame(maxWidth: .infinity)
      }
      .buttonStyle(MemoraButtonStyle(height: 48))
      .memoraEnter()
    }
    .padding(.horizontal, MemoraSpacing.xxl)
    .padding(.bottom, MemoraSpacing.xxl)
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
      "Bluetooth接続はiPhone実機で利用できます。書き出した音声は、設定 › 録音 › 録音デバイスから取り込めます。"
    case .failed(let message):
      message
    default:
      "以下の項目を確認して、もう一度デバイスを検索してください。"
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
    default: "Omiの電源を入れて、\niPhoneの近くに置いてください"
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
