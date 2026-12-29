import SwiftUI

/// What the journal keeps. Location and Omi recording are honestly marked as
/// not ready yet; the rest are local preferences and never change records.
struct JournalSettingsView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @AppStorage(JournalPreferences.includeRecordingsKey) private var includeRecordings = true
  @AppStorage(JournalPreferences.includeCalendarKey) private var includeCalendar = true
  @AppStorage(JournalPreferences.includePhotosKey) private var includePhotos = true
  @AppStorage(JournalPreferences.healthReviewKey) private var includeHealth = false
  @AppStorage(JournalPreferences.recapTimeMinutesKey) private var recapTimeMinutes = JournalPreferences.defaultRecapTimeMinutes
  @Environment(\.dynamicTypeSize) private var typeSize

  @State private var excludedCount = 0
  @State private var showsRecapTime = false

  var body: some View {
    MemoraForm {
      Section {
        Toggle(isOn: $includeRecordings) {
          settingRow(icon: .waveform, title: "議事録と録音", detail: "今あるものをそのまま並べます")
        }
        Toggle(isOn: $includeCalendar) {
          settingRow(icon: .calendar, title: "予定", detail: "つないだカレンダーから")
        }
        Toggle(isOn: $includePhotos) {
          settingRow(icon: .photo, title: "写真", detail: "撮った時刻と場所を見ます")
        }
        Toggle(isOn: $includeHealth) {
          settingRow(icon: .waveformPathEcg, title: "健康", detail: "歩数と睡眠。ふりかえりの中だけで見ます")
        }
        comingSoonToggle(icon: .mappin, title: "場所", detail: "着いた所と、移動した時間")
        comingSoonToggle(
          icon: .antennaRadiowavesLeftAndRight,
          title: "Omiの録音",
          detail: "話している時だけ録ります"
        )
      }

      Section {
        Toggle(isOn: .constant(true)) {
          plainSettingRow(title: "仕事の共有とワークに使わない", detail: "チャットで自分が聞いた時だけ使います")
        }
        .accessibilityHint("生活の記録は仕事の共有とワークに使いません")
        comingSoonPlainToggle(
          title: "録る前に知らせる",
          detail: "家族や友だちに、録っていることが伝わる音"
        )
        NavigationLink {
          ExcludedPlacesView()
        } label: {
          if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("残さない場所と時間")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
              HStack(spacing: MemoraSpacing.sm) {
                Spacer(minLength: 0)
                Text("\(excludedCount)件")
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textSecondary)
                MemoraDisclosureArrow()
              }
            }
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
          } else {
            HStack(spacing: MemoraSpacing.sm) {
              Text("残さない場所と時間")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: MemoraSpacing.sm)
              Text("\(excludedCount)件")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
              MemoraDisclosureArrow()
            }
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .navigationLinkIndicatorVisibility(.hidden)
        .accessibilityLabel("残さない場所と時間、\(excludedCount)件")
      } header: {
        MemoraFormHeader {
          Text("生活の記録")
        }
      }

      Section {
        Button {
          InteractionFeedback.shared.send(.tap)
          showsRecapTime = true
        } label: {
          if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text("ふりかえりを出す時刻")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
              HStack(spacing: MemoraSpacing.sm) {
                Spacer(minLength: 0)
                Text(JournalPreferences.timeText(minutes: recapTimeMinutes))
                  .font(MemoraTypography.body)
                  .foregroundStyle(MemoraPalette.textSecondary)
                MemoraDisclosureArrow()
              }
            }
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
          } else {
            HStack(spacing: MemoraSpacing.sm) {
              Text("ふりかえりを出す時刻")
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
              Spacer(minLength: MemoraSpacing.sm)
              Text(JournalPreferences.timeText(minutes: recapTimeMinutes))
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textSecondary)
              MemoraDisclosureArrow()
            }
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
          }
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityLabel("ふりかえりを出す時刻、\(JournalPreferences.timeText(minutes: recapTimeMinutes))")
        .accessibilityHint("時刻を変えます")
      } footer: {
        MemoraFormFooter {
        Text("場所と写真の情報は、このiPhoneに置きます。")

        }
      }
    }
    .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
    .safeAreaInset(edge: .top, spacing: 0) {
      topBar
        .background { MemoraHeaderCover() }
    }
    .toolbar(.hidden, for: .navigationBar)
    .sheet(isPresented: $showsRecapTime) {
      JournalRecapTimeSheet(minutes: $recapTimeMinutes)
    }
    .onAppear {
      excludedCount = AutoLocationLogger.excludedPlaces.count
    }
  }

  private var topBar: some View {
    ZStack {
      Text("ジャーナルに残すもの")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(1)
        .accessibilityAddTraits(.isHeader)
      HStack {
        Button {
          InteractionFeedback.shared.send(.tap)
          dismiss()
        } label: {
          ToolbarIconGlyph(icon: .chevronLeft)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("戻る")
        .memoraGlass(in: Circle(), interactive: true, backed: false)
        Spacer(minLength: 0)
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(minHeight: MemoraSpacing.touchTarget)
    .padding(.bottom, MemoraSpacing.xs)
  }

  private func settingRow(icon: MemoraIcon, title: String, detail: String) -> some View {
    HStack(spacing: MemoraSpacing.md) {
      Image(icon: icon, size: 22)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Text(detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }.memoraFormRow()
    }
  }

  private func comingSoonToggle(icon: MemoraIcon, title: String, detail: String) -> some View {
    Toggle(isOn: .constant(false)) {
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          settingRow(icon: icon, title: title, detail: detail)
          Text("準備中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      } else {
        HStack(spacing: MemoraSpacing.sm) {
          settingRow(icon: icon, title: title, detail: detail)
          Spacer(minLength: MemoraSpacing.xs)
          Text("準備中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
    }
    .accessibilityValue("準備中")
    .accessibilityHint("まだ使えません")
  }

  private func plainSettingRow(title: String, detail: String) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(title)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Text(detail)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }.memoraFormRow()
  }

  private func comingSoonPlainToggle(title: String, detail: String) -> some View {
    Toggle(isOn: .constant(false)) {
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          plainSettingRow(title: title, detail: detail)
          Text("準備中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      } else {
        HStack(spacing: MemoraSpacing.sm) {
          plainSettingRow(title: title, detail: detail)
          Spacer(minLength: MemoraSpacing.xs)
          Text("準備中")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
    }
    .accessibilityValue("準備中")
    .accessibilityHint("まだ使えません")
  }
}

private struct JournalRecapTimeSheet: View {
  @Environment(\.dismiss) private var dismiss
  @Binding var minutes: Int
  @State private var draft: Date

  init(minutes: Binding<Int>) {
    _minutes = minutes
    _draft = State(initialValue: JournalPreferences.timeDate(minutes: minutes.wrappedValue))
  }

  var body: some View {
    NavigationStack {
      VStack(spacing: MemoraSpacing.lg) {
        DatePicker(
          "ふりかえりを出す時刻",
          selection: $draft,
          displayedComponents: .hourAndMinute
        )
        .datePickerStyle(.wheel)
        .labelsHidden()
        .environment(\.locale, Locale(identifier: "ja_JP"))
        Spacer(minLength: 0)
      }
      .padding(.horizontal, MemoraSpacing.xl)
      .padding(.top, MemoraSpacing.lg)
      .background(MemoraPalette.background)
      .navigationTitle("ふりかえりを出す時刻")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") {
            minutes = JournalPreferences.minutes(from: draft)
            dismiss()
          }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.height(320)], showsDragIndicator: true))
  }
}
