import Foundation
import SQLite3

/// Deterministic pre-release corpus built from production value types.
/// Nothing is written to the app container; the corpus lives only in memory
/// and is never committed as bulk data.
@main
struct PreReleaseDatasetChecks {
  static let calendar: Calendar = {
    var value = Calendar(identifier: .gregorian)
    value.timeZone = TimeZone(secondsFromGMT: 0)!
    return value
  }()
  static let fixedNow = Date(timeIntervalSince1970: 1_798_588_800) // 2026-12-29 UTC
  static let projectCount = 30
  static let peopleCount = 100
  static let meetingCount = 500
  static let webCount = 100
  static let pdfCount = 50
  static let conversationCount = 200
  static let taskCount = 300

  static let projectNames = [
    "新規事業企画「そら」", "商品企画：会議アシスタント", "営業定例：法人東日本", "開発進捗：iOS 2.0",
    "経営会議 2027", "ベンダー商談：クラウド基盤", "顧客ヒアリング：A社", "顧客ヒアリング：B社",
    "採用面談：プロダクトデザイナー", "予算策定：2027年度", "プロジェクト振り返り：春リリース",
    "マーケティング施策：導入支援", "カスタマーサクセス定例", "セキュリティ診断：モバイル",
    "デザインレビュー：要約画面", "品質保証：リリース判定", "海外展開：英語UI",
    "アクセシビリティ改善", "データ移行：旧バックアップ", "パートナー契約：販売代理店",
    "広報計画：リリース告知", "サポート体制：FAQ整備", "価格検証：法人プラン",
    "オンボーディング改善", "音声認識モデル評価", "議事録テンプレート整備",
    "ナレッジ検索：社内資料", "インシデント対応訓練", "四半期OKRレビュー",
    "長いプロジェクト名：複数の部署と外部パートナーが参加する次世代会議基盤の共同検証プロジェクト"
  ]
  static let meetingTopics = [
    "新規事業企画会議", "商品企画会議", "営業定例会", "開発進捗会議", "経営会議",
    "ベンダー商談", "顧客ヒアリング", "採用面談", "予算策定", "プロジェクト振り返り",
    "リリース判定会議", "定例会議"
  ]
  static let decisionTemplates = [
    "予算は150万円を上限に承認する", "来週金曜日までに試作を共有する",
    "A社向け提案は来月に延期する", "iOS 2.0のリリース判定は12月20日に行う",
    "個人情報を含む記録はクラウドAIへ送らない", "見積もり比較のためB社にもヒアリングする",
    "次回定例で進捗と課題を確認する", "デザイン案は第2案を採用する",
    "英語UIの翻訳レビューを先に完了する", "旧バックアップの移行リハーサルを実施する"
  ]
  static let questionTemplates = [
    "公開日の最終判断は未定", "担当者の工数は未確認", "予算の上限は次回までに確認",
    "法務確認の完了時期は未定", "B社の回答待ち", "アクセシビリティ検証の範囲は未定",
    "海外展開の開始時期は未定"
  ]
  static let taskTemplates = [
    "見積もりを比較して担当者へ共有する", "リリース判定の議事録を更新する",
    "A社向け提案資料をレビューする", "アクセシビリティ検証の日程を調整する",
    "クラウド基盤の構成図を最新化する", "予算案の根拠を整理する",
    "問い合わせ対応のFAQを追加する", "プロジェクト振り返りのアクションを登録する"
  ]
  static let conversationQuestions = [
    "先月のA社との会議で決まったことを教えて",
    "前回から変更された仕様は何？",
    "田中さんが担当している未完了タスクは？",
    "このプロジェクトでまだ決まっていないことは？",
    "過去3回の定例会議を比較して",
    "以前の資料と今回の議事録で矛盾している点は？",
    "この会議の内容を踏まえて次回のアジェンダを作って",
    "予算の上限と承認状況を確認して",
    "未完了のアクションアイテムを一覧にして",
    "顧客ヒアリングで出た懸念点は？"
  ]

  struct ConversationFixture {
    var id: UUID
    var question: String
    var answer: String
    var scopeWorkspaceID: UUID?
    var scopeLabel: String
    var citedRecordIDs: [UUID]
    var createdAt: Date
  }

  struct Stats {
    var medianMS: Double
    var p95MS: Double
    var maxMS: Double
  }

  static func uuid(_ prefix: UInt64, _ value: UInt64) -> UUID {
    let raw = String(format: "%08llX-0000-4000-8000-%012llX", prefix, value)
    guard let id = UUID(uuidString: raw) else { preconditionFailure("invalid fixture UUID") }
    return id
  }

  static func string(_ value: Any) -> String {
    String(describing: value)
  }

  static func main() throws {
    let deletedDocumentID = uuid(0xFF000000, 1)

    // MARK: Projects (30, including three nested folders)
    var spaces: [MemoraSpace] = []
    for index in 0..<projectCount {
      let parent: UUID? = index >= 27 ? spaces[index - 27].id : nil
      spaces.append(MemoraSpace(id: uuid(0x10000000, UInt64(index + 1)), name: projectNames[index],
        symbol: "folder", parentFolderID: parent, sortOrder: index,
        isFavorite: index < 3, includesSubfoldersInAI: index % 2 == 0))
    }

    // MARK: People (100, including same-name people in different projects)
    var people: [Person] = []
    let surnames = ["佐藤", "鈴木", "高橋", "田中", "伊藤", "渡辺", "山本", "中村", "小林", "加藤",
                    "吉田", "山田", "佐々木", "山口", "松本", "井上", "木村", "林", "斎藤", "清水"]
    let givenNames = ["健太", "美咲", "翔太", "陽菜", "直樹", "由美", "拓也", "彩", "大輔", "真由美",
                      "亮", "愛", "誠", "千尋", "修", "裕子", "学", "恵", "健", "奈々"]
    for index in 0..<peopleCount {
      let surname = surnames[index % surnames.count]
      let given = givenNames[(index * 7 + index / surnames.count) % givenNames.count]
      var person = Person(id: uuid(0x11000000, UInt64(index + 1)), name: "\(surname) \(given)",
        note: index % 3 == 0 ? "担当プロジェクト：\(projectNames[index % projectCount])" : nil,
        contactIdentifier: nil)
      person.privacy = index % 17 == 0 ? RecordPrivacy(classification: .sensitive) : RecordPrivacy(classification: .personal)
      people.append(person)
    }
    people[0].name = "佐藤 健太"
    people[0].note = "A社 営業部の窓口（同名の別人と区別する fixture）"
    people[1].name = "佐藤 健太"
    people[1].note = "B社 開発部のエンジニア（同名の別人と区別する fixture）"

    // MARK: Meetings (500 with realistic business data and edge cases)
    var titles: [String] = []
    for index in 0..<meetingCount {
      let topic = meetingTopics[index % meetingTopics.count]
      let project = spaces[index % projectCount].name
      titles.append("第\(index / meetingTopics.count + 1)回 \(topic)（\(project)）")
    }
    titles[490] = titles[50] // deliberate duplicate title with another project context
    titles[485] = ""
    titles[486] = "新規事業企画\n第2四半期レビュー"
    titles[487] = "🚀 リリース判定会議 ✅"
    titles[488] = "Q3 Roadmap Review / 開発進捗 https://example.invalid/roadmap"
    titles[489] = String(repeating: "長い会議タイトルの確認用テキスト", count: 8)

    let edgeDurations: [TimeInterval] = [1800, 3600, 7200, 10800]
    var meetings: [Meeting] = []
    var transcriptCounts: [Int] = []
    for index in 0..<meetingCount {
      let duration: TimeInterval
      if index < edgeDurations.count {
        duration = edgeDurations[index]
      } else {
        duration = [45, 90, 300, 1800, 3600, 7200, 10800][index % 7]
      }
      var createdAt: Date
      if index == 0 {
        createdAt = fixedNow.addingTimeInterval(-7_200)
      } else if index == 1 {
        createdAt = fixedNow.addingTimeInterval(-26 * 3_600)
      } else if index == 4 {
        createdAt = calendar.date(bySettingHour: 23, minute: 50, second: 0,
          of: fixedNow.addingTimeInterval(-10 * 86_400)) ?? fixedNow
      } else {
        createdAt = fixedNow.addingTimeInterval(-Double(index) * 86_400 - Double(index % 24) * 300)
      }
      let status: MeetingStatus = if index < 4 { .ready } else {
        switch index % 23 {
        case 1: .failed("文字起こしを完了できませんでした（サンプル）")
        case 2: .partialFailure("要約を完了できませんでした。文字起こしは残っています。")
        case 4: .waitingForTranscription
        case 8: .waitingForSummary
        case 12: .importing(0.4)
        case 16: .transcribing(0.35)
        case 20: .organizing("要約を作成しています")
        default: .ready
        }
      }
      let participantCount: Int
      if index == 0 { participantCount = 1 }
      else if index == 1 { participantCount = 2 }
      else if index == 2 { participantCount = 5 }
      else if index == 3 { participantCount = 12 }
      else { participantCount = 2 + index % 4 }
      let participantStart = (index * 5) % (peopleCount - participantCount + 1)
      let participants = Array(people[participantStart..<(participantStart + participantCount)])
      let participantIDs = participants.map(\.id)

      var transcript: [TranscriptSegment] = []
      let count: Int
      if index < 4 { count = [120, 240, 480, 720][index] }
      else if index == 492 || index % 29 == 0 || index == 497 { count = 0 }
      else { count = [6, 8, 10, 14, 18][index % 5] }
      transcriptCounts.append(count)
      if count > 0 {
        for segmentIndex in 0..<count {
          let speaker = participants[segmentIndex % participants.count].name
          let amount = [120, 150, 180, 240, 300][(index + segmentIndex) % 5]
          var text = "\(speaker)：予算は\(amount)万円を上限に検討し、\(decisionTemplates[(index + segmentIndex) % decisionTemplates.count])。"
          if segmentIndex % 17 == 0 {
            text += " 詳細は https://example.invalid/minutes/\(index + 1)/\(segmentIndex) を参照。"
          }
          if segmentIndex % 23 == 0 { text += " 🚀 次回の定例で確認します。" }
          if segmentIndex % 19 == 0 { text += " Q3 roadmap review の進捗も共有します。" }
          let timestamp = Double(segmentIndex) * (duration / Double(max(1, count)))
          transcript.append(TranscriptSegment(
            id: uuid(0x13000000, UInt64(index * 1_000 + segmentIndex + 1)),
            speaker: speaker,
            speakerIsCertain: segmentIndex % 10 != 9,
            timestamp: timestamp,
            text: text))
        }
        if index == 2 {
          transcript[0].speaker = "話者3"
          transcript[0].speakerIsCertain = false
        }
      }

      let noSummary = index == 491 || index % 37 == 0
      let summary: String = noSummary ? "" : """
      ## 会議の概要
      \(meetingTopics[index % meetingTopics.count])で、\(decisionTemplates[index % decisionTemplates.count])ことを確認しました。

      ## 決定事項
      - \(decisionTemplates[index % decisionTemplates.count])
      - \(decisionTemplates[(index + 3) % decisionTemplates.count])

      ## 未決事項
      - \(questionTemplates[index % questionTemplates.count])
      """
      let decisions = noSummary ? [] : [decisionTemplates[index % decisionTemplates.count],
        decisionTemplates[(index + 3) % decisionTemplates.count]]
      let openQuestions = noSummary ? [] : [questionTemplates[index % questionTemplates.count]]
      var keyPoints = ["\(spaces[index % projectCount].name)の進捗", "次回の確認事項あり"]
      if index % 31 == 0 { keyPoints.append("海外展開：英語UI 🚀") }
      let notes: String = index % 5 == 0 ? "" : "確認メモ：\(decisionTemplates[index % decisionTemplates.count])。\n担当：\(participants[0].name)"
      let source: MeetingSource = index % 3 == 0 ? .importFile : .recording
      var meeting = Meeting(
        id: uuid(0x12000000, UInt64(index + 1)),
        title: titles[index],
        createdAt: createdAt,
        duration: duration,
        source: source,
        status: status,
        summary: summary,
        keyPoints: keyPoints,
        decisions: decisions,
        openQuestions: openQuestions,
        transcript: transcript,
        spaceID: index % 37 == 0 ? nil : spaces[index % projectCount].id,
        notes: notes,
        privacy: index % 29 == 0 ? RecordPrivacy(classification: .sensitive) : RecordPrivacy(classification: index % 13 == 0 ? .personal : .general),
        participantIDs: participantIDs)
      if index % 41 == 0, index % 37 != 0 {
        let extra = spaces[(index + 7) % projectCount].id
        if extra != meeting.spaceID { meeting.additionalSpaceIDs = [extra] }
      }
      if index == 493 {
        meeting.rawAudioReference = "missing/recording-\(index).m4a"
      } else if index % 131 == 0 {
        meeting.rawAudioReference = "missing/recording-\(index).m4a"
      }
      if index == 495 {
        meeting.spaceID = spaces[29].id
      }
      if index == 9 || index == 11 || index == 498 {
        meeting.calendarSeriesID = "weekly-series-fixture"
      }
      meetings.append(meeting)
    }

    // MARK: Web (100) and PDF (50) sources
    var sources: [ProjectSource] = []
    for index in 0..<webCount {
      var source = ProjectSource(id: uuid(0x14000000, UInt64(index + 1)), kind: .web,
        title: index == 7 ? "長い記事タイトル：\(String(repeating: "市場調査", count: 20))" : "市場調査レポート \(index + 1)：\(projectNames[index % projectCount])")
      source.originalURL = URL(string: "https://example.invalid/articles/\(index + 1)?utm_source=fixture")
      source.projectID = index % 37 == 0 ? nil : spaces[(index * 3) % projectCount].id
      if index % 20 == 0, let owner = source.projectID {
        let extra = spaces[(index * 3 + 5) % projectCount].id
        if extra != owner { source.additionalProjectIDs = [extra] }
      }
      source.processingStatus = [.ready, .ready, .ready, .ready, .pending, .processing, .failed, .unavailable][index % 8]
      source.textCoverage = index % 9 == 0 ? .partial : .complete
      source.extractedTextReference = source.processingStatus == .ready ? "fixture-web-\(index + 1).txt" : nil
      source.contentFingerprint = "fixture-web-\(index + 1)"
      source.summary = source.processingStatus == .ready ? "記事は\(projectNames[index % projectCount])の市場動向と課題を整理している。" : nil
      source.errorInformation = source.processingStatus == .failed ? "本文を取得できませんでした（fixture）" : nil
      source.createdAt = fixedNow.addingTimeInterval(-Double(index) * 86_400)
      source.updatedAt = source.createdAt
      source.privacy = index % 17 == 0 ? RecordPrivacy(classification: .personal) : RecordPrivacy(classification: .general)
      sources.append(source)
    }
    for index in 0..<pdfCount {
      var source = ProjectSource(id: uuid(0x15000000, UInt64(index + 1)), kind: .pdf,
        title: "PDF資料：\(meetingTopics[index % meetingTopics.count]) 第\(index + 1)版")
      source.projectID = index % 13 == 0 ? nil : spaces[(index * 5) % projectCount].id
      source.localFileReference = "fixture-pdf-\(index + 1).pdf"
      source.extractedTextReference = index % 11 == 0 ? nil : "fixture-pdf-\(index + 1).txt"
      source.processingStatus = index % 11 == 0 ? .failed : .ready
      source.textCoverage = index % 7 == 0 ? .partial : .complete
      source.pageCount = [1, 3, 12, 45, 120, 300][index % 6]
      if index % 7 == 0 {
        source.unreadablePages = [2, 3]
        source.omittedPages = [4]
        source.resumePage = 5
      }
      source.createdAt = fixedNow.addingTimeInterval(-Double(index + 100) * 86_400)
      source.updatedAt = source.createdAt
      source.privacy = index % 9 == 0 ? RecordPrivacy(classification: .sensitive) : RecordPrivacy(classification: .general)
      sources.append(source)
    }

    // MARK: Conversations (200, including one deliberate dangling citation)
    let danglingID = deletedDocumentID
    var conversations: [ConversationFixture] = []
    for index in 0..<conversationCount {
      let citedMeeting = meetings[(index * 7) % meetingCount]
      let question = conversationQuestions[index % conversationQuestions.count]
      let answer = "「\(citedMeeting.displayTitle)」では、\(citedMeeting.decisions.first ?? "決定事項は未登録")。根拠は該当する議事録を確認してください。[fixture]"
      var cited = [citedMeeting.id]
      if index % 19 == 0, let additional = meetings[(index * 11 + 3) % meetingCount].id as UUID? {
        cited.append(additional)
      }
      if index == 199 { cited.append(danglingID) }
      let scope = citedMeeting.spaceID
      conversations.append(ConversationFixture(id: uuid(0x16000000, UInt64(index + 1)),
        question: question, answer: answer, scopeWorkspaceID: scope,
        scopeLabel: scope.flatMap { id in spaces.first { $0.id == id }?.name } ?? "すべての会議",
        citedRecordIDs: cited,
        createdAt: fixedNow.addingTimeInterval(-Double(index) * 3_600)))
    }

    // MARK: Tasks (300, linked to meetings, people and edge references)
    var tasks: [MemoraTask] = []
    for index in 0..<taskCount {
      let meeting = (index % 37 == 0 || index == taskCount - 1) ? nil : meetings[(index * 11) % meetingCount]
      let person: Person? = index == 0 ? people[0] : (index == 1 ? people[1] :
        (index % 5 == 0 ? nil : people[(index * 7) % peopleCount]))
      let inverse: [TaskProgress] = [.notStarted, .inProgress, .waiting]
      var relationships = TaskRelationships()
      relationships.assigneePersonID = person?.id
      if index == taskCount - 1 { relationships.documentIDs = [deletedDocumentID] }
      var title = index % 4 == 0 ? "タスク：\(taskTemplates[index % taskTemplates.count])" :
        "アクション：\(decisionTemplates[index % decisionTemplates.count])"
      if index == 0 { title = "A社専用：\(title)" }
      if index == 1 { title = "B社専用：\(title)" }
      let completed = index % 3 == 0
      let task = MemoraTask(
        id: uuid(0x17000000, UInt64(index + 1)),
        title: title,
        meetingID: meeting?.id,
        assignee: person?.name ?? (index % 5 == 0 ? nil : "自分"),
        dueDate: completed ? fixedNow.addingTimeInterval(-Double(index) * 3_600) : fixedNow.addingTimeInterval(Double(index % 30) * 86_400),
        isCompleted: completed,
        detail: "根拠：\(meeting?.displayTitle ?? "未所属タスク")（fixture）",
        workDate: fixedNow.addingTimeInterval(-Double(index) * 7_200),
        progress: completed ? .notStarted : inverse[index % 3],
        completedAt: completed ? fixedNow.addingTimeInterval(-Double(index) * 1_800) : nil,
        remindsAtDue: index % 7 == 0,
        relationships: relationships,
        privacy: index % 11 == 0 ? RecordPrivacy(classification: .personal) : nil)
      tasks.append(task)
    }

    // MARK: Structural invariants
    precondition(spaces.count == projectCount && Set(spaces.map(\.id)).count == projectCount)
    precondition(people.count == peopleCount && Set(people.map(\.id)).count == peopleCount)
    precondition(meetings.count == meetingCount && Set(meetings.map(\.id)).count == meetingCount)
    precondition(sources.filter { $0.kind == .web }.count == webCount)
    precondition(sources.filter { $0.kind == .pdf }.count == pdfCount)
    precondition(conversations.count == conversationCount && Set(conversations.map(\.id)).count == conversationCount)
    precondition(tasks.count == taskCount && Set(tasks.map(\.id)).count == taskCount)
    precondition(people[0].id != people[1].id && people[0].name == people[1].name)
    precondition(Set(spaces.map(\.name)).count == projectCount)
    let validSpaceIDs = Set(spaces.map(\.id))
    let validPersonIDs = Set(people.map(\.id))
    let validMeetingIDs = Set(meetings.map(\.id))
    precondition(spaces.allSatisfy { $0.parentFolderID == nil || validSpaceIDs.contains($0.parentFolderID!) })
    precondition(spaces.filter { $0.parentFolderID != nil }.count == 3)
    precondition(meetings.allSatisfy { ($0.spaceID.map(validSpaceIDs.contains) ?? true) &&
      ($0.additionalSpaceIDs ?? []).allSatisfy(validSpaceIDs.contains) })
    precondition(meetings.allSatisfy { ($0.participantIDs ?? []).allSatisfy(validPersonIDs.contains) })
    precondition(meetings.allSatisfy { Set($0.participantIDs ?? []).count == ($0.participantIDs ?? []).count })
    precondition(tasks.allSatisfy { ($0.meetingID.map(validMeetingIDs.contains) ?? true) &&
      ($0.relationships.assigneePersonID.map(validPersonIDs.contains) ?? true) })
    precondition(sources.allSatisfy { ($0.projectID.map(validSpaceIDs.contains) ?? true) &&
      ($0.additionalProjectIDs ?? []).allSatisfy(validSpaceIDs.contains) })
    precondition(conversations.allSatisfy { conversation in
      conversation.citedRecordIDs.allSatisfy { id in validMeetingIDs.contains(id) || id == danglingID }
    })
    precondition(tasks.last?.relationships.documentIDs == [deletedDocumentID])
    precondition(tasks.last?.meetingID == nil)
    precondition(meetings[9].calendarSeriesID == "weekly-series-fixture" && meetings[11].calendarSeriesID == "weekly-series-fixture")
    precondition(meetings.contains { $0.rawAudioReference != nil && $0.audioURL == nil })
    precondition(meetings.contains { $0.title.isEmpty && $0.displayTitle == "無題のノート" })
    precondition(titles[490] == titles[50])
    precondition(meetings.contains { $0.title.contains("\n") })
    precondition(meetings.contains { $0.title.contains("🚀") || $0.summary.contains("🚀") })
    precondition(meetings.contains { $0.title.contains("Roadmap") && $0.title.contains("https://") })
    precondition(meetings.contains { $0.title.count > 100 })
    precondition(spaces.contains { $0.name.count > 40 })
    precondition(meetings.contains { $0.summary.isEmpty })
    precondition(meetings.contains { $0.transcript.isEmpty })
    precondition(meetings.contains { $0.status == MeetingStatus.failed("文字起こしを完了できませんでした（サンプル）") })
    precondition(meetings.contains { if case .partialFailure = $0.status { true } else { false } })
    precondition(meetings.contains { if case .importing = $0.status { true } else { false } })
    precondition(meetings.contains { $0.duration < 60 && $0.duration > 0 })
    precondition(meetings.contains { meeting in
      guard let start = calendar.dateInterval(of: .day, for: meeting.createdAt) else { return false }
      return meeting.createdAt.addingTimeInterval(meeting.duration) > start.end
    })
    precondition(meetings[3].transcript.count == 720 && Set(meetings[3].transcript.map(\.speaker)).count >= 10)
    precondition(Set(meetings[2].transcript.map(\.speaker)).count >= 5)
    precondition(Set(meetings[0].transcript.map(\.speaker)).count == 1)
    precondition(transcriptCounts[0...3].sorted() == [120, 240, 480, 720])

    // MARK: Codable round-trip of the production models
    let encoder = JSONEncoder()
    let decoder = JSONDecoder()
    let encodeStart = ContinuousClock.now
    let meetingData = try encoder.encode(meetings)
    let spacesData = try encoder.encode(spaces)
    let peopleData = try encoder.encode(people)
    let tasksData = try encoder.encode(tasks)
    let sourceData = try encoder.encode(sources)
    let encodeMS = elapsedMS(since: encodeStart)
    let decodeStart = ContinuousClock.now
    let decodedMeetings = try decoder.decode([Meeting].self, from: meetingData)
    let decodedSpaces = try decoder.decode([MemoraSpace].self, from: spacesData)
    let decodedPeople = try decoder.decode([Person].self, from: peopleData)
    let decodedTasks = try decoder.decode([MemoraTask].self, from: tasksData)
    let decodedSources = try decoder.decode([ProjectSource].self, from: sourceData)
    let decodeMS = elapsedMS(since: decodeStart)
    precondition(decodedMeetings.count == meetingCount && decodedSpaces.count == projectCount &&
      decodedPeople.count == peopleCount && decodedTasks.count == taskCount && decodedSources.count == 150)
    precondition(decodedMeetings[3].transcript.count == 720)
    precondition(decodedMeetings[485].title.isEmpty && decodedMeetings[485].displayTitle == "無題のノート")
    precondition(decodedMeetings[493].rawAudioReference == "missing/recording-493.m4a")
    precondition(decodedMeetings[0].additionalSpaceIDs == nil)
    precondition(decodedTasks.last?.relationships.documentIDs == [deletedDocumentID])

    // Existing records stored without a content update date still decode and
    // fall back to createdAt; a set date survives the round trip.
    let legacyMeeting = Meeting(
      id: UUID(), title: "旧形式の記録", createdAt: Date(timeIntervalSince1970: 100),
      duration: 60, source: .recording, status: .ready, summary: "要約",
      keyPoints: [], decisions: [], openQuestions: [], transcript: [], spaceID: nil)
    let legacyMeetingData = try JSONEncoder().encode(legacyMeeting)
    let legacyMeetingJSON = try JSONSerialization.jsonObject(with: legacyMeetingData) as? [String: Any]
    precondition(legacyMeetingJSON?["updatedAt"] == nil)
    let decodedLegacyMeeting = try JSONDecoder().decode(Meeting.self, from: legacyMeetingData)
    precondition(decodedLegacyMeeting.updatedAt == nil)
    precondition(decodedLegacyMeeting.contentUpdatedAt == decodedLegacyMeeting.createdAt)
    var datedMeeting = legacyMeeting
    datedMeeting.updatedAt = Date(timeIntervalSince1970: 250)
    let datedMeetingData = try JSONEncoder().encode(datedMeeting)
    let decodedDatedMeeting = try JSONDecoder().decode(Meeting.self, from: datedMeetingData)
    precondition(decodedDatedMeeting.contentUpdatedAt == Date(timeIntervalSince1970: 250))

    // MARK: Home grouping, ranking and search use the generated corpus
    let full = HomeMinutes.groups(meetings, now: fixedNow, calendar: calendar, pastLimit: nil)
    let fullCount = (full.recent + full.past).reduce(0) { $0 + $1.meetings.count }
    precondition(fullCount == meetingCount && !full.hasMorePast)
    let paged = HomeMinutes.groups(meetings, now: fixedNow, calendar: calendar)
    let pagedCount = (paged.recent + paged.past).reduce(0) { $0 + $1.meetings.count }
    precondition(pagedCount == full.recent.reduce(0) { $0 + $1.meetings.count } + min(HomeMinutes.pageSize, full.past.reduce(0) { $0 + $1.meetings.count }))
    precondition(paged.past.flatMap(\.meetings).map(\.id) == Array(full.past.flatMap(\.meetings).map(\.id).prefix(HomeMinutes.pageSize)))
    let ranked = MeetingRanking.rank(meetings: meetings, words: ["予算", "承認"], tasks: tasks)
    precondition(!ranked.isEmpty && ranked.count <= 8)
    precondition(ranked.contains { $0.title.contains("予算策定") || $0.decisions.contains { $0.contains("予算") } || $0.summary.contains("予算") })
    let matches = meetings.filter { CollectionSearch.matches("予算 承認", fields: [$0.title, $0.summary, $0.notes] + $0.decisions) }
    precondition(!matches.isEmpty && matches.count == meetings.filter { meeting in
      CollectionSearch.matches("予算 承認", fields: [meeting.title, meeting.summary, meeting.notes] + meeting.decisions)
    }.count)

    // The two same-name people stay distinguishable by their ids.
    let sameNamePersonTasks0 = tasks.filter { $0.relationships.assigneePersonID == people[0].id }
    let sameNamePersonTasks1 = tasks.filter { $0.relationships.assigneePersonID == people[1].id }
    precondition(!sameNamePersonTasks0.isEmpty && !sameNamePersonTasks1.isEmpty)
    precondition(Set(sameNamePersonTasks0.map(\.id)).isDisjoint(with: Set(sameNamePersonTasks1.map(\.id))))
    precondition(people[0].note != people[1].note)
    let standalonePending = tasks.filter { !$0.isCompleted && $0.meetingID == nil }
    precondition(!standalonePending.isEmpty)
    let grounded = GroundedTaskContext.render(standalonePending, matching: ["タスク", "アクション"], budget: 500)
    precondition(!grounded.isEmpty && grounded.count <= 500)

    // MARK: Retrieval and context isolation (Phase 6 host boundary)
    var memoryItems: [MemoryRetrievalItem] = []
    var memoryID: UInt64 = 1
    for meeting in meetings {
      let text = ([meeting.title, meeting.summary, meeting.notes] + meeting.decisions + meeting.openQuestions
        + meeting.transcript.prefix(6).map(\.text)).joined(separator: "\n")
      memoryItems.append(MemoryRetrievalItem(id: uuid(0x18000000, memoryID), kind: .episode,
        text: String(text.prefix(4_000)), updatedAt: meeting.createdAt,
        workspaceID: meeting.spaceID?.uuidString, personID: nil, sourceID: meeting.id))
      memoryID += 1
    }
    for source in sources {
      let text = [source.title, source.summary ?? "", source.errorInformation ?? ""].joined(separator: "\n")
      memoryItems.append(MemoryRetrievalItem(id: uuid(0x18000000, memoryID), kind: .semantic,
        text: text, updatedAt: source.updatedAt,
        workspaceID: source.projectID?.uuidString, personID: nil, sourceID: source.id))
      memoryID += 1
    }
    for conversation in conversations {
      memoryItems.append(MemoryRetrievalItem(id: uuid(0x18000000, memoryID), kind: .episode,
        text: String((conversation.question + "\n" + conversation.answer).prefix(4_000)),
        updatedAt: conversation.createdAt,
        workspaceID: conversation.scopeWorkspaceID?.uuidString, personID: nil, sourceID: conversation.id))
      memoryID += 1
    }
    memoryItems.append(MemoryRetrievalItem(id: uuid(0x18000000, memoryID), kind: .semantic,
      text: "佐藤 健太 A社 営業部 予算 承認 窓口", updatedAt: fixedNow,
      workspaceID: spaces[0].id.uuidString, personID: people[0].id, sourceID: people[0].id))
    memoryID += 1
    memoryItems.append(MemoryRetrievalItem(id: uuid(0x18000000, memoryID), kind: .semantic,
      text: "佐藤 健太 B社 開発部 予算 承認 窓口", updatedAt: fixedNow,
      workspaceID: spaces[0].id.uuidString, personID: people[1].id, sourceID: people[1].id))
    memoryID += 1
    precondition(memoryItems.count == meetingCount + 150 + conversationCount + 2)

    let targetWorkspace = spaces[0].id.uuidString
    let workspaceHits = try MemoryRetrievalOrchestrator.retrieve("予算 承認", candidates: memoryItems,
      workspaceID: targetWorkspace, personID: nil, limit: 5)
    precondition(!workspaceHits.isEmpty && workspaceHits.allSatisfy { $0.item.workspaceID == targetWorkspace })
    let otherWorkspaceHits = try MemoryRetrievalOrchestrator.retrieve("予算 承認", candidates: memoryItems,
      workspaceID: spaces[1].id.uuidString, personID: nil, limit: 5)
    precondition(otherWorkspaceHits.allSatisfy { $0.item.workspaceID == spaces[1].id.uuidString })
    let workspaceHitIDs = Set(workspaceHits.map(\.item.id))
    precondition(otherWorkspaceHits.allSatisfy { !workspaceHitIDs.contains($0.item.id) })
    let person0Hits = try MemoryRetrievalOrchestrator.retrieve("佐藤 健太 予算", candidates: memoryItems,
      workspaceID: targetWorkspace, personID: people[0].id, limit: 5)
    let person1Hits = try MemoryRetrievalOrchestrator.retrieve("佐藤 健太 予算", candidates: memoryItems,
      workspaceID: targetWorkspace, personID: people[1].id, limit: 5)
    precondition(person0Hits.count == 1 && person0Hits[0].item.text.contains("A社"))
    precondition(person1Hits.count == 1 && person1Hits[0].item.text.contains("B社"))
    precondition(person0Hits[0].item.personID != person1Hits[0].item.personID)

    // A recently edited record replaces the old text; no stale cache result remains.
    let targetID = meetings[30].id
    var updatedItems = memoryItems
    let updatedIndex = updatedItems.firstIndex { $0.sourceID == targetID }!
    let oldText = updatedItems[updatedIndex].text
    precondition(oldText.contains("予算") || oldText.contains("会議"))
    updatedItems[updatedIndex].text = "最新の編集：来期予算は220万円で確定し、公開日は1月15日に決定しました。"
    updatedItems[updatedIndex].updatedAt = fixedNow.addingTimeInterval(60)
    let updatedHits = try MemoryRetrievalOrchestrator.retrieve("来期予算 220万円 公開日", candidates: updatedItems,
      workspaceID: targetWorkspace, personID: nil, limit: 5)
    precondition(updatedHits.contains { $0.item.sourceID == targetID && $0.item.text.contains("220万円") })
    let staleHits = try MemoryRetrievalOrchestrator.retrieve("来期予算 220万円 公開日", candidates: memoryItems,
      workspaceID: targetWorkspace, personID: nil, limit: 5)
    precondition(!staleHits.contains { $0.item.sourceID == targetID })

    // MARK: Host timings with medians and p95
    let homeStats = benchmark(samples: 11) {
      let groups = HomeMinutes.groups(meetings, now: fixedNow, calendar: calendar, pastLimit: nil)
      return (groups.recent + groups.past).reduce(0) { $0 + $1.meetings.count }
    }
    let rankStats = benchmark(samples: 11) {
      MeetingRanking.rank(meetings: meetings, words: ["予算", "承認"], tasks: tasks).count
    }
    let searchStats = benchmark(samples: 11) {
      meetings.reduce(0) { count, meeting in
        count + (CollectionSearch.matches("予算 承認", fields: [meeting.title, meeting.summary, meeting.notes] + meeting.decisions) ? 1 : 0)
      }
    }
    let retrievalStats = benchmark(samples: 11) {
      let hits = try? MemoryRetrievalOrchestrator.retrieve("予算 承認", candidates: memoryItems,
        workspaceID: targetWorkspace, personID: nil, limit: 5)
      return hits?.count ?? 0
    }

    var scale: [[String: Any]] = []
    for count in [1_000, 5_000, 10_000, 50_000] {
      let scaled = (0..<count).map { index -> Meeting in
        let base = meetings[index % meetingCount]
        return Meeting(id: uuid(0x19000000, UInt64(index + 1)), title: base.title,
          createdAt: fixedNow.addingTimeInterval(-Double(index) * 60),
          duration: 300, source: .importFile, status: .ready,
          summary: index % 7 == 0 ? "予算承認の検討" : "定例の共有", keyPoints: [], decisions: [],
          openQuestions: [], transcript: [], spaceID: spaces[index % projectCount].id)
      }
      let fullCount = HomeMinutes.groups(scaled, now: fixedNow, calendar: calendar, pastLimit: nil)
        .recent.count + HomeMinutes.groups(scaled, now: fixedNow, calendar: calendar, pastLimit: nil).past.count
      precondition(fullCount > 0)
      let stats = benchmark(samples: count >= 50_000 ? 5 : 7) {
        let groups = HomeMinutes.groups(scaled, now: fixedNow, calendar: calendar, pastLimit: nil)
        return groups.recent.count + groups.past.count
      }
      scale.append(["records": count, "homeGroupCount": fullCount,
                    "homeMedianMS": stats.medianMS, "homeP95MS": stats.p95MS, "homeMaxMS": stats.maxMS])
    }

    let memorySummary: [String: Any] = [
      "records": meetingCount, "projects": projectCount, "people": peopleCount,
      "webSources": webCount, "pdfSources": pdfCount, "conversations": conversationCount,
      "tasks": taskCount, "transcriptSegments": meetings.reduce(0) { $0 + $1.transcript.count },
      "memoryItems": memoryItems.count,
      "jsonBytes": meetingData.count + spacesData.count + peopleData.count + tasksData.count + sourceData.count,
      "encodeMS": encodeMS, "decodeMS": decodeMS,
      "homeMedianMS": homeStats.medianMS, "homeP95MS": homeStats.p95MS,
      "rankMedianMS": rankStats.medianMS, "rankP95MS": rankStats.p95MS,
      "searchMedianMS": searchStats.medianMS, "searchP95MS": searchStats.p95MS,
      "retrievalMedianMS": retrievalStats.medianMS, "retrievalP95MS": retrievalStats.p95MS,
      "scale": scale,
      "fixtureNote": "Deterministic in-memory host fixture from production value types; no model calls, no app data, not a device claim"
    ]
    let json = try JSONSerialization.data(withJSONObject: memorySummary, options: [.sortedKeys])
    print(String(decoding: json, as: UTF8.self))
    print("PreReleaseDatasetChecks: passed (500 meetings, 30 folders, 100 people, 100 web, 50 PDF, 200 conversations, 300 tasks; edge cases, Codable round-trip, Home/ranking/search, same-name isolation, retrieval workspace/person scope, recent-edit invalidation, 1k/5k/10k/50k scale)")
  }

  static func elapsedMS(since start: ContinuousClock.Instant) -> Double {
    let parts = start.duration(to: .now).components
    return Double(parts.seconds) * 1_000 + Double(parts.attoseconds) / 1e15
  }

  static func benchmark(samples: Int, _ work: () -> Int) -> Stats {
    var values: [Double] = []
    for _ in 0..<samples {
      let start = ContinuousClock.now
      precondition(work() > 0)
      values.append(elapsedMS(since: start))
    }
    values.sort()
    let p95Index = max(0, min(values.count - 1, Int(ceil(Double(values.count) * 0.95)) - 1))
    return Stats(medianMS: values[values.count / 2], p95MS: values[p95Index], maxMS: values.last ?? 0)
  }
}

// No fixture record has a readable media file; decoding raw references stays safe.
enum MediaFiles {
  static func resolve(_ value: String) -> URL? { nil }
  static func reference(for url: URL) -> String? { nil }
  static func writePhoto(_ data: Data) -> String? { nil }
  static func deletePhoto(_ name: String) {}
}
