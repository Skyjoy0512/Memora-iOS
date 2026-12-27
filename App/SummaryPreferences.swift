import Foundation

struct SummaryPreferences: Codable, Equatable {
  enum Method: String, Codable, CaseIterable {
    case automatic, fixed
    var title: String { self == .automatic ? "AIにおまかせ" : "既定のテンプレートを使用" }
  }
  enum DisplayOrder: String, Codable, CaseIterable {
    case importance, chronological
    var title: String { self == .importance ? "重要情報を先に" : "時系列を重視" }
  }
  /// The three summary sections whose visible order the person can change.
  enum SectionKey: String, Codable, CaseIterable, Sendable {
    case decisions, tasks, questions

    var title: String {
      switch self {
      case .decisions: "決まったこと"
      case .tasks: "次にすること"
      case .questions: "まだ決まっていないこと"
      }
    }
  }

  static let defaultSectionOrder: [SectionKey] = [.decisions, .tasks, .questions]
  static let sectionOrderDefaultsKey = "memora.summary.sectionOrder.v1"

  var method: Method = .automatic
  var length: SummaryLength = .standard
  var displayOrder: DisplayOrder = .importance
  var sectionOrder: [SectionKey] = SummaryPreferences.defaultSectionOrder
  var processingMode: SummaryProcessingMode = .balanced

  static func normalizedSectionOrder(_ keys: [SectionKey]) -> [SectionKey] {
    var result: [SectionKey] = []
    for key in keys where !result.contains(key) { result.append(key) }
    for key in defaultSectionOrder where !result.contains(key) { result.append(key) }
    return result
  }

  /// The order the settings screen has saved since before the order became
  /// part of the generation preferences. Existing values migrate on load.
  static func savedSectionOrder(defaults: UserDefaults = .standard) -> [SectionKey]? {
    guard let raw = defaults.string(forKey: sectionOrderDefaultsKey) else { return nil }
    let keys = raw.split(separator: ",").compactMap { SectionKey(rawValue: String($0)) }
    return keys.isEmpty ? nil : normalizedSectionOrder(keys)
  }

  static func loadOrMigrate(defaults: UserDefaults = .standard) -> Self {
    let key = "memora.summaryPreferences"
    var preferences: Self
    if let saved = defaults.data(forKey: key),
       let decoded = try? JSONDecoder().decode(Self.self, from: saved) {
      preferences = decoded
    } else {
      preferences = initial(defaults: defaults)
    }
    if let savedOrder = savedSectionOrder(defaults: defaults) {
      preferences.sectionOrder = savedOrder
    }
    if let encoded = try? JSONEncoder().encode(preferences) { defaults.set(encoded, forKey: key) }
    return preferences
  }

  var orderingInstruction: String {
    displayOrder == .chronological
      ? "発言・出来事の時系列で整理する。明示的な固定形式だけは指定順序を守る。"
      : "結論・注意点・約束を先に整理し、背景・理由・条件を関連付ける。明示的な固定形式だけは指定順序を守る。"
  }

  var sectionOrderInstruction: String {
    let headings = sectionOrder.map { key -> String in
      switch key {
      case .decisions: "決定事項"
      case .tasks: "次のアクション"
      case .questions: "決まっていない問い"
      }
    }
    return "本文では、該当する内容がある節だけを使って、\(headings.joined(separator: " → ")) の順に並べる。"
  }

  static func initial(defaults: UserDefaults = .standard) -> Self {
    let existing = defaults.bool(forKey: "hasSeenMemoraWelcome")
      || defaults.string(forKey: "memora.summary.defaultTemplate") != nil
    return Self(method: existing ? .fixed : .automatic)
  }
}

extension SummaryPreferences {
  private enum CodingKeys: String, CodingKey { case method, length, displayOrder, sectionOrder, processingMode }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    method = try values.decodeIfPresent(Method.self, forKey: .method) ?? .automatic
    length = try values.decodeIfPresent(SummaryLength.self, forKey: .length) ?? .standard
    displayOrder = try values.decodeIfPresent(DisplayOrder.self, forKey: .displayOrder) ?? .importance
    if let saved = try? values.decodeIfPresent([SectionKey].self, forKey: .sectionOrder) {
      sectionOrder = Self.normalizedSectionOrder(saved)
    } else {
      sectionOrder = Self.defaultSectionOrder
    }
    processingMode = try values.decodeIfPresent(SummaryProcessingMode.self, forKey: .processingMode) ?? .balanced
  }
}
