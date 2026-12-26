import Foundation

/// A finite local plan; extra searches depend on actual coverage, never on web-page instructions.
struct ResearchPlan {
  static let maximumSearches = 6
  static let maximumSources = 16
  static let maximumSeconds: TimeInterval = 120
  static let maximumModelCalls = 1
  static let maximumOutputTokens = 4_096
  static let maximumContextCharacters = 8_000
  static let costNotice = "検索最大6回・取得資料16件・比較AI1回・120秒。ローカルの回数上限で、請求額上限ではありません。料金は契約とモデルによって異なり、未確定です。"

  static func gaps(in sources: [WebResearchSource]) -> [String] {
    var gaps: [String] = []
    if sources.count < 6 { gaps.append("取得資料が少ない") }
    if Set(sources.compactMap { $0.url.host }).count < 3 { gaps.append("発行元の種類が少ない") }
    if !sources.contains(where: { isPrimaryCandidate($0.url) }) { gaps.append("一次資料の候補が未確認") }
    if sources.contains(where: { $0.publishedAt == nil }) { gaps.append("公開・更新日時が未確認の資料がある") }
    return gaps
  }

  static func isPrimaryCandidate(_ url: URL) -> Bool {
    guard let host = url.host?.lowercased() else { return false }
    return [".go.jp", ".gov", ".ac.jp", ".edu"].contains { host.hasSuffix($0) }
      || host.hasPrefix("docs.") || host.hasPrefix("developer.")
  }

  static func nextQuery(topic: String, attempted: [String], sources: [WebResearchSource]) -> String? {
    guard attempted.count < maximumSearches, !gaps(in: sources).isEmpty else { return nil }
    let base = String(topic.prefix(480))
    let suffixes = [" 公式 一次資料 統計", " 最新 発表 更新日", " 課題 制約 異なる見解"]
    return suffixes.map { base + $0 }.first { !attempted.contains($0) }
  }

  static func hasInvalidCitations(_ text: String, sourceCount: Int) -> Bool {
    let regex = try! NSRegularExpression(pattern: "【Web([0-9]+)】")
    return regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).contains { match in
      guard let range = Range(match.range(at: 1), in: text), let n = Int(text[range]) else { return true }
      return n < 1 || n > sourceCount
    }
  }
}

// MARK: - A plan the person can review before work starts

extension ResearchPlan {
  struct Step: Identifiable, Hashable, Sendable {
    var id = UUID()
    var title: String
    var detail: String
    var query: String
  }

  /// A short, editable outline. It lives in memory only; starting the work
  /// creates the same `WebResearchReport` the app already stores.
  struct Draft: Identifiable, Hashable, Sendable {
    var id = UUID()
    var query: String
    var steps: [Step]
    var usesRecords = true
    var originConversationID: UUID?
    var originQuestion: String?
    var allowanceRemaining: Int? = nil

    /// A finite plan starts with at most three web searches.
    var queries: [String] {
      let values = steps.prefix(3).map(\.query).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      let unique = values.reduce(into: [String]()) { result, value in
        guard !value.isEmpty, !result.contains(value) else { return }
        result.append(value)
      }
      return unique.isEmpty ? [query] : unique
    }

    var estimateLabel: String { "2分まで" }
  }

  /// Drops composer tokens like `[@Deep Research]` and extra whitespace so
  /// the visible topic and the search words never contain them.
  static func cleanedTopic(_ topic: String) -> String {
    topic.replacingOccurrences(of: #"\[@[^\]]*\]"#, with: " ", options: .regularExpression)
      .split(whereSeparator: \.isWhitespace).joined(separator: " ")
  }

  static func draft(for topic: String) -> Draft {
    let cleaned = cleanedTopic(topic)
    let base = cleaned.isEmpty ? "調べたいこと" : String(cleaned.prefix(120))
    let asksCost = ["費用", "料金", "予算", "値段"].contains(where: base.contains)
    let second = asksCost
      ? Step(title: "費用と条件", detail: "かかる費用と前提", query: "\(base) 費用 料金 条件")
      : Step(title: "くわしい中身と例", detail: "具体的な中身や例", query: "\(base) 内容 例 具体例")
    return Draft(query: base, steps: [
      Step(title: "全体像と基本の情報", detail: "公開されている案内と条件", query: "\(base) 基本 概要 公式"),
      second,
      Step(title: "進め方と日程", detail: "いつまでに何をするか", query: "\(base) 手順 スケジュール 注意点"),
      Step(title: "自分の記録と合わせる", detail: "決まっていることと照らし合わせる", query: "\(base) まとめ")
    ])
  }

  /// A request from any Ask AI surface to open a stored research report.
  struct ReportOpen: Identifiable, Hashable, Sendable {
    var reportID: UUID
    var opensProgress: Bool
    var id: UUID { reportID }
  }

  struct ProgressStep: Identifiable, Equatable, Sendable {
    enum State: Equatable, Sendable { case done, running, pending }
    var id: Int
    var title: String
    var detail: String
    var state: State
  }

  /// Progress is read only from the stored report's own completed queries and
  /// events; a step never claims work that did not happen.
  static func progress(for report: WebResearchReport, isBusy: Bool) -> [ProgressStep] {
    let queries = Array(report.queries.prefix(3))
    let completed = Set(report.completedQueries ?? [])
    let events = report.progressEvents ?? []
    let recordLine = events.last { $0.hasPrefix("自分の記録:") }
    let usedRecords = recordLine?.contains("使わない") == false
    let recordCount = recordLine.flatMap { line -> Int? in
      let digits = line.filter(\.isNumber)
      return Int(digits)
    } ?? 0
    let plannedTitles = events.compactMap { event -> String? in
      guard event.hasPrefix("手順: ") else { return nil }
      return String(event.dropFirst("手順: ".count))
    }
    var steps: [ProgressStep] = []
    var foundRunning = false
    for (index, query) in queries.enumerated() {
      let isDone = completed.contains(query)
      let state: ProgressStep.State
      if isDone {
        state = .done
      } else if !foundRunning, isBusy || report.status == .searching || report.status == .writing {
        state = .running
        foundRunning = true
      } else {
        state = .pending
      }
      let detail: String
      switch state {
      case .done:
        let prefix = "検索完了: "
        if let event = events.last(where: { $0.hasPrefix(prefix) && $0.contains("→") && $0.contains(query) }),
           let arrow = event.range(of: "→") {
          let countText = event[arrow.upperBound...].filter(\.isNumber)
          detail = countText.isEmpty ? "調べました" : "\(countText)件から"
        } else {
          detail = "調べました"
        }
      case .running:
        let prefix = "検索を開始: "
        if events.contains(where: { $0.hasPrefix(prefix) && $0.contains(query) }) {
          detail = "調べています"
        } else if events.contains(where: { $0.contains("検索を開始") }) {
          detail = "関連する案内を読んでいます"
        } else {
          detail = "調べています"
        }
      case .pending:
        detail = "このあと"
      }
      let title = plannedTitles.indices.contains(index) ? plannedTitles[index] : displayTitle(for: query)
      steps.append(ProgressStep(id: index, title: title, detail: detail, state: state))
    }
    let plannedFourth = plannedTitles.indices.contains(3) ? plannedTitles[3] : nil
    let fourthTitle = usedRecords
      ? (plannedFourth ?? "自分たちの記録と合わせる")
      : ((plannedFourth?.contains("記録") ?? false) ? "根拠をまとめる" : (plannedFourth ?? "根拠をまとめる"))
    let fourthState: ProgressStep.State
    let fourthDetail: String
    if report.status == .complete {
      fourthState = .done
      fourthDetail = usedRecords && recordCount > 0 ? "自分の記録 \(recordCount)件" : "まとめました"
    } else if report.status == .interrupted {
      fourthState = .pending
      fourthDetail = report.interruptionReason == .timedOut ? "時間内に終わりませんでした" : "ここで止めました"
    } else if report.status == .failed {
      fourthState = .pending
      fourthDetail = report.error ?? "このあと"
    } else if report.status == .writing || (!isBusy && !report.sources.isEmpty) {
      fourthState = .running
      fourthDetail = usedRecords ? "自分の記録と照らし合わせています" : "取得した根拠をまとめています"
    } else {
      fourthState = .pending
      fourthDetail = "このあと"
    }
    steps.append(ProgressStep(id: 3, title: fourthTitle, detail: fourthDetail, state: fourthState))
    return steps
  }

  static func recordCount(in report: WebResearchReport) -> Int? {
    let events = report.progressEvents ?? []
    guard let line = events.last(where: { $0.hasPrefix("自分の記録:") }),
          !line.contains("使わない") else { return nil }
    let digits = line.filter(\.isNumber)
    return Int(digits) ?? 0
  }

  private static func displayTitle(for query: String) -> String {
    let cleaned = query.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    return cleaned.count <= 34 ? cleaned : String(cleaned.prefix(34)) + "…"
  }
}
