import SwiftUI

struct SettingsNotesView: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var expanded: HelpTopic?

  private enum HelpTopic: String, CaseIterable, Identifiable {
    case record, transcription, backup, external, lock

    var id: Self { self }

    var question: String {
      switch self {
      case .record: "録音するには"
      case .transcription: "文字起こしがうまくいかない時"
      case .backup: "記録をなくさないために"
      case .external: "iPhoneの外に送るもの"
      case .lock: "ロック"
      }
    }

    var answer: String {
      switch self {
      case .record:
        "ホームの録音ボタンか、ライブラリの＋にある「録音する」を選びます。初回はマイクの許可が必要です。録音はこのiPhoneに保存され、止めると文字起こしと要約が始まります。BluetoothのマイクやOmiを使う時は「録音デバイス」からつなぎます。"
      case .transcription:
        "「文字起こし」で、使う方法と言葉を選べます。端末内の文字起こしは通信せず、初回だけ準備に少し時間がかかります。人名や専門用語は「用語集」に登録すると誤りを減らせます。録音中に文字が出ない時は「録音中」の「文字起こしを出す」が入っているか確認してください。"
      case .backup:
        "記録と音声はこのiPhoneに保存されます。「容量とバックアップ」から記録をファイルに書き出して、このiPhoneの外にも控えを置けます。毎週自動で書き出す設定も使えます。消した記録は、完全に消す前なら「最近削除した項目」から戻せます。"
      case .external:
        "「ロックと外部送信」で、クラウドAI・クラウドの文字起こし・Web検索・連携サービスのどれを使っているか確認できます。端末内AIはこのiPhoneの外に送りません。記録ごとに送ってよいかを変える時は、議事録の右上の「…」から選べます。"
      case .lock:
        "「ロックと外部送信」でFace IDのロックを設定できます。アプリを開いた時と、5分以上離れたあとに戻った時に解除を求めます。録音中はロックしません。"
      }
    }

    var settings: (category: SettingsCategory, title: String) {
      switch self {
      case .record: (.recorderDevice, "録音デバイスを開く")
      case .transcription: (.transcription, "文字起こしの設定を開く")
      case .backup: (.data, "容量とバックアップを開く")
      case .external, .lock: (.privacy, "ロックと外部送信を開く")
      }
    }
  }

  var body: some View {
    MemoraForm {
      Section {
        ForEach(Array(HelpTopic.allCases.enumerated()), id: \.element.id) { index, topic in
          topicRow(topic)
          if index < HelpTopic.allCases.count - 1 {
            Rectangle()
              .fill(MemoraPalette.border)
              .frame(height: 1)
              .accessibilityHidden(true)
          }
        }
      } header: {
        MemoraFormHeader {
          SettingsSectionTitle("知りたいことを選ぶ")
        }
      } footer: {
        MemoraFormFooter {
          Text("答えを開くと、関係する設定へのボタンが出ます。")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
    }
    .navigationTitle("ヘルプ")
    .navigationBarTitleDisplayMode(.inline)
    .memoraBackButton()
    .memoraScreenEntrance()
  }

  private func topicRow(_ topic: HelpTopic) -> some View {
    let isOpen = expanded == topic
    return VStack(alignment: .leading, spacing: 0) {
      Button {
        InteractionFeedback.shared.send(.tap)
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
          expanded = isOpen ? nil : topic
        }
      } label: {
        HStack(spacing: MemoraSpacing.sm) {
          Text(topic.question)
            .font(MemoraTypography.body)
            .foregroundStyle(MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: MemoraSpacing.sm)
          MemoraOpenArrow(isOpen: isOpen)
        }
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel(topic.question)
      .accessibilityValue(isOpen ? "開いています" : "閉じています")
      .accessibilityHint(isOpen ? "答えを閉じます" : "答えと設定のボタンを開きます")
      .accessibilityIdentifier("help.topic.\(topic.rawValue)")

      if isOpen {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          Text(topic.answer)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
            .lineSpacing(MemoraSpacing.xs)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("help.answer.\(topic.rawValue)")
          NavigationLink(value: SettingsRoute.category(topic.settings.category)) {
            Label(topic.settings.title, icon: .gearshape)
              .font(MemoraTypography.secondary.weight(.semibold))
              .foregroundStyle(MemoraPalette.textPrimary)
              .multilineTextAlignment(.leading)
              .fixedSize(horizontal: false, vertical: true)
              .frame(minHeight: MemoraSpacing.touchTarget)
              .padding(.horizontal, MemoraSpacing.md)
              .padding(.vertical, MemoraSpacing.xs)
              .background(MemoraPalette.selection, in: Capsule())
              .contentShape(Capsule())
          }
          .buttonStyle(.plain)
          .accessibilityIdentifier("help.settings.\(topic.rawValue)")
        }
        .padding(.bottom, MemoraSpacing.md)
        .transition(.opacity)
      }
    }
    .memoraFormRow()
  }
}
