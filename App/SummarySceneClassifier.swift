import Foundation

/// Which kinds of conversation a transcript looks like, from what people say in
/// it rather than from the person's occupation. It only orders the lenses the
/// summary may use: the model still reads the text, and an unclear record
/// simply returns nothing.
enum SummarySceneClassifier {
  struct Scene {
    var id: String
    /// Said almost only in this kind of conversation.
    var strong: [String]
    /// Common here, but not proof on its own.
    var weak: [String]
    /// Openings that announce the conversation ("採用面接を始めます").
    var names: [String] = []
    /// Said in a similar conversation that is not this one.
    var against: [String] = []
  }

  static let openingLength = 260
  static let threshold = 3.0
  static let maximumScenes = 3

  private final class ResultCache: @unchecked Sendable {
    let lock = NSLock()
    var text: String?
    var result: [(id: String, score: Double)] = []
  }
  private static let cache = ResultCache()
  private static let cacheLimit = 1_000_000

  /// Scenes ordered by how clearly the text points at them.
  static func ranked(_ text: String) -> [(id: String, score: Double)] {
    let cacheable = text.utf8.count <= cacheLimit
    if cacheable {
      cache.lock.lock()
      if cache.text == text {
        let result = cache.result
        cache.lock.unlock()
        return result
      }
      cache.lock.unlock()
    }
    let body = text.precomposedStringWithCompatibilityMapping.lowercased()
    guard body.count >= 12 else { return [] }
    let opening = String(body.prefix(openingLength))
    // A long meeting mentions many topics in passing. One mention counts for
    // less there than in a two-minute memo.
    let weight = 1 / max(1, (Double(body.count) / 2_000).squareRoot())
    let result = scenes.compactMap { scene -> (String, Double)? in
      let named = scene.names.contains(where: opening.contains) ? 4.0 : 0
      // A very long record makes each mention weigh so little that even every
      // term in a scene could not reach the threshold. Skip those scans.
      let ceiling = (Double(scene.strong.count) * 2 + Double(scene.weak.count)) * weight + named
      guard ceiling >= threshold else { return nil }
      let strong = Double(scene.strong.filter(body.contains).count) * 2 * weight
      let weak = Double(scene.weak.filter(body.contains).count) * weight
      let against = Double(scene.against.filter(body.contains).count) * 2 * weight
      let score = strong + weak + named - against
      return score >= threshold ? (scene.id, score) : nil
    }
    .sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }
    .prefix(maximumScenes).map { (id: $0.0, score: $0.1) }
    if cacheable {
      cache.lock.lock()
      cache.text = text
      cache.result = result
      cache.lock.unlock()
    }
    return result
  }

  /// The one scene to put first, only when it is clearly ahead of the next.
  static func leading(_ text: String) -> String? {
    let found = ranked(text)
    guard let first = found.first else { return nil }
    if found.count > 1, first.score - found[1].score < 0.75 { return nil }
    return first.id
  }

  static let scenes: [Scene] = [
    Scene(id: "content.video",
      strong: ["チャンネル登録", "高評価", "ご視聴ありがとう", "このポッドキャスト"],
      weak: ["今回の動画", "この動画では", "今日の動画", "今回の配信", "今回のエピソード", "概要欄"]),
    Scene(id: "market.sales",
      strong: ["お見積", "見積もりをお送り", "見積もりをお出し", "ご提案の機会", "導入いただ", "ご検討いただ", "弊社の", "御社の", "決裁"],
      weak: ["今お使いの", "困っている", "予算", "導入", "ご契約", "他社", "事例", "デモ", "お時間ありがとうございます", "うちのもの", "見積もり", "年間いくら", "貴社"],
      names: ["商談"], against: ["議題は", "ベンダーを選定"]),
    Scene(id: "market.interview",
      strong: ["志望動機", "志望された", "志望した理由", "自己紹介をお願い", "ご経験を教えて", "いつごろから働け", "いつから働け", "入社", "応募いただ", "前職"],
      weak: ["前の会社", "経験", "強み", "弱み", "働き方", "希望の年収", "担当していました", "逆に質問"],
      names: ["採用面接を", "採用面談を", "面接を始め", "採用面談"], against: ["面接官の皆", "評価シート"]),
    Scene(id: "market.oneOnOne",
      strong: ["1on1", "最近どう", "最近はどう", "困っていることはある", "残業", "抱えすぎ", "キャリア"],
      weak: ["仕事の量", "助かります", "やってみたい", "相談", "体調", "次の一歩", "回そうか", "無理して", "モチベーション"],
      names: ["1on1"], against: ["議題は", "皆さん", "皆さま"]),
    Scene(id: "market.review",
      strong: ["自己評価", "評価面談", "今期の目標", "今期の評価", "達成度", "来期の目標"],
      weak: ["目標", "成果", "課題", "強み", "期待して", "改善点", "半期"],
      names: ["評価面談"], against: ["考課者", "評価者間", "甘辛"]),
    Scene(id: "market.press",
      strong: ["記事に使", "記事にして", "取材", "きっかけから聞かせ", "きっかけを教えて", "掲載", "お話を伺え"],
      weak: ["いつ頃のこと", "そのころは", "つらい時期", "思い出", "写真を撮っても", "原稿", "始めたきっかけ"],
      names: ["取材を始め", "インタビューを始め"], against: ["取材対応", "プレスリリース", "ふだん", "記者会見"]),
    Scene(id: "market.userInterview",
      strong: ["ふだん、", "普段どのように", "ふだんどう", "もし自動で", "最後に使った", "使ってみていかが", "なぜそう感じ"],
      weak: ["困ること", "困ったのは", "どうやって", "使いますか", "使いにくい", "そのとき", "その時に", "面倒", "具体的に教えて", "いつですか"],
      names: ["ユーザーインタビュー"], against: ["議題は", "記事に"]),
    Scene(id: "market.complaint",
      strong: ["申し訳ございません", "ご迷惑をおかけ", "割れてい", "壊れてい", "返金", "交換してもら", "もう2回目", "どうなってるんですか", "お詫び"],
      weak: ["届いた", "注文の番号", "ご注文", "交換", "困ります", "責任者", "手配します", "約束", "いつまでに"],
      against: ["議題は", "対応フロー", "本日の会議"]),
    Scene(id: "market.negotiation",
      strong: ["譲れない", "譲歩", "その条件では", "値引き", "契約条件", "落としどころ", "上限は", "違約金"],
      weak: ["条件", "単価", "支払い", "契約期間", "折り合", "持ち帰", "%で", "合意"],
      names: ["契約条件交渉", "条件交渉"]),
    Scene(id: "work.inspection",
      strong: ["異常なし", "ゆるみ", "点検します", "見ていきます", "よし。", "にじんで", "漏れて", "点検の結果", "交換時期"],
      weak: ["配管", "非常口", "電気", "写真撮", "写真を撮", "ひび", "音がする", "圧力", "油", "1階", "2階", "屋上", "次は"],
      names: ["点検を始め", "点検を行い"], against: ["議題は", "皆さま", "本日の会議"]),
    Scene(id: "work.site",
      strong: ["下地", "足場", "搬入", "工期", "施工", "養生", "墨出し", "配筋", "職人"],
      weak: ["予定は", "遅れ", "内装", "現場", "工程", "配管工事", "電気工事", "部材", "おくれ", "取り付け", "終わっています"],
      names: ["現場進捗"], against: ["お客様の声"]),
    Scene(id: "work.daily",
      strong: ["作業日報", "今日の作業", "を行った", "作業完了", "明日の作業", "本日の作業"],
      weak: ["部材", "資材", "不足した", "使用", "工事", "清掃", "納品", "明日は", "取り付け", "台分", "個つく"],
      against: ["議題は", "申し送り"]),
    Scene(id: "work.recipe",
      strong: ["仕込み", "人分", "炒め", "煮る", "煮込", "焼き色", "塩は", "弱火", "中火", "下ごしらえ", "ゆで"],
      weak: ["グラム", "リットル", "分焼", "分で切", "玉ねぎ", "皿", "冷まし", "混ぜ", "味", "盛り付け", "オーブン"],
      against: ["議題は", "来客数"]),
    Scene(id: "work.shift-handover",
      strong: ["申し送り", "移動介助", "食事介助", "夜勤", "日勤", "次の担当", "服薬", "明日の担当者", "見守り", "ナースコール"],
      weak: ["変わりなし", "熱は", "ごはん", "食事", "半分残", "血圧", "散歩", "ご家族", "薬", "トイレ", "転倒", "入浴", "共有して"],
      names: ["申し送り"], against: ["議題は"]),
    Scene(id: "work.customer-chart",
      strong: ["前髪", "毛先", "染め", "カラーも", "パーマ", "髪", "施術", "ネイル", "耳の後ろ", "まつげ"],
      weak: ["切りたい", "長さ", "前回は", "はねやす", "しみ", "暗く", "明るく", "次は", "仕上がり", "どんな感じ"],
      against: ["議題は"]),
    Scene(id: "work.delivery",
      strong: ["不在票", "届けました", "倉庫を出", "受け取りは", "荷下ろし", "積み込み", "留守でした", "再配達"],
      weak: ["箱を", "配達", "便", "入口", "渋滞", "時半に", "ルート", "駅前", "もう一度行"],
      against: ["議題は", "最適化"]),
    Scene(id: "work.growth",
      strong: ["ハウス", "肥料", "収穫", "葉が", "水やり", "牛", "餌", "虫が", "苗", "畑"],
      weak: ["気温", "センチ", "黄色", "伸び", "土", "雨", "見る。", "トマト", "いちご", "元気"],
      against: ["議題は", "本日の会議", "皆さん"]),
    Scene(id: "work.research",
      strong: ["回目の測定", "測定", "仮説", "再現", "試料", "条件を変え", "結果は1回目", "誤差", "対照"],
      weak: ["温度", "上げました", "結果", "原因はまだ", "次は", "グラフ", "回目", "値"],
      against: ["議題は", "売上", "皆さま"]),
    Scene(id: "work.learning",
      strong: ["テストに出", "教科書", "今日の授業", "まちがえやす", "まちがえる人", "この公式", "復習", "講義", "試験"],
      weak: ["の話をします", "というのは", "覚えて", "例えば", "来週は", "ページ", "といいます", "ポイントは"],
      names: ["授業を始め", "講義を始め"], against: ["議題は", "結合テスト", "テスト計画"]),
    Scene(id: "market.lecture",
      strong: ["ご講演", "登壇", "本日の講演", "質疑応答", "講師の", "ご質問のある方", "ご紹介にあずか"],
      weak: ["お話しします", "事例", "スライド", "会場", "先生", "参加者", "学び", "ありがとうございました"],
      names: ["講演会", "社外講師セミナー", "講演を"]),
    Scene(id: "market.seminar",
      strong: ["勉強会", "ワークショップ", "研修", "トレーニング", "演習"],
      weak: ["グループ", "ワーク", "学ん", "事例", "講師", "参加者", "やってみましょう", "スキル"],
      names: ["勉強会", "ワークショップを", "トレーニングセッション", "研修を始め"]),
    Scene(id: "market.handover",
      strong: ["引き継ぎ", "引継ぎ", "引き継", "後任", "必ず", "忘れないでください", "わからない時は", "仕事をお願いします"],
      weak: ["まず", "次に", "そのあと", "手順", "毎月", "一覧", "名簿", "権限", "マニュアル", "連絡先", "月末", "だれに聞け"],
      names: ["業務引継", "引き継ぎを"], against: ["申し送り", "議事"]),
    Scene(id: "market.incidentReview",
      strong: ["障害", "サーバー", "復旧", "ロールバック", "落ちて", "気づきました", "再発防止", "止まった件", "切り戻"],
      weak: ["原因", "時5分", "お知らせの条件", "メモリ", "影響", "なぜ", "監視", "消し忘れ", "戻しています", "ログ"],
      names: ["障害のふりかえり", "障害報告"], against: ["訓練", "避難"]),
    Scene(id: "market.brainstorm",
      strong: ["思いついた", "アイデア", "出していきましょう", "いいね", "名前はどう", "突飛", "否定しない"],
      weak: ["とか", "どうかな", "それいい", "覚えやす", "絞って", "おもしろ", "たとえば", "案", "発想"],
      names: ["ブレインストーミング", "ブレスト", "アイデア検証", "アイデア出し"]),
    Scene(id: "market.designReview",
      strong: ["デザインレビュー", "画面遷移", "余白", "視認性", "ボタンの", "配色", "レイアウト"],
      weak: ["文字の大きさ", "見やす", "色", "利用者", "導線", "アイコン", "画面"],
      names: ["デザインレビュー", "ui/ux改善"]),
    Scene(id: "market.standup",
      strong: ["昨日は", "今日は", "困っていることは", "スタンドアップ", "デイリー", "ブロッカー"],
      weak: ["昨日", "今日やる", "進めます", "止まってい", "対応中", "完了しました"],
      names: ["スタンドアップ", "デイリースクラム", "朝会"], against: ["授業", "歩いた"]),
    Scene(id: "market.retro",
      strong: ["ふりかえり", "振り返り", "よかったこと", "続けたい", "次に試す", "kpt"],
      weak: ["課題", "うまくいった", "うまくいかなかった", "改善", "半期", "次回は"],
      names: ["振り返り会議", "ふりかえり", "クロージングミーティング", "プロジェクト終了報告"], against: ["止まった件"]),
    Scene(id: "market.kickoff",
      strong: ["キックオフ", "立ち上げ", "プロジェクトの目的", "体制図", "ゴールは"],
      weak: ["目的", "範囲", "体制", "役割", "スケジュール", "マイルストーン"],
      names: ["キックオフ", "立ち上げ説明会"]),
    Scene(id: "market.householdPlanning",
      strong: ["お父さん", "お母さん", "ママ", "パパ", "子どもたち", "おばあちゃん", "うちの犬", "犬も"],
      weak: ["旅行", "引っ越し", "がいいな", "がいい", "にしたいね", "行こうか", "お金", "夏", "学校", "週末", "見てみるね", "私は"],
      against: ["議題は", "今日は朝から", "お客様"]),
    Scene(id: "work.consultation",
      strong: ["申込書", "印鑑証明", "定款", "契約書", "相続", "申請", "委任状", "必要書類", "役所", "ご相談"],
      weak: ["何が必要", "書類", "取れます", "持ってきました", "までに取って", "費用", "手続き", "期限", "次までに"],
      against: ["議題は", "本日の会議"]),
    Scene(id: "work.shopping",
      strong: ["家賃", "平米", "駅から", "内見", "買っておく", "買い物", "見比べ"],
      weak: ["円", "円、", "見てきた", "広い", "安い", "もう一度", "牛乳", "予約", "台所", "欲しい"],
      against: ["議題は", "お客様", "オーナー", "売上"]),
    Scene(id: "work.journal",
      strong: ["歩いた", "おいしかった", "いい日だった", "散歩", "日記", "公園に", "楽しかった", "夜は", "疲れた"],
      weak: ["今日は", "朝から", "帰りに", "天気", "友達", "家族と", "見つけた", "寄って", "寝", "休日", "週末"],
      against: ["議題は", "お疲れ様です", "佐々木さん、", "本日", "人分"]),
    Scene(id: "market.regular",
      strong: ["定例", "前回の宿題", "前回からの", "来週もう一度", "スタッフ配置", "シフト", "体制に", "議題は"],
      weak: ["進捗", "決めます", "担当", "予算", "公開の日", "でいきましょう", "それでいきます", "会議", "共有", "確認", "次回"],
      names: ["定例", "課内ミーティング", "部門会議", "連絡会"])
  ]
}
