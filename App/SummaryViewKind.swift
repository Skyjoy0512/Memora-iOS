import Foundation

/// The pictures a summary may use. The model chooses one and fills it with what
/// was said; Memora draws it. Nothing here is executable.
enum SummaryViewKind: String, Codable, CaseIterable, Sendable {
  /// 日が動いた: 日や時期が前と変わった
  case dateMoved
  /// 決まった: いくつかの案から1つに決めた
  case picked
  /// まだ決まらない: 話したが決まらなかった、答えていない
  case stillOpen
  /// 増えた・減った（前と今）: 人数や金額が前と変わった
  case countChanged
  /// 分かれた: 1つの話が2つ以上に分かれた
  case split
  /// やめた: やめると決めた
  case stopped
  /// 前に戻った: 一度変えて、前の案に戻した
  case returned
  /// 人が変わった: 担当や窓口が変わった
  case personChanged
  /// 比べる: 同じ条件で2つから4つを比べた
  case comparison
  /// 前回と今回: 前の状態と今の状態が両方出た
  case beforeAfter
  /// 良い点と困る点: 1つの物の良し悪しを話した
  case prosCons
  /// 賛成と反対: だれが賛成、反対かはっきり言った
  case forAgainst
  /// 予定と実際: 予定の日数や数と、実際が両方出た
  case plannedActual
  /// 増えた・減った（続けて）: 同じ数が3回以上出た
  case trend
  /// 内わけ: 全体と、その中身の数が出た
  case breakdown
  /// 何人のうち何人: 全体の数と、その中の数が出た
  case outOf
  /// ちょうどいい所: よい幅（何から何まで）が出た
  case range
  /// 大きな数ひとつ: その数だけ覚えればよい
  case bigNumber
  /// 残りの量: 残りの量と、いっぱいの量が両方出た
  case remaining
  /// 材料と量: 材料と量が出た
  case ingredients
  /// 時間の帯: 作業ごとの時間が出た
  case timeBars
  /// 一日の流れ: 時刻と出来事が2つ以上出た
  case dayFlow
  /// 月の予定: 大事な日が2つ以上出た
  case monthDates
  /// 手順: 順番のある作り方、やり方
  case steps
  /// 人と役割: だれが何をする人かが大事
  case roles
  /// だれが何をするか: 複数の人に仕事を分けた
  case shares
  /// それぞれの希望: 人によって希望がちがう
  case wishes
  /// 人ごとの一日: 何人かの食事や様子を順に言った
  case peopleDay
  /// 見た所: 場所や機械を順に見た
  case checkedSpots
  /// そろった物: いる物のうち、ある物とない物が出た
  case documents
  /// もとと、できる物: 何かから何かができる仕組み
  case makes
  /// なぜ起きたか: 原因をたどって話した
  case causeChain
  /// 先にやる順: 順番を会話で決めた
  case priority
  /// 覚えるカード: 問いと答えの形で覚える内容
  case flashcards
  /// 大きな言葉: そのまま残したい一言
  case quote

  struct Rule: Sendable {
    var name: String
    var when: String
    var fill: String
    var count: ClosedRange<Int>
    var needsNumber: Bool
  }

  var rule: Rule {
    switch self {
    case .dateMoved: Rule(name: "日が動いた", when: "日や時期が前と変わった", fill: "古い順。前の日はbefore、今はnow。決まっていなければvalueを「未定」", count: 2...4, needsNumber: false)
    case .picked: Rule(name: "決まった", when: "いくつかの案から1つに決めた", fill: "選んだ案はnow、ほかはrejected", count: 2...4, needsNumber: false)
    case .stillOpen: Rule(name: "まだ決まらない", when: "話したが決まらなかった、答えていない", fill: "1つずつopen。単位があればunit", count: 1...3, needsNumber: false)
    case .countChanged: Rule(name: "増えた・減った（前と今）", when: "人数や金額が前と変わった", fill: "前はbefore、今はnow。numberとunitを必ず入れる", count: 2...2, needsNumber: true)
    case .split: Rule(name: "分かれた", when: "1つの話が2つ以上に分かれた", fill: "元の話をbefore、分かれた先を決まっていればnow、まだならopen", count: 3...4, needsNumber: false)
    case .stopped: Rule(name: "やめた", when: "やめると決めた", fill: "やめた物を1つrejected", count: 1...1, needsNumber: false)
    case .returned: Rule(name: "前に戻った", when: "一度変えて、前の案に戻した", fill: "古い順にbefore、rejected、now", count: 3...3, needsNumber: false)
    case .personChanged: Rule(name: "人が変わった", when: "担当や窓口が変わった", fill: "前の人before、今の人now", count: 2...2, needsNumber: false)
    case .comparison: Rule(name: "比べる", when: "同じ条件で2つから4つを比べた", fill: "groupに品名、labelに条件、valueに値。条件ごとにいちばんよい物だけnow（会話でよいと言った時だけ）", count: 4...16, needsNumber: false)
    case .beforeAfter: Rule(name: "前回と今回", when: "前の状態と今の状態が両方出た", fill: "groupに見る点、前before、今now", count: 2...6, needsNumber: false)
    case .prosCons: Rule(name: "良い点と困る点", when: "1つの物の良し悪しを話した", fill: "groupは「良い」か「困る」", count: 2...8, needsNumber: false)
    case .forAgainst: Rule(name: "賛成と反対", when: "だれが賛成、反対かはっきり言った", fill: "labelに名前、groupは「賛成」「反対」「まだ」", count: 2...10, needsNumber: false)
    case .plannedActual: Rule(name: "予定と実際", when: "予定の日数や数と、実際が両方出た", fill: "groupに作業名、labelは「予定」「実際」、numberとunit", count: 2...10, needsNumber: true)
    case .trend: Rule(name: "増えた・減った（続けて）", when: "同じ数が3回以上出た", fill: "古い順。labelに時期、numberとunit。今がnow", count: 3...8, needsNumber: true)
    case .breakdown: Rule(name: "内わけ", when: "全体と、その中身の数が出た", fill: "大きい順。numberとunitをそろえる", count: 2...5, needsNumber: true)
    case .outOf: Rule(name: "何人のうち何人", when: "全体の数と、その中の数が出た", fill: "1つ目が当てはまる数now、2つ目が全体before", count: 2...2, needsNumber: true)
    case .range: Rule(name: "ちょうどいい所", when: "よい幅（何から何まで）が出た", fill: "startとendとunit。外れるとどうなるかはnote", count: 1...1, needsNumber: true)
    case .bigNumber: Rule(name: "大きな数ひとつ", when: "その数だけ覚えればよい", fill: "1つnow。numberとunit", count: 1...1, needsNumber: true)
    case .remaining: Rule(name: "残りの量", when: "残りの量と、いっぱいの量が両方出た", fill: "numberが残り、endがいっぱいの量。少ないと言った物はalert", count: 1...6, needsNumber: true)
    case .ingredients: Rule(name: "材料と量", when: "材料と量が出た", fill: "labelに材料、valueに量", count: 2...16, needsNumber: false)
    case .timeBars: Rule(name: "時間の帯", when: "作業ごとの時間が出た", fill: "startに始まり（分）、numberに長さ（分）。同時にする物は重ねる", count: 2...7, needsNumber: true)
    case .dayFlow: Rule(name: "一日の流れ", when: "時刻と出来事が2つ以上出た", fill: "labelに時刻、valueに出来事。うまくいかなかった物はalert", count: 2...8, needsNumber: false)
    case .monthDates: Rule(name: "月の予定", when: "大事な日が2つ以上出た", fill: "labelに日付（YYYY-MM-DD）、valueに何の日か", count: 2...6, needsNumber: false)
    case .steps: Rule(name: "手順", when: "順番のある作り方、やり方", fill: "順番どおり。忘れやすいと言った所はalert", count: 2...9, needsNumber: false)
    case .roles: Rule(name: "人と役割", when: "だれが何をする人かが大事", fill: "labelに名前、valueに役割。決める人はnow", count: 2...5, needsNumber: false)
    case .shares: Rule(name: "だれが何をするか", when: "複数の人に仕事を分けた", fill: "groupに名前、valueに仕事", count: 2...12, needsNumber: false)
    case .wishes: Rule(name: "それぞれの希望", when: "人によって希望がちがう", fill: "labelに名前、valueに希望", count: 2...6, needsNumber: false)
    case .peopleDay: Rule(name: "人ごとの一日", when: "何人かの食事や様子を順に言った", fill: "groupに名前、labelに時間帯、valueに様子。いつもとちがう所だけalert、まだはnotSeen", count: 2...30, needsNumber: false)
    case .checkedSpots: Rule(name: "見た所", when: "場所や機械を順に見た", fill: "よしはdone、直す所はalert、見ていない所はnotSeen", count: 2...24, needsNumber: false)
    case .documents: Rule(name: "そろった物", when: "いる物のうち、ある物とない物が出た", fill: "ある物done、ない物open", count: 2...12, needsNumber: false)
    case .makes: Rule(name: "もとと、できる物", when: "何かから何かができる仕組み", fill: "もとはbefore、できる物はnow", count: 2...7, needsNumber: false)
    case .causeChain: Rule(name: "なぜ起きたか", when: "原因をたどって話した", fill: "起きたことから順。確かめた原因はnow、たぶんの原因はopen", count: 2...5, needsNumber: false)
    case .priority: Rule(name: "先にやる順", when: "順番を会話で決めた", fill: "決めた順。最初がnow", count: 2...5, needsNumber: false)
    case .flashcards: Rule(name: "覚えるカード", when: "問いと答えの形で覚える内容", fill: "labelに問い、valueに答え", count: 1...8, needsNumber: false)
    case .quote: Rule(name: "大きな言葉", when: "そのまま残したい一言", fill: "valueに原文のままの言葉、labelに話した人", count: 1...3, needsNumber: false)
    }
  }

  /// Offered for any conversation, because every kind of record can hold them.
  static let universal: [SummaryViewKind] = [.dateMoved, .picked, .stillOpen, .countChanged, .split, .stopped,
    .returned, .personChanged, .quote]

  var instruction: String { "\(rawValue): \(rule.when)。\(rule.fill)。\(rule.count.lowerBound)〜\(rule.count.upperBound)個" }
}
