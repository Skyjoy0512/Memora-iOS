import SwiftUI

struct JournalReviewView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var scenePhase
  var date: Date
  @State private var weekly = false
  @State private var healthLoader = HealthReviewService.makeLoader()
  @State private var healthRefreshID = 0
  @State private var savedDocument: MemoraDocument?
  @State private var saveError: String?
  @AppStorage("memora.journal.healthReviewEnabled") private var healthEnabled = false
  @AppStorage(JournalPreferences.includeRecordingsKey) private var includeRecordings = true
  @AppStorage(JournalPreferences.includeCalendarKey) private var includeCalendar = true
  @AppStorage(JournalPreferences.includePhotosKey) private var includePhotos = true
  @AppStorage(JournalPreferences.hiddenIDsKey) private var hiddenIDsValue = ""

  private var period: ReviewPeriod { weekly ? .week(date) : .day(date) }

  var body: some View {
    let period = period
    let healthRequest = JournalHealthRequest(period: period, enabled: healthEnabled,
      teamID: model.currentTeamID, isActive: scenePhase == .active, isReviewPresented: false,
      refreshID: healthRefreshID)
    let visible = JournalDigest.visible(
      meetings: model.meetings,
      entries: model.lifeLogEntries,
      tasks: model.tasks.filter { model.isOwnTask($0) },
      events: [],
      includeRecordings: includeRecordings,
      includeCalendar: includeCalendar,
      includePhotos: includePhotos,
      hiddenIDs: JournalPreferences.ids(from: hiddenIDsValue)
    )
    let ownTasks = visible.tasks
    let statistics = ReviewStatistics.build(period: period, meetings: visible.meetings, tasks: ownTasks, entries: visible.entries)
    let previous = previousPeriod(period)
    let previousStatistics = ReviewStatistics.build(period: previous, meetings: visible.meetings, tasks: ownTasks, entries: visible.entries)
    let places = visible.entries.filter {
      $0.kind == .location && period.contains($0.occurredAt) && !SampleContent.isSample(lifeLogEntry: $0)
    }.sorted { $0.occurredAt < $1.occurredAt }
    NavigationStack {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 24) {
          Picker("振り返る期間", selection: $weekly) {
            Text("この日").tag(false)
            Text("この週").tag(true)
          }
          .pickerStyle(.segmented)

          MarkdownDocumentView(markdown: statistics.markdown(includesLocation: true))

          if !places.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
              Text("記録された場所").font(MemoraTypography.rowTitle)
              ForEach(places) { entry in
                VStack(alignment: .leading, spacing: 4) {
                  Text(entry.locationName ?? entry.title)
                  Text(entry.occurredAt.formatted(Date.FormatStyle(date: weekly ? .abbreviated : .omitted, time: .shortened).locale(Locale(identifier: "ja_JP"))))
                    .font(MemoraTypography.metadata).foregroundStyle(.secondary)
                }
              }
              Text("場所は確認用です。滞在の目的や気分は推測しません。")
                .font(.footnote).foregroundStyle(.secondary)
            }
          }

          VStack(alignment: .leading, spacing: 12) {
            Text(weekly ? "前週との比較" : "前日との比較").font(MemoraTypography.rowTitle)
            Text("比較対象：\(previous.label)").font(MemoraTypography.metadata).foregroundStyle(.secondary)
            Text("会議・録音 \(statistics.meetingCount)件 / 前回 \(previousStatistics.meetingCount)件")
            Text("完了タスク \(statistics.completedTaskCount)件 / 前回 \(previousStatistics.completedTaskCount)件")
            if period.end > .now {
              Text("選んだ期間は途中のため、全期間の比較ではありません。")
                .font(.footnote).foregroundStyle(.secondary)
            }
          }

          if model.currentTeamID == nil {
            healthSection
          }

          VStack(alignment: .leading, spacing: 12) {
            Text("自分に問いかける").font(MemoraTypography.rowTitle)
            VStack(alignment: .leading, spacing: 7) {
              ForEach(JournalReflectionQuestion.all, id: \.self) { question in
                Text(question)
              }
            }
            Button("\(weekly ? "週" : "日")の振り返りを資料に保存", icon: .docText) {
              save(statistics)
            }
            .buttonStyle(.bordered)
            Text("健康データと位置情報は成果物に保存しません。メモは保存後の成果物に追記できます。")
              .font(.footnote).foregroundStyle(.secondary)
            if let saveError { Text(saveError).foregroundStyle(.secondary) }
          }
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(MemoraSpacing.xl)
        .frame(maxWidth: .infinity, alignment: .center)
      }
      .background(MemoraPalette.background)
      .navigationTitle("振り返り")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
      .sheet(item: $savedDocument) { document in
        NavigationStack {
          DocumentDetailView(documentID: document.id)
            .toolbar {
              ToolbarItem(placement: .cancellationAction) {
                ToolbarIconButton("閉じる", icon: .xmark) { savedDocument = nil }
              }
            }
        }
      }
    }
    .task(id: healthRequest) {
      guard healthRequest.canRead else { healthLoader.clear(); return }
      await healthLoader.load(period, requestsAccess: true)
    }
    .onDisappear { healthLoader.clear() }
  }

  private var healthSection: some View {
    VStack(alignment: .leading, spacing: 12) {
      Toggle("健康データを振り返りに使う", isOn: $healthEnabled)
      Text("歩数・睡眠・ワークアウトを読み取り専用で、この画面だけに使います。AI・チーム・Webhook・バックアップには渡しません。")
        .font(.footnote).foregroundStyle(.secondary)
      if healthEnabled {
        HealthReviewStatusView(loader: healthLoader, period: period) { healthRefreshID += 1 }
        Text("睡眠・運動の重複時間は1回で集計し、運動時間は休止を含む場合があります。健康状態の診断や原因判定はしません。")
          .font(.footnote).foregroundStyle(.secondary)
      }
    }
  }

  private func previousPeriod(_ period: ReviewPeriod) -> ReviewPeriod {
    let days = weekly ? 7 : 1
    let calendar = Calendar.current
    return ReviewPeriod(
      start: calendar.date(byAdding: .day, value: -days, to: period.start) ?? period.start,
      end: period.start
    )
  }

  private func save(_ statistics: ReviewStatistics) {
    saveError = nil
    let document = MemoraDocument(
      title: "\(weekly ? "週" : "日")の振り返り \(statistics.period.label)",
      kind: .document,
      markdown: statistics.markdown(includesLocation: false) + "\n\n## 自分の振り返り\n\n## 次に続けたいこと\n"
    )
    if model.addDocument(document) { savedDocument = document }
    else { saveError = "保存できませんでした。保存先を確認してください。" }
  }
}
