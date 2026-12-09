#if DEBUG
import SwiftUI

/// Reviewed values from Memora Brand Master v2.2. Comparison only: nothing here
/// changes a production token, and every entry stays unapproved.
enum BrandLabCatalog {
  static let packVersion = "2.2"
  static let baselineLabel = "旧v1（比較基準）"

  static let symbolSizes: [CGFloat] = [18, 24, 26, 28, 32, 48]
  static let inlineSymbolSizes: [CGFloat] = [24, 26, 28]

  static let symbolNote = """
  4色4パスの原形を本番表示しています。回答横は26ptを採用。24/28ptと16–20ptは比較記録です。\
  黄色と赤の接触、モノクロでの分離は実機で確認します。
  """

  struct IconCandidate: Identifiable {
    var id: Int { occupancy }
    var occupancy: Int
    var assetName: String
    var isPreferredComparison: Bool
  }

  static let iconCandidates = [
    IconCandidate(occupancy: 60, assetName: "MemoraIconCandidate60", isPreferredComparison: false),
    IconCandidate(occupancy: 66, assetName: "MemoraIconCandidate66", isPreferredComparison: true),
    IconCandidate(occupancy: 72, assetName: "MemoraIconCandidate72", isPreferredComparison: false),
  ]

  static let iconNote = """
  実輪郭66%を本番アイコンに採用しました。60/72%は比較記録です。\
  旧アイコンの実測は63.87%。iOSのマスクはシミュレータで確認し、実機は未検証です。
  """

  struct Swatches {
    var background: String
    var surface: String
    var elevated: String
    var ink: String
    var secondary: String
    var border: String
    var action: String
    var onAction: String
    var success: String
    var warning: String
    var danger: String
    var controlBorder: String
  }

  struct Palette: Identifiable {
    var id: String { title }
    var title: String
    var detail: String
    var light: Swatches
    var dark: Swatches
    var isCandidate: Bool
  }

  static let currentPalette = Palette(
    title: "旧v1（比較基準）",
    detail: "Paper採用前の基準色。",
    light: Swatches(background: "F8F8F8", surface: "F3F3F3", elevated: "FFFFFF",
      ink: "0D0D0D", secondary: "5D5D5D", border: "E5E5E5", action: "0D0D0D",
      onAction: "FFFFFF", success: "00692A", warning: "923B0F", danger: "BA2623",
      controlBorder: "E5E5E5"),
    dark: Swatches(background: "212121", surface: "303030", elevated: "303030",
      ink: "FFFFFF", secondary: "AFAFAF", border: "353535", action: "FFFFFF",
      onAction: "0D0D0D", success: "66D492", warning: "FF9E6C", danger: "FF908E",
      controlBorder: "353535"),
    isCandidate: false)

  static let warmPalette = Palette(
    title: "Paper（本番採用）",
    detail: "アプリの背景・面・文字に採用。",
    light: Swatches(background: "FCFBF8", surface: "F5F2EB", elevated: "FFFFFF",
      ink: "292822", secondary: "716E65", border: "DCD8CF", action: "292822",
      onAction: "FCFBF8", success: "466B48", warning: "805900", danger: "A04335",
      controlBorder: "8A867D"),
    dark: Swatches(background: "191917", surface: "232320", elevated: "2D2D28",
      ink: "EDEAE2", secondary: "B3B0A6", border: "45453F", action: "EDEAE2",
      onAction: "191917", success: "9BC79A", warning: "EBC670", danger: "F0A18E",
      controlBorder: "88857B"),
    isCandidate: false)

  static let paletteNote = """
  Paperは本番採用しました。文字色・状態色は3面×2テーマの36組すべてが4.5:1／3:1を満たす\
  （v1.9監査）。装飾罫線は1.27–1.82で、操作境界には別に #8A867D（ライト）／#88857B（ダーク）を\
  使います。黄色 #D8AC45 はPaper上2.05:1のため、小さい文字や唯一の状態表現に使いません。\
  Liquid Glassとの合成は実機未検証です。
  """

  struct TypeSample: Identifiable {
    var id: String
    var title: String
    var detail: String
    var usesSerif: Bool
    var lineSpacing: CGFloat
    var isCandidate: Bool
  }

  static let typeSamples = [
    TypeSample(id: "sans", title: "System sans（維持基準）",
      detail: "操作・AI・議事録。17pt / 1.75の比較基準。",
      usesSerif: false, lineSpacing: 6, isCandidate: false),
    TypeSample(id: "serif", title: "Serif（ジャーナル本文に採用）",
      detail: "iOSのserif代理。Newsreader・Noto Serif JPは未同梱・未検証。",
      usesSerif: true, lineSpacing: 8, isCandidate: false),
  ]

  static let typeSampleText = """
  会議の記録は、話した内容だけでは足りない。決まったこと、残った問い、次に動く人。\
  それらが同じ場所に残って初めて、記憶は次の判断に使える。
  """

  struct MotionCandidate: Identifiable {
    var id: String
    var name: String
    var milliseconds: Int
    var note: String
  }

  static let brandMotion = [
    MotionCandidate(id: "assembly", name: "Assembly", milliseconds: 780, note: "形が集まる"),
    MotionCandidate(id: "retrieval", name: "Retrieval", milliseconds: 940, note: "記憶をたどる"),
    MotionCandidate(id: "synthesis", name: "Synthesis", milliseconds: 1680, note: "要約へ組み上がる"),
    MotionCandidate(id: "reframe", name: "Reframe", milliseconds: 1880, note: "見え方を組み替える"),
  ]

  static let functionalMotion = [
    MotionCandidate(id: "persistedRow", name: "保存後の行追加", milliseconds: 220, note: "保存確定後"),
    MotionCandidate(id: "tabSelection", name: "タブ選択", milliseconds: 280, note: "候補"),
    MotionCandidate(id: "menu", name: "メニュー", milliseconds: 280, note: "候補"),
    MotionCandidate(id: "press", name: "押下", milliseconds: 100, note: "候補"),
    MotionCandidate(id: "duplicate", name: "重複", milliseconds: 0, note: "即時"),
    MotionCandidate(id: "firstToken", name: "本文の到着", milliseconds: 0, note: "遅延しない"),
    MotionCandidate(id: "interruption", name: "中断", milliseconds: 0, note: "即時"),
  ]

  static let motionNote = """
  Ask AIの待機表示は現行の静止のままです。空状態のAssemblyと引用行のRetrievalは採用済みです。\
  Reduce Motionでは視覚演出だけを抑え、処理・保存・本文到着は止めません。描画負荷は未検証です。
  """

  struct ReviewGate: Identifiable {
    var id: String
    var area: String
    var check: String
    var decisions: String
  }

  static let reviewGates = [
    ReviewGate(id: "GATE-01", area: "アイコン", check: "60/66/72%を実機のホーム画面で比較", decisions: "B04"),
    ReviewGate(id: "GATE-02", area: "カラー", check: "現行背景の維持か暖色採用か。Liquid Glass合成を実機評価", decisions: "F01/F02/F05"),
    ReviewGate(id: "GATE-03", area: "タイポグラフィ", check: "実フォント、和英混植、ライセンス", decisions: "F03/C02"),
    ReviewGate(id: "GATE-04", area: "モーション", check: "描画負荷、割り込み、Reduce Motion、本文の即時表示", decisions: "M01/M02/M03/M04"),
    ReviewGate(id: "GATE-05", area: "画面", check: "8画面の実機差分、長文、IME、キーボード、VoiceOver", decisions: "F04/C01/W03/S02"),
    ReviewGate(id: "GATE-06", area: "公開", check: "購入・復元・クラウド・プライバシー・価格の提供可否", decisions: "E01/E03/G01"),
    ReviewGate(id: "GATE-07", area: "録音", check: "現行維持。新しいUIとLive Activityは別途承認", decisions: "R01/R02"),
    ReviewGate(id: "GATE-08", area: "大画面", check: "iPad・Macの対応可否、ウィンドウ状態と権限", decisions: "S01/S02"),
  ]

  struct Decision: Identifiable {
    var id: String
    var target: String
    var category: String
    var reference: String
    var policy: String
    var boundary: String
  }

  static let decisionCounts = "基準10・選択済み2・候補13・実験2・保留3"

  static let decisionCategories = ["維持基準", "選択済み方向", "比較候補", "実験", "保留"]

  static let decisions = [
    Decision(id: "B01", target: "現行ワードマーク", category: "維持基準", reference: "v1.6",
      policy: "原本SVGを保持。文字形を変更しない。", boundary: "Git blob a15a9767と一致。"),
    Decision(id: "B02", target: "Playful Assembly", category: "選択済み方向", reference: "v0.9 / v1.5",
      policy: "4色4パスの原形を基準にする。", boundary: "選択済みの方向。サイズ・余白は未確定。"),
    Decision(id: "B03", target: "シンボルの光学サイズ", category: "比較候補", reference: "v1.9 / v2.1",
      policy: "24–28ptを回答横の比較範囲、26を見本にする。", boundary: "16–20ptは実機比較。輪郭は変更しない。"),
    Decision(id: "B04", target: "アプリアイコン", category: "比較候補", reference: "v1.9",
      policy: "実輪郭60/66/72%のライト・ダークを比較する。", boundary: "66%は推奨比較点。iOSマスク未検証。"),
    Decision(id: "F01", target: "アプリ背景色", category: "維持基準", reference: "v1.0 / v1.7",
      policy: "現行 #F8F8F8（ライト）を参照基準として保持する。", boundary: "暖色候補をアプリ全体へ自動適用しない。"),
    Decision(id: "F02", target: "Paper / warm palette", category: "比較候補", reference: "v1.6 / v1.1",
      policy: "LPはPaper候補。アプリは比較のみ。", boundary: "LP背景とアプリの背景を別トークンにする。"),
    Decision(id: "F03", target: "書体", category: "比較候補", reference: "v2.0 / v2.1",
      policy: "操作・AI・議事録はsystem sans、編集本文だけserif候補。", boundary: "NewsreaderとiOS実フォントは未検証。"),
    Decision(id: "F04", target: "余白と入力欄", category: "維持基準", reference: "v1.7 / v2.1",
      policy: "680pt読み幅・共通footer・44pt操作目標を保護する。", boundary: "横20/狭幅16は比較候補。CSS値をそのまま適用しない。"),
    Decision(id: "F05", target: "ブランド色と状態色", category: "維持基準", reference: "v1.9 / v2.1",
      policy: "ブランド色と状態色を分離する。", boundary: "黄色を小文字や唯一の状態表現にしない。"),
    Decision(id: "M01", target: "ブランドの4シーン", category: "比較候補", reference: "v1.5",
      policy: "Assembly 780 / Retrieval 940 / Synthesis 1680 / Reframe 1880ms。", boundary: "旧v0.7–0.9の長尺を最新候補扱いしない。"),
    Decision(id: "M02", target: "Ask AI待機", category: "比較候補", reference: "v1.5",
      policy: "静止を優先候補とし、処理文は事実を表示する。", boundary: "本文到着を遅延しない。"),
    Decision(id: "M03", target: "機能操作の時間", category: "比較候補", reference: "v2.0 / v2.1",
      policy: "保存確定後の行追加220ms。重複・本文到着・中断は即時。", boundary: "速度連続性とネイティブは未検証。"),
    Decision(id: "M04", target: "Reduce Motion", category: "維持基準", reference: "v1.5",
      policy: "処理や操作を止めず、視覚演出だけ抑える。", boundary: "非表示・中断時の停止を検証する。"),
    Decision(id: "A01", target: "固定8構図", category: "比較候補", reference: "v1.1 / v1.3",
      policy: "用途・サイズで選ぶ。Compact coverを初期比較案にする。", boundary: "正式ロゴの代替ではない。"),
    Decision(id: "A02", target: "シード生成", category: "実験", reference: "v0.9",
      policy: "安定ID由来の構図を探索する。", boundary: "機密本文を使わない。"),
    Decision(id: "C01", target: "AI回答・生成UI", category: "維持基準", reference: "v1.2",
      policy: "既存Markdown / NativeAI / JSONRenderと操作制約を維持する。", boundary: "新schemaやエンジンを前提にしない。"),
    Decision(id: "C02", target: "組版・ポスター", category: "比較候補", reference: "v2.0 / v2.1",
      policy: "機能本文17/1.75、編集本文17/1.85を比較基準にする。", boundary: "主張と出典の対応を保持する。"),
    Decision(id: "C03", target: "PPTXの業務テーマ", category: "維持基準", reference: "v1.2",
      policy: "既存白・黒・青・橙と企業テンプレートを保護する。", boundary: "Memora Editorialは追加候補。"),
    Decision(id: "C04", target: "人物グラフ", category: "実験", reference: "v1.2",
      policy: "出典付きの記録関係のみを検討する。", boundary: "推測した親密度・性格を表示しない。"),
    Decision(id: "W01", target: "参照資料の取り込み", category: "選択済み方向", reference: "v1.3",
      policy: "保存後に一覧へ留まり、明示操作で開く。", boundary: "保存・抽出・要約・参照可否は独立。"),
    Decision(id: "W02", target: "個人とチーム、5分類", category: "維持基準", reference: "v1.3",
      policy: "現行の分離・権限・5分類を保護する。", boundary: "参照範囲をUIだけで認可しない。"),
    Decision(id: "W03", target: "カバー表示", category: "比較候補", reference: "v1.3 / v2.1",
      policy: "Compact coverを優先比較する。", boundary: "強制しない。長いタイトルと文字拡大で評価する。"),
    Decision(id: "E01", target: "設定・プラン", category: "維持基準", reference: "v1.4",
      policy: "購入・復元未接続を維持し、ローカル選択は購入ではない。", boundary: "価格は案。Proクラウド文字起こしを訴求しない。"),
    Decision(id: "E02", target: "ウィジェット", category: "比較候補", reference: "v1.4",
      policy: "既存4種＋Controlを基準にする。", boundary: "共有初期OFF。Face ID・チーム・復元中は非表示。"),
    Decision(id: "E03", target: "ブランドLP", category: "比較候補", reference: "v1.6",
      policy: "抽象グラフィック・実ワードマーク・提供予定明記。", boundary: "公開前に実機・価格・プライバシーを確認する。"),
    Decision(id: "S01", target: "ペイン構成", category: "比較候補", reference: "v1.7",
      policy: "760 / 1180幅を比較候補とする。", boundary: "Mac・iPad対応を実装済みと扱わない。"),
    Decision(id: "S02", target: "状態の連続性", category: "維持基準", reference: "v1.7",
      policy: "ID・範囲・下書き・引用元を保持する。", boundary: "実機のIME・ウィンドウ・キーボードは未検証。"),
    Decision(id: "R01", target: "新しい録音UI", category: "保留", reference: "v1.0 HOLD",
      policy: "v0.9の波形・彫刻・タイル案は採用保留。", boundary: "現行の半シート・復旧・マーカーを維持する。"),
    Decision(id: "R02", target: "Live Activity・音声データ", category: "保留", reference: "v1.0 HOLD",
      policy: "現行を維持。新しいFFTや波形取得を追加しない。", boundary: "平滑化音量値を波形と誤認しない。"),
    Decision(id: "G01", target: "移行・公開", category: "保留", reference: "v2.2",
      policy: "明示承認まで本番移行・公開をしない。", boundary: "旧BITRIG_IMPLEMENTATIONは履歴限定。"),
  ]
}

/// Draws a reviewed colour token in a forced appearance. This is local to the
/// lab; production views keep using `MemoraPalette`.
struct BrandLabColor {
  var hex: String

  var color: Color {
    let value = UInt32(hex, radix: 16) ?? 0
    return Color(red: CGFloat((value >> 16) & 0xFF) / 255,
      green: CGFloat((value >> 8) & 0xFF) / 255,
      blue: CGFloat(value & 0xFF) / 255)
  }
}
#endif
