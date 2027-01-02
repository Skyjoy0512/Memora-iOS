import SwiftUI
#if DEBUG
import UniformTypeIdentifiers
#endif

struct ExternalRecorderSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @State private var isOmiPresented = false
  @State private var forcePairing = false
  #if DEBUG
  @State private var isDebugWatchImporterPresented = false
  #endif

  var body: some View {
    MemoraForm {
      if let notice = managerNotice {
        Section {
          HStack(alignment: .center, spacing: MemoraSpacing.md) {
            MemoraLoopingDrawing(name: notice.drawing)
              .frame(width: 64)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text(notice.title)
                .font(MemoraTypography.body.weight(.semibold))
                .foregroundStyle(MemoraPalette.textPrimary)
              Text(notice.message)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
        }
      }
      Section {
        watchInfoRow(
          title: watchCompanionTitle,
          detail: watchCompanionDetail
        )
        watchInfoRow(
          title: "取り込み待ち \(model.watchPendingImportCount)件",
          detail: watchPendingDetail
        )
      } header: {
        MemoraFormHeader {
          Text("Apple Watch")
        }
      }

      Section {
        Button {
          forcePairing = false
          isOmiPresented = true
        } label: {
          MemoraMenuRowContent {
            HStack(spacing: MemoraSpacing.md) {
              Image(icon: .antennaRadiowavesLeftAndRight, size: 24)
                .foregroundStyle(MemoraPalette.textPrimary)
                .frame(width: 44, height: 44)
                .background(MemoraPalette.selection,
                            in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(deviceTitle)
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textPrimary)
                Text(deviceSubtitle)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .fixedSize(horizontal: false, vertical: true)
              }
              Spacer(minLength: MemoraSpacing.sm)
            }
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityIdentifier("recorder.omi")
        .memoraEnter()
      }

      Section {
        Button {
          forcePairing = true
          isOmiPresented = true
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Image(icon: .plus, size: 22)
              .foregroundStyle(MemoraPalette.textPrimary)
              .frame(width: MemoraIconMetrics.slot)
              .accessibilityHidden(true)
            Text("Bluetoothでつなぐ")
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
            Spacer(minLength: MemoraSpacing.sm)
          }
          .frame(minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(MemoraRowButtonStyle())
        .memoraEnter()
      }

      Section {
        MemoraMenuLink {
          RecorderAudioImportView(title: "ほかのアプリの音声", isPlaud: false)
        } label: {
          importRowLabel(icon: .iphone, title: "ほかのアプリの音声",
                         detail: "ボイスメモなどから書き出したもの")
        }
        .accessibilityIdentifier("recorder.otherApps")
        .memoraEnter()

        MemoraMenuLink {
          RecorderAudioImportView(title: "PLAUDの場合", isPlaud: true)
        } label: {
          importRowLabel(icon: .squareAndArrowDown, title: "PLAUDの場合",
                         detail: "PLAUDアプリから書き出した音声")
        }
        .accessibilityIdentifier("recorder.plaud")
        .memoraEnter()

        MemoraMenuLink {
          RecorderAudioImportView(title: "ICレコーダーの音声", isPlaud: false)
        } label: {
          importRowLabel(icon: .mic, title: "ICレコーダーの音声",
                         detail: "ファイルアプリに入れたもの")
        }
        .accessibilityIdentifier("recorder.other")
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          Text("音声ファイルを取り込む")
        }
      }

      #if DEBUG
      Section {
        Button {
          isDebugWatchImporterPresented = true
        } label: {
          importRowLabel(icon: .squareAndArrowDown, title: "テスト用の録音を受け取る",
                         detail: "選んだ音声ファイルを、Watchから届いた録音として取り込みます")
        }
        .buttonStyle(MemoraRowButtonStyle())
        .memoraEnter()
      } header: {
        MemoraFormHeader {
          Text("テスト用")
        }
      }
      #endif

      Section {
        upcomingRow("オフラインの録音をまとめて受け取る")
        upcomingRow("デバイスの更新")
      } header: {
        MemoraFormHeader {
          Text("これから")
        }
      }
    }
    .navigationTitle("録音デバイス")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
    #if DEBUG
    .fileImporter(
      isPresented: $isDebugWatchImporterPresented,
      allowedContentTypes: [.audio],
      allowsMultipleSelection: false
    ) { result in
      guard case .success(let urls) = result, let url = urls.first else { return }
      receiveDebugWatchRecording(from: url)
    }
    #endif
    .fullScreenCover(isPresented: $isOmiPresented, onDismiss: { forcePairing = false }) {
      if !forcePairing && (OmiPairingManager.hasRememberedDevice || model.omiPairingManager.details != nil) {
        NavigationStack {
          OmiDeviceDetailView(manager: model.omiPairingManager)
            .toolbar {
              ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
                MinutesConfirmButton("完了") { isOmiPresented = false }
              }
            }
        }
      } else {
        OmiPairingView(manager: model.omiPairingManager)
      }
    }
  }

  #if DEBUG
  private func receiveDebugWatchRecording(from url: URL) {
    let accessing = url.startAccessingSecurityScopedResource()
    defer { if accessing { url.stopAccessingSecurityScopedResource() } }
    let fileExtension = url.pathExtension.isEmpty ? "m4a" : url.pathExtension
    let temporary = FileManager.default.temporaryDirectory
      .appendingPathComponent("watch-debug-\(UUID().uuidString).\(fileExtension)")
    do {
      try FileManager.default.copyItem(at: url, to: temporary)
    } catch {
      return
    }
    let now = Date()
    let metadata = WatchFileMetadata(
      recordingID: UUID(),
      partIndex: 0,
      partCount: 1,
      isFinal: true,
      recordingStartedAt: now,
      partStartedAt: now,
      duration: 0
    )
    model.receiveWatchAudioForTesting(fileURL: temporary, metadata: metadata)
  }
  #endif

  private static let watchReceivedFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.dateFormat = "M/d HH:mm"
    return formatter
  }()

  private var watchLastReceivedText: String {
    guard let date = model.watchLastReceivedAt else { return "まだ受け取っていません" }
    return "最後の受け取り \(Self.watchReceivedFormatter.string(from: date))"
  }

  private var watchCompanionTitle: String {
    switch model.watchCompanionAvailability {
    case .checking:
      "Watchの接続を確認しています"
    case .unavailable:
      "Watchの録音を受け取れません"
    case .notPaired:
      "Apple Watchとペアリングされていません"
    case .notInstalled:
      "WatchにMemoraが入っていません"
    case .ready:
      "Watchの録音を受け取れます"
    }
  }

  private var watchCompanionDetail: String {
    switch model.watchCompanionAvailability {
    case .checking:
      "しばらくお待ちください。"
    case .unavailable:
      "このiPhoneではWatchと接続できません。"
    case .notPaired:
      "Apple Watchアプリの「Watch」からペアリングしてください。"
    case .notInstalled:
      "Apple Watchアプリの「Watch」からMemoraをインストールしてください。"
    case .ready:
      watchLastReceivedText
    }
  }

  private var watchPendingDetail: String {
    guard model.watchPendingImportCount > 0 else {
      return "Watchで録音した音声は、届きしだい取り込みます。"
    }
    switch model.watchPendingImportReason {
    case .recordingInProgress:
      return "このiPhoneの録音が終わると取り込みます。"
    case .waitingForParts:
      return "続きのファイルが届くのを待っています。"
    case .unreadable:
      return "読み込めない音声があります。Watchからもう一度送ってください。"
    case .waiting, .none:
      return "取り込みの準備ができると取り込みます。"
    }
  }

  private func watchInfoRow(title: String, detail: String) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(title)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Text(detail)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .memoraFormRow()
    .accessibilityElement(children: .combine)
  }

  private var managerNotice: (drawing: String, title: String, message: String)? {
    switch model.omiPairingManager.state {
    case .lost(let name):
      return ("pair-lost", "\(name)との接続が切れました", "近くに戻すと、またつながります。")
    case .lowBattery(let name):
      return ("pair-battery", "\(name)の電池が少なくなっています", "録音の前に充電してください。")
    default:
      return nil
    }
  }

  private var deviceTitle: String {
    let manager = model.omiPairingManager
    if let details = manager.details, !details.name.isEmpty { return details.name }
    switch manager.state {
    case .connected(let name), .remembered(let name), .connecting(let name), .lowBattery(let name), .lost(let name):
      return name
    default:
      return "Omi"
    }
  }

  private var deviceSubtitle: String {
    let manager = model.omiPairingManager
    switch manager.state {
    case .connected(let name), .lowBattery(let name):
      if let battery = manager.batteryState.percentage {
        return "\(name)とつながっています · 電池 \(battery)%"
      }
      return manager.state == .connected(name) ? "つながっています" : "Omiの電池が少なくなっています"
    case .lost(let name):
      return "\(name)との接続が切れました"
    default:
      return manager.state.shortLabel
    }
  }

  private func importRowLabel(icon: MemoraIcon, title: String, detail: String) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: icon, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraIconMetrics.slot)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text(detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: MemoraSpacing.sm)
    }
    .memoraFormRow()
  }

  private func upcomingRow(_ title: String) -> some View {
    HStack(alignment: .center, spacing: MemoraSpacing.md) {
      Text(title)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: MemoraSpacing.sm)
      Text("準備中")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .padding(.horizontal, MemoraSpacing.sm)
        .padding(.vertical, MemoraSpacing.xxs)
        .background(MemoraPalette.selection, in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
    }
    .frame(minHeight: MemoraSpacing.touchTarget)
    .accessibilityElement(children: .combine)
    .memoraEnter()
  }
}
