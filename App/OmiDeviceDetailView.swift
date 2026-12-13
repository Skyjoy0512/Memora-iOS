import SwiftUI

/// The Omi device detail page from Figma `74:81`. Real connection, battery,
/// firmware, model and identifier values come from `OmiPairingManager`. Rows
/// for capabilities this build does not provide (firmware update, offline sync,
/// auto sync, sync notifications, diagnostics) say so instead of pretending to
/// work; the transcription-language row opens the real setting.
struct OmiDeviceDetailView: View {
  @Environment(\.dismiss) private var dismiss
  @AppStorage("memora.transcriptionLanguage") private var transcriptionLanguage = RecognitionLanguage.japanese
  var manager: OmiPairingManager

  @State private var isUnpairingPresented = false
  @State private var notice: String?

  private var details: OmiPairingManager.DeviceDetails? { manager.details }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        header

        sectionLabel("デバイスの状態")
        batteryCard

        sectionLabel("デバイス設定")
        settingsCard

        sectionLabel("サポート")
        supportCard

        sectionLabel("デバイス情報")
        infoCard

        sectionLabel("ハードウェア")
        hardwareCard

        unpairButton
          .padding(.top, 22)

        Text("登録を解除すると、次回の接続時に再ペアリングが必要になります。")
          .font(.system(size: 12))
          .foregroundStyle(MemoraPalette.textSecondary)
          .padding(.top, 8)
          .padding(.horizontal, 4)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(.horizontal, 24)
      .padding(.top, 10)
      .padding(.bottom, 34)
    }
    .background(MemoraPalette.background)
    .navigationTitle("デバイス詳細")
    .navigationBarTitleDisplayMode(.inline)
    .confirmationDialog("ペアリングを解除しますか？", isPresented: $isUnpairingPresented, titleVisibility: .visible) {
      Button("解除", role: .destructive) {
        manager.disconnect()
        dismiss()
      }
      Button("キャンセル", role: .cancel) {}
    } message: {
      Text("保存した録音は残ります。再び使うときは接続し直してください。")
    }
    .alert("この機能について", isPresented: Binding(
      get: { notice != nil },
      set: { if !$0 { notice = nil } }
    )) {
      Button("閉じる", role: .cancel) { notice = nil }
    } message: {
      Text(notice ?? "")
    }
  }

  private var header: some View {
    VStack(spacing: 5) {
      Image("DeviceOmiPendant")
        .resizable()
        .scaledToFit()
        .frame(width: 130, height: 108)
        .background(.white, in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))

      Text(deviceName)
        .font(.system(size: 22, weight: .semibold))
        .foregroundStyle(MemoraPalette.textPrimary)

      HStack(spacing: 6) {
        Circle()
          .fill(isConnected ? MemoraPalette.textPrimary : MemoraPalette.textSecondary)
          .frame(width: 6, height: 6)
        Text(isConnected ? "接続済み" : "未接続")
          .font(.system(size: 13))
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .frame(maxWidth: .infinity)
    .padding(.vertical, 18)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 22))
    .overlay {
      RoundedRectangle(cornerRadius: 22)
        .strokeBorder(MemoraPalette.border, lineWidth: 1)
    }
  }

  private var batteryCard: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("バッテリー残量")
          .font(.system(size: 15))
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer()
        Text(batteryPercent)
          .font(.system(size: 17, weight: .semibold))
          .foregroundStyle(MemoraPalette.textPrimary)
          .monospacedDigit()
      }
      if let percentage = manager.batteryState.percentage {
        ProgressView(value: Double(percentage), total: 100)
          .tint(MemoraPalette.textPrimary)
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 14)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 18))
    .overlay {
      RoundedRectangle(cornerRadius: 18)
        .strokeBorder(MemoraPalette.border, lineWidth: 1)
    }
  }

  private var settingsCard: some View {
    card {
      actionRow("ファームウェアアップデート", value: nil) {
        notice = "アプリからのファームウェア更新は未対応です。"
      }
      divider
      actionRow("オフライン同期", value: nil) {
        notice = "オフライン同期は準備中です。"
      }
      divider
      NavigationLink {
        SpeechRecognitionSettingsView()
      } label: {
        rowLabel("文字起こし言語", value: transcriptionLanguage.label, chevron: true)
      }
      .buttonStyle(.plain)
      divider
      staticRow("自動同期", value: "準備中")
      divider
      staticRow("同期状態の通知", value: "準備中")
    }
  }

  private var supportCard: some View {
    card {
      actionRow("診断", value: nil) {
        notice = "診断は設定 › 診断とプレビューから実行できます。"
      }
      divider
      actionRow("充電の問題", value: nil) {
        notice = "付属のケーブルと充電器を使用し、Omiが充電中であることを確認してください。改善しない場合は、ペアリングを解除して再接続してください。"
      }
    }
  }

  private var infoCard: some View {
    card {
      staticRow("デバイス名", value: deviceName)
      divider
      staticRow("ファームウェア", value: details?.firmwareVersion ?? "未取得")
      divider
      staticRow("デバイスID", value: shortIdentifier)
    }
  }

  private var hardwareCard: some View {
    card {
      staticRow("ハードウェアリビジョン", value: "未取得")
      divider
      staticRow("モデル番号", value: details?.model ?? "未取得")
      divider
      staticRow("製造元", value: details?.manufacturer ?? "未取得")
    }
  }

  private var unpairButton: some View {
    Button {
      isUnpairingPresented = true
    } label: {
      Text("ペアリングを解除")
        .font(.system(size: 15, weight: .medium))
        .foregroundStyle(MemoraPalette.danger)
        .frame(maxWidth: .infinity)
        .frame(height: 48)
        .background(MemoraPalette.card, in: Capsule())
        .overlay {
          Capsule().strokeBorder(MemoraPalette.border, lineWidth: 1)
        }
    }
    .buttonStyle(.plain)
  }

  private func sectionLabel(_ title: String) -> some View {
    Text(title)
      .font(.system(size: 13))
      .foregroundStyle(MemoraPalette.textSecondary)
      .padding(.top, 18)
      .padding(.bottom, 8)
      .padding(.horizontal, 4)
  }

  private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
    VStack(spacing: 0) { content() }
      .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: 18))
      .overlay {
        RoundedRectangle(cornerRadius: 18)
          .strokeBorder(MemoraPalette.border, lineWidth: 1)
      }
  }

  private var divider: some View {
    Divider().padding(.leading, 16)
  }

  private func actionRow(_ title: String, value: String?, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      rowLabel(title, value: value, chevron: true)
    }
    .buttonStyle(.plain)
  }

  private func staticRow(_ title: String, value: String) -> some View {
    rowLabel(title, value: value, chevron: false)
  }

  private func rowLabel(_ title: String, value: String?, chevron: Bool) -> some View {
    HStack(spacing: 8) {
      Text(title)
        .font(.system(size: 15))
        .foregroundStyle(MemoraPalette.textPrimary)
      Spacer(minLength: 8)
      if let value {
        Text(value)
          .font(.system(size: 15))
          .foregroundStyle(MemoraPalette.textSecondary)
          .multilineTextAlignment(.trailing)
          .lineLimit(1)
      }
      if chevron {
        Image(icon: .chevronRight, size: 14)
          .foregroundStyle(MemoraPalette.textSecondary)
      }
    }
    .padding(.horizontal, 16)
    .frame(minHeight: 56)
    .contentShape(Rectangle())
  }

  private var isConnected: Bool {
    if case .connected = manager.state { return true }
    return false
  }

  private var deviceName: String {
    if let details { return details.name }
    if case .connected(let name) = manager.state { return name }
    if case .remembered(let name) = manager.state { return name }
    return "Omi"
  }

  private var batteryPercent: String {
    manager.batteryState.percentage.map { "\($0)%" } ?? "未取得"
  }

  private var shortIdentifier: String {
    guard let identifier = details?.identifier.uuidString else { return "未取得" }
    return String(identifier.prefix(8)).uppercased()
  }
}
