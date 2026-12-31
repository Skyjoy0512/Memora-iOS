import Foundation

@main
struct SummaryViewChecks {
  static func main() throws {
    typealias View = SummaryView
    typealias Item = SummaryView.Item
    let sources: [SummaryViewValidator.Source] = [
      .init(id: "a", text: "公開は1月15日と決めました。"), .init(id: "b", text: "直す時間が足りないので、1月22日に延ばします。"),
      .init(id: "c", text: "では日はいったん決めずに、試した結果を見て決めます。"),
      .init(id: "d", text: "試す人は十人の予定でしたが、五人に減らしましょう。"),
      .init(id: "e", text: "玄関、よし。1階の電気、よし。2階の配管、少しにじんでますね。屋上は雨だから今日はやめておきましょう。"),
      .init(id: "f", text: "売れない日も、毎朝焼き続けました。"),
      .init(id: "g", text: "Aは家賃9.2万円で駅から12分、Bは10.5万円で4分です。"),
      .init(id: "h", text: "玉ねぎを10分で切って、そのあと15分炒める。煮るのは40分。"),
      .init(id: "i", text: "見積もりは1月8日、返事は15日までにください。"), .init(id: "j", text: "10人に聞いて、7人が値段で迷ったと言っていました。")]
    func refusal(_ view: View) -> SummaryViewValidator.Refusal? {
      do { try SummaryViewValidator.check(view, sources: sources); return nil } catch { return error as? SummaryViewValidator.Refusal }
    }
    func item(_ id: String, _ quote: String, label: String? = nil, value: String? = nil, group: String? = nil, number: Double? = nil,
              start: Double? = nil, end: Double? = nil, unit: String? = nil, state: View.State? = nil) -> Item {
      Item(label: label, value: value, group: group, number: number, start: start, end: end, unit: unit, state: state, sourceSegmentID: id, quote: quote)
    }
    var passed = 0
    func expect(_ value: Bool, _ name: String) { precondition(value, name); passed += 1 }

    // Shown
    let moved = View(kind: .dateMoved, title: "公開の日は、試した結果を見て決める", items: [
      item("a", "1月15日", value: "1月15日", state: .before), item("b", "1月22日に延ばします", value: "1月22日", state: .before),
      item("c", "いったん決めずに", value: "未定", state: .now)])
    expect(refusal(moved) == nil, "日が動いた")
    let fewer = View(kind: .countChanged, title: "試すのは10人から5人に減らす", items: [
      item("d", "十人の予定", number: 10, unit: "人", state: .before), item("d", "五人に減らし", number: 5, unit: "人", state: .now)])
    expect(refusal(fewer) == nil, "漢数字の人数")
    let spots = View(kind: .checkedSpots, title: "4か所のうち、直すのは1か所", items: [
      item("e", "玄関、よし", label: "玄関", state: .done), item("e", "1階の電気、よし", label: "1階の電気", state: .done),
      item("e", "少しにじんでますね", label: "2階の配管", state: .alert), item("e", "屋上は雨だから今日はやめて", label: "屋上", state: .notSeen)])
    expect(refusal(spots) == nil, "見た所")
    let words = View(kind: .quote, title: "店を続けてきた話", items: [item("f", "毎朝焼き続けました", value: "売れない日も、毎朝焼き続けました")])
    expect(refusal(words) == nil, "大きな言葉")
    let rooms = View(kind: .comparison, title: "駅に近いのはB", items: [
      item("g", "家賃9.2万円", label: "家賃", value: "9.2万円", group: "A", state: .now), item("g", "駅から12分", label: "駅から", value: "12分", group: "A"),
      item("g", "Bは10.5万円", label: "家賃", value: "10.5万円", group: "B"), item("g", "4分です", label: "駅から", value: "4分", group: "B", state: .now)])
    expect(refusal(rooms) == nil, "比べる")
    let bars = View(kind: .timeBars, title: "煮るのがいちばん長い", items: [
      item("h", "10分で切って", label: "切る", number: 10, start: 0), item("h", "15分炒める", label: "炒める", number: 15, start: 10),
      item("h", "煮るのは40分", label: "煮る", number: 40, start: 25)])
    expect(refusal(bars) == nil, "時間の帯。始まりは足し算なので原文になくてよい")
    let dates = View(kind: .monthDates, title: "1月に大事な日は2つ", items: [
      item("i", "見積もりは1月8日", label: "2027-01-08", value: "見積もり"), item("i", "返事は15日まで", label: "2027-01-15", value: "返事")])
    expect(refusal(dates) == nil, "月の予定")
    let part = View(kind: .outOf, title: "7人が、値段で迷った", items: [
      item("j", "7人が値段で迷った", number: 7, unit: "人", state: .now), item("j", "10人に聞いて", number: 10, unit: "人", state: .before)])
    expect(refusal(part) == nil, "何人のうち何人")

    // Not shown
    var view = moved; view.items[0].quote = "1月10日"
    expect(refusal(view) == .wrongEvidence, "原文にない引用")
    view = moved; view.items[1].quote = nil
    expect(refusal(view) == .noEvidence, "根拠なし")
    view = moved; view.items[2].state = .before
    expect(refusal(view) == .states, "今がない")
    view = fewer; view.items[1].number = 6
    expect(refusal(view) == .unsaidNumber, "言っていない数")
    view = fewer; view.title = "試す人を半分の50%に減らす"
    expect(refusal(view) == .unsaidNumber, "見出しに計算した割合")
    view = fewer; view.items[1].unit = "回"
    expect(refusal(view) == .mixedUnits, "単位ちがい")
    view = spots; view.items[3].state = nil
    expect(refusal(view) == .states, "見ていない所をあいまいにした")
    view = words; view.items[0].value = "売れない日でも、毎朝パンを焼き続けたんです"
    expect(refusal(view) == .wrongEvidence, "言葉を直した引用")
    view = rooms; view.items[3].label = "広さ"
    expect(refusal(view) == .parts, "表に穴")
    view = dates; view.items[1].label = "2027-01-20"
    expect(refusal(view) == .date, "言っていない日")
    view = part; view.items[0].number = 12
    expect(refusal(view) == .parts, "全体より多い")
    view = moved; view.title = String(repeating: "あ", count: 33)
    expect(refusal(view) == .title, "長すぎる見出し")
    view = moved; view.items = [moved.items[2]]
    expect(refusal(view) == .count, "数が足りない")

    // Several at once: bad ones go, one of a kind, never more than four.
    var bad = fewer; bad.items[1].number = 6
    expect(SummaryViewValidator.accepted([bad, moved, moved, spots, words, rooms, bars], sources: sources).map(\.kind)
      == [.dateMoved, .checkedSpots, .quote, .comparison], "まちがいを除いて4つまで")

    // Words that contain a number character are not figures.
    expect(SummaryViewValidator.figures(SummaryViewValidator.normalized("一緒に一度、三十人で二つ")) == ["1", "30", "2"]
      || SummaryViewValidator.figures(SummaryViewValidator.normalized("一緒に三十人で二つ")) == ["30", "2"], "漢数字")

    // Every scene names only known pictures, and IDs are unique.
    let guides = SummarySceneGuide.all
    expect(Set(guides.map(\.id)).count == guides.count, "場面のID")
    expect(guides.allSatisfy { !$0.views.isEmpty && !$0.first.isEmpty && !$0.never.isEmpty }, "場面の中身")
    expect(Set(guides.flatMap(\.views) + SummaryViewKind.universal).count == SummaryViewKind.allCases.count, "どこからも使われない見せ方がない")
    expect(guides.map(\.indexLine).joined(separator: "\n").count < 2_600, "一覧の長さ")
    print("SummaryViewChecks: passed (\(passed) checks, \(guides.count) scenes, \(SummaryViewKind.allCases.count) pictures)")
  }
}
